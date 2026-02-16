/**
 * בודק חיבור ל-Supabase עם ה-URL וה-anon key.
 * הרץ: SUPABASE_ANON_KEY=your_anon_or_publishable_key node scripts/check-supabase-connection.js
 * או הוסף SUPABASE_ANON_KEY ל-.env (רק לבדיקה – אל תעלה .env עם המפתח ל-Git).
 */

import 'dotenv/config';

const url = process.env.SUPABASE_URL || 'https://sxbqadziceeivwsttbjr.supabase.co';
const anonKey = process.env.SUPABASE_ANON_KEY || process.env.SUPABASE_ANON_KEY_IN_APP;

if (!anonKey) {
  console.log('חסר SUPABASE_ANON_KEY. העתק מ-Supabase Dashboard → Settings → API → anon public (או Publishable key)');
  process.exit(1);
}

async function check() {
  // REST
  const restRes = await fetch(`${url}/rest/v1/`, {
    headers: { apikey: anonKey, Authorization: `Bearer ${anonKey}` },
  });
  const restOk = restRes.status !== 401;
  console.log('REST /rest/v1/:', restOk ? 'OK' : '401 – מפתח לא תקף או לא מתאים לפרויקט');

  // Auth health (דורש apikey)
  const authRes = await fetch(`${url}/auth/v1/health`, {
    headers: { apikey: anonKey },
  });
  const authOk = authRes.status === 200;
  console.log('Auth health:', authOk ? 'OK' : `status ${authRes.status}`);

  if (restOk && authOk) {
    console.log('\nחיבור Supabase תקין. אפשר להשתמש במפתח הזה באפליקציות.');
  } else {
    console.log('\nעדכן את המפתח: Supabase Dashboard → הפרויקט → Settings → API.');
    console.log('העתק "anon public" (או "Publishable key") ועדכן ב-apps/*/lib/main.dart ב-defaultValue של SUPABASE_ANON_KEY.');
  }
}

check().catch((e) => {
  console.error(e.message || e);
  process.exit(1);
});
