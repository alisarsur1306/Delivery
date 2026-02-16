/**
 * בודק שההרשמה ל-Supabase עובדת (אותו flow כמו באפליקציה).
 * הרץ: node scripts/test-signup.js
 * דורש SUPABASE_URL ו-SUPABASE_ANON_KEY ב-.env (או Anon Legacy מ-Dashboard).
 */

import 'dotenv/config';

const url = process.env.SUPABASE_URL;
const anonKey = process.env.SUPABASE_ANON_KEY;

if (!url || !anonKey) {
  console.error('Missing SUPABASE_URL or SUPABASE_ANON_KEY in environment variables');
  process.exit(1);
}

const email = `test-${Date.now()}@gmail.com`;
const password = 'TestPass123!';

async function main() {
  const res = await fetch(`${url}/auth/v1/signup`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      apikey: anonKey,
      Authorization: `Bearer ${anonKey}`,
    },
    body: JSON.stringify({
      email,
      password,
      data: { full_name: 'Test User' },
    }),
  });

  const data = await res.json();

  if (res.status === 200 && data.user) {
    console.log('OK – הרשמה הצליחה');
    console.log('User id:', data.user.id);
    console.log('Email:', email);
    if (data.session) {
      console.log('Session: יש (כניסה אוטומטית – Confirm email כבוי)');
    } else {
      console.log('Session: אין – נדרש אימות אימייל (Confirm email מופעל)');
    }
    return;
  }

  if (res.status === 429) {
    console.error('Rate limit – נסה שוב מאוחר יותר');
    process.exit(1);
  }

  console.error('Status:', res.status);
  console.error('Message:', data.msg || data.error_description || JSON.stringify(data));
  process.exit(1);
}

main();
