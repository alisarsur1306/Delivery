/**
 * מריץ את תיקון ה-RLS על profiles מתוך supabase/apply_migrations.sql (סעיף 6).
 * דורש DATABASE_URL ב-.env (חיבור ישיר ל-Postgres של Supabase).
 * הרץ: node scripts/run-fix-profiles-rls.js
 */

import 'dotenv/config';
import pg from 'pg';
import { readFileSync } from 'fs';
import { fileURLToPath } from 'url';
import { dirname, join } from 'path';

const __dirname = dirname(fileURLToPath(import.meta.url));
const projectRoot = join(__dirname, '..', '..');
const migrationsPath = join(projectRoot, 'supabase', 'apply_migrations.sql');

function extractSection6(content) {
  const marker = '-- ========== 6. Fix profiles RLS infinite recursion ==========';
  const idx = content.indexOf(marker);
  if (idx === -1) {
    throw new Error('לא נמצא סעיף 6 (תיקון profiles RLS) ב-apply_migrations.sql');
  }
  return content.slice(idx).trim();
}

async function main() {
  const url = process.env.DATABASE_URL;
  if (!url) {
    console.error('חסר DATABASE_URL ב-.env');
    process.exit(1);
  }
  let sql;
  try {
    const full = readFileSync(migrationsPath, 'utf8');
    sql = extractSection6(full);
  } catch (e) {
    console.error('קריאת apply_migrations.sql:', e.message);
    process.exit(1);
  }
  const client = new pg.Client({ connectionString: url });
  try {
    await client.connect();
    await client.query(sql);
    console.log('תיקון RLS על profiles הורץ בהצלחה (מתוך supabase/apply_migrations.sql).');
  } catch (e) {
    console.error('שגיאה:', e.message);
    process.exit(1);
  } finally {
    await client.end();
  }
}

main();
