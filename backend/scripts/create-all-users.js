/**
 * יוצר משתמש אחד לכל אפליקציה: לקוח, מסעדה, שליח, מנהל.
 * דורש: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY ב-backend/.env
 *
 * הרץ: node scripts/create-all-users.js
 */

import 'dotenv/config';
import { createClient } from '@supabase/supabase-js';

const USERS = [
  { email: 'demo.customer@delivery.test', password: 'DemoCustomer123!', role: 'customer', fullName: 'לקוח דוגמה', app: 'customer_app' },
  { email: 'demo.partner@delivery.test', password: 'DemoPartner123!', role: 'partner', fullName: 'מסעדה דוגמה', app: 'partner_app' },
  { email: 'demo.courier@delivery.test', password: 'DemoCourier123!', role: 'courier', fullName: 'שליח דוגמה', app: 'courier_app' },
  { email: 'demo.admin@delivery.test', password: 'DemoAdmin123!', role: 'admin', fullName: 'מנהל דוגמה', app: 'admin_app' },
];

const url = process.env.SUPABASE_URL;
const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!url || !serviceRoleKey) {
  console.error('Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY in .env');
  console.error('Add them from Supabase Dashboard → Settings → API');
  process.exit(1);
}

const supabase = createClient(url, serviceRoleKey, { auth: { autoRefreshToken: false, persistSession: false } });

async function ensureUser(u) {
  const { data: list } = await supabase.auth.admin.listUsers();
  let user = list?.users?.find((x) => x.email === u.email);
  if (!user) {
    const { data: created, error } = await supabase.auth.admin.createUser({
      email: u.email,
      password: u.password,
      email_confirm: true,
      user_metadata: { full_name: u.fullName },
    });
    if (error) {
      console.error(`Create ${u.app} user failed:`, error.message);
      return null;
    }
    user = created.user;
    console.log(`✓ ${u.app}: נוצר משתמש ${u.email}`);
  } else {
    console.log(`✓ ${u.app}: משתמש קיים ${u.email}`);
  }
  await new Promise((r) => setTimeout(r, 800));
  await supabase.from('profiles').update({ role: u.role, full_name: u.fullName }).eq('id', user.id);
  return { ...u, id: user.id };
}

async function ensurePartnerRestaurant(partnerId) {
  const { data: existing } = await supabase.from('restaurants').select('id').eq('partner_id', partnerId).limit(1);
  if (existing?.length > 0) return;
  const { data: rest, error: restErr } = await supabase
    .from('restaurants')
    .insert({ name: 'פיצה בראנץ', address: 'רחוב הדוגמה 15, תל אביב', is_open: true, partner_id: partnerId })
    .select('id')
    .single();
  if (restErr || !rest) return;
  const { data: g1 } = await supabase.from('menu_groups').insert({ restaurant_id: rest.id, name: 'פיצות', sort_order: 0 }).select('id').single();
  const { data: g2 } = await supabase.from('menu_groups').insert({ restaurant_id: rest.id, name: 'משקאות', sort_order: 1 }).select('id').single();
  if (g1?.id) await supabase.from('menu_items').insert([{ group_id: g1.id, name: 'פיצה מרגריטה', price: 42 }, { group_id: g1.id, name: 'פיצה פפרוני', price: 48 }]);
  if (g2?.id) await supabase.from('menu_items').insert([{ group_id: g2.id, name: 'קולה', price: 12 }, { group_id: g2.id, name: 'מים', price: 8 }]);
  console.log('  ↳ מסעדה "פיצה בראנץ" ותפריט נוצרו');
}

async function main() {
  console.log('\n=== יצירת משתמשים לכל אפליקציה ===\n');
  const results = [];
  for (const u of USERS) {
    const r = await ensureUser(u);
    if (r) results.push(r);
    if (u.role === 'partner' && r) await ensurePartnerRestaurant(r.id);
  }
  console.log('\n=== פרטי כניסה ===\n');
  console.log('| אפליקציה    | אימייל                  | סיסמה           |');
  console.log('|-------------|-------------------------|-----------------|');
  for (const r of results) {
    const app = r.app.padEnd(12);
    const email = r.email.padEnd(23);
    console.log(`| ${app} | ${email} | ${r.password} |`);
  }
  console.log('\nשמור את הטבלה למעלה. ניתן גם להריץ: cat docs/USERS.md\n');
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
