/**
 * Verifies Supabase JWT (from Flutter apps). Sets req.userId (auth.uid) and optionally req.role from profiles.
 * Requires SUPABASE_URL and SUPABASE_JWT_SECRET (or SUPABASE_SERVICE_ROLE_KEY) in .env.
 */
import jwt from 'jsonwebtoken';
import { createClient } from '@supabase/supabase-js';

const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_JWT_SECRET = process.env.SUPABASE_JWT_SECRET;
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;

export function supabaseAuthMiddleware(req, res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader?.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Missing or invalid authorization' });
  }
  const token = authHeader.slice(7);

  if (!SUPABASE_URL || !SUPABASE_JWT_SECRET) {
    return res.status(503).json({ error: 'Supabase auth not configured (SUPABASE_JWT_SECRET)' });
  }

  try {
    const secret = SUPABASE_JWT_SECRET;
    const payload = jwt.verify(token, secret, { algorithms: ['HS256'] });
    req.userId = payload.sub;
    req.supabasePayload = payload;
    req.role = payload.role ?? null;
    next();
  } catch {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }
}

/**
 * Optionally attach role from profiles (if not in JWT). Call after supabaseAuthMiddleware.
 */
export async function attachProfileRole(req, res, next) {
  if (req.role || !SUPABASE_SERVICE_ROLE_KEY || !req.userId) return next();
  try {
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    const { data } = await supabase.from('profiles').select('role').eq('id', req.userId).maybeSingle();
    if (data?.role) req.role = data.role;
  } catch (_) {}
  next();
}
