/**
 * יוצר חנות דוגמה: משתמש partner, מסעדה אחת, קבוצות תפריט ופריטים.
 * הרץ: node scripts/seed-demo-store.js
 * דורש: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY ב-.env
 */

import 'dotenv/config';
import { createClient } from '@supabase/supabase-js';

const PARTNER_EMAIL = 'demopartner@gmail.com';
const PARTNER_PASSWORD = 'DemoPartner123!';

const url = process.env.SUPABASE_URL;
const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!url || !serviceRoleKey) {
  console.error('Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY in .env');
  process.exit(1);
}

const supabase = createClient(url, serviceRoleKey, { auth: { autoRefreshToken: false, persistSession: false } });

async function ensurePartner() {
  const { data: list } = await supabase.auth.admin.listUsers();
  let user = list?.users?.find((u) => u.email === PARTNER_EMAIL);
  if (!user) {
    const { data: created, error } = await supabase.auth.admin.createUser({
      email: PARTNER_EMAIL,
      password: PARTNER_PASSWORD,
      email_confirm: true,
      user_metadata: { full_name: 'חנות דוגמה' },
    });
    if (error) {
      console.error('Create partner user failed:', error.message);
      process.exit(1);
    }
    user = created.user;
    console.log('Partner user created:', PARTNER_EMAIL);
  }
  await new Promise((r) => setTimeout(r, 1500));
  const { error: upErr } = await supabase.from('profiles').update({ role: 'partner', full_name: 'חנות דוגמה' }).eq('id', user.id);
  if (upErr) console.warn('Update profile to partner:', upErr.message);
  return user.id;
}

async function seedStore(partnerId) {
  const { data: existing } = await supabase.from('restaurants').select('id').eq('partner_id', partnerId).limit(1);
  if (existing?.length > 0) {
    console.log('חנות דוגמה כבר קיימת.');
    return;
  }

  const { data: rest, error: restErr } = await supabase
    .from('restaurants')
    .insert({ name: 'פיצה בראנץ', address: 'רחוב הדוגמה 15, תל אביב', is_open: true, partner_id: partnerId })
    .select('id')
    .single();
  if (restErr) {
    console.error('Insert restaurant:', restErr.message);
    process.exit(1);
  }
  const restaurantId = rest.id;
  console.log('מסעדה נוצרה:', restaurantId);

  const groups = [
    { name: 'פיצות', sort_order: 0 },
    { name: 'משקאות', sort_order: 1 },
    { name: 'קינוחים', sort_order: 2 },
  ];
  const groupIds = [];
  for (const g of groups) {
    const { data: gr } = await supabase.from('menu_groups').insert({ restaurant_id: restaurantId, name: g.name, sort_order: g.sort_order }).select('id').single();
    groupIds.push(gr.id);
  }

  const items = [
    { groupIdx: 0, name: 'פיצה מרגריטה', price: 42.0, description: 'עגבניות, מוצרלה, בזיליקום' },
    { groupIdx: 0, name: 'פיצה פפרוני', price: 48.0, description: 'פפרוני, מוצרלה' },
    { groupIdx: 0, name: 'פיצה ים תיכונית', price: 52.0, description: 'זיתים, עגבניות יבשות, גבינה' },
    { groupIdx: 1, name: 'קולה', price: 12.0 },
    { groupIdx: 1, name: 'מיץ תפוזים', price: 18.0 },
    { groupIdx: 1, name: 'מים', price: 8.0 },
    { groupIdx: 2, name: 'טירמיסו', price: 28.0 },
    { groupIdx: 2, name: 'פנקייק', price: 24.0 },
  ];
  for (const it of items) {
    await supabase.from('menu_items').insert({ group_id: groupIds[it.groupIdx], name: it.name, price: it.price, description: it.description || null });
  }
  console.log('נוספו', items.length, 'פריטי תפריט.');
  console.log('חנות הדוגמה מוכנה. התחבר כאפליקציית לקוח – תופיע "פיצה בראנץ".');
}

async function main() {
  const partnerId = await ensurePartner();
  await seedStore(partnerId);
  console.log('');
  console.log('כניסה כאפליקציית מסעדה (partner):', PARTNER_EMAIL, '/', PARTNER_PASSWORD);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
