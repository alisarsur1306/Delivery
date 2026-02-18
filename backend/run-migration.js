#!/usr/bin/env node
/**
 * One-off: run a Supabase migration SQL file using DATABASE_URL from .env
 * Usage: node run-migration.js <path-to-migration.sql>
 */
import 'dotenv/config';
import pg from 'pg';
import { readFileSync } from 'fs';
import { fileURLToPath } from 'url';
import { dirname, join } from 'path';

const __dirname = dirname(fileURLToPath(import.meta.url));
const migrationPath = process.argv[2] || join(__dirname, '../supabase/migrations/20260220000001_payment_method_order_type_profile.sql');

const url = process.env.DATABASE_URL;
if (!url) {
  console.error('Missing DATABASE_URL in .env');
  process.exit(1);
}

const sql = readFileSync(migrationPath, 'utf8');
const client = new pg.Client({ connectionString: url });

try {
  await client.connect();
  await client.query(sql);
  console.log('Migration completed successfully.');
} catch (e) {
  console.error('Migration failed:', e.message);
  process.exit(1);
} finally {
  await client.end();
}
