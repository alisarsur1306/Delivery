/**
 * בודק את זרימת Auth בלי לשלוח אימייל: יוצר משתמש עם service_role (email_confirm: true),
 * then מתחבר עם anon key. דורש SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY ב-.env.
 */

import 'dotenv/config';
import { createClient } from '@supabase/supabase-js';

const url = process.env.SUPABASE_URL;
const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
const anonKey = process.env.SUPABASE_ANON_KEY;

if (!url || !serviceRoleKey || !anonKey) {
  console.error('Missing SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, or SUPABASE_ANON_KEY');
  process.exit(1);
}

const email = `testflow-${Date.now()}@gmail.com`;
const password = 'TestPass123!';

async function main() {
  const admin = createClient(url, serviceRoleKey, { auth: { autoRefreshToken: false, persistSession: false } });

  const { data: createData, error: createErr } = await admin.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    user_metadata: { full_name: 'Test Flow User' },
  });

  if (createErr) {
    if (createErr.message?.includes('already been registered')) {
      console.log('Test user already exists, trying sign-in...');
    } else {
      console.error('Create user failed:', createErr.message);
      process.exit(1);
    }
  } else {
    console.log('User created (no email sent):', email);
  }

  const res = await fetch(`${url}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', apikey: anonKey, Authorization: `Bearer ${anonKey}` },
    body: JSON.stringify({ email, password }),
  });
  const data = await res.json();

  if (res.ok && data.access_token) {
    console.log('Sign-in OK – access_token received');
    console.log('בדיקה הושלמה בהצלחה.');
    return;
  }

  console.error('Sign-in failed:', res.status, data.error_description || data.msg || '');
  process.exit(1);
}

main();
