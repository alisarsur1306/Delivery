/**
 * One-time script: create an admin user in Supabase Auth and set role in profiles.
 * Requires in backend/.env:
 *   SUPABASE_URL=https://YOUR_PROJECT.supabase.co
 *   SUPABASE_SERVICE_ROLE_KEY=your_service_role_key
 *
 * Run: node scripts/create-admin-user.js
 * Get service_role key from Supabase Dashboard → Settings → API.
 */

import 'dotenv/config';
import { createClient } from '@supabase/supabase-js';
import pg from 'pg';
import { randomBytes } from 'crypto';

const { Client } = pg;

const ADMIN_EMAIL = 'alisarsur1306@gmail.com';

const url = process.env.SUPABASE_URL;
const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!url || !serviceRoleKey) {
  console.error('Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY in .env');
  console.error('Add them from Supabase Dashboard → Settings → API');
  process.exit(1);
}

const supabase = createClient(url, serviceRoleKey, { auth: { autoRefreshToken: false, persistSession: false } });

// Random temporary password (user should change after first login)
const tempPassword = randomBytes(12).toString('base64').replace(/[/+=]/g, '').slice(0, 16);

async function main() {
  const { data: user, error: createError } = await supabase.auth.admin.createUser({
    email: ADMIN_EMAIL,
    password: tempPassword,
    email_confirm: true,
  });

  if (createError) {
    if (createError.message?.includes('already been registered')) {
      console.log('User already exists. Updating profile to admin...');
      const { data: list } = await supabase.auth.admin.listUsers();
      const existing = list?.users?.find((u) => u.email === ADMIN_EMAIL);
      if (!existing) {
        console.error('Could not find existing user.');
        process.exit(1);
      }
      const { error: updateError } = await supabase.from('profiles').update({ role: 'admin' }).eq('id', existing.id);
      if (updateError && !(await setAdminViaRest(url, serviceRoleKey, existing.id)) && !(await setAdminViaPg(existing.id))) {
        console.error('Failed to set admin role:', updateError.message);
        process.exit(1);
      }
      console.log('Profile updated to admin for', ADMIN_EMAIL);
      return;
    }
    console.error('Create user failed:', createError.message);
    process.exit(1);
  }

  // Give trigger time to create profile, then upsert (create or set admin)
  await new Promise((r) => setTimeout(r, 1500));
  const { error: upsertError } = await supabase
    .from('profiles')
    .upsert({ id: user.user.id, full_name: user.user.email ?? ADMIN_EMAIL, role: 'admin' }, { onConflict: 'id' });

  if (upsertError) {
    const restOk = await setAdminViaRest(url, serviceRoleKey, user.user.id);
    const pgOk = !restOk && (await setAdminViaPg(user.user.id));
    if (!restOk && !pgOk) {
      console.error('Set admin role failed:', upsertError.message);
      console.error('Set role manually: Supabase Dashboard → Table Editor → profiles → find user → set role = admin');
      process.exit(1);
    }
  }

  console.log('Admin user created successfully.');
  console.log('Email:', ADMIN_EMAIL);
  console.log('Temporary password:', tempPassword);
  console.log('Change password after first login.');
}

async function setAdminViaRest(supabaseUrl, key, userId) {
  const res = await fetch(`${supabaseUrl}/rest/v1/profiles?id=eq.${userId}`, {
    method: 'PATCH',
    headers: {
      'Content-Type': 'application/json',
      apikey: key,
      Authorization: `Bearer ${key}`,
      Prefer: 'return=minimal',
    },
    body: JSON.stringify({ role: 'admin' }),
  });
  return res.ok;
}

async function setAdminViaPg(userId) {
  const databaseUrl = process.env.DATABASE_URL;
  if (!databaseUrl) return false;
  const client = new Client({ connectionString: databaseUrl });
  try {
    await client.connect();
    const r = await client.query(
      `UPDATE public.profiles SET role = 'admin' WHERE id = $1`,
      [userId]
    );
    return (r.rowCount ?? 0) > 0;
  } catch {
    return false;
  } finally {
    await client.end();
  }
}

main();
