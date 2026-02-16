/**
 * Verifies Supabase JWT (from Flutter apps). Sets req.userId (auth.uid) and optionally req.role from profiles.
 * Uses JWKS (ES256) at SUPABASE_URL/auth/v1/.well-known/jwks.json – no SUPABASE_JWT_SECRET required.
 */
import * as jose from 'jose';
import { createClient } from '@supabase/supabase-js';

const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;

const jwksUrl = SUPABASE_URL
  ? `${SUPABASE_URL.replace(/\/$/, '')}/auth/v1/.well-known/jwks.json`
  : null;
const jwks = jwksUrl ? jose.createRemoteJWKSet(new URL(jwksUrl)) : null;

export async function supabaseAuthMiddleware(req, res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader?.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Missing or invalid authorization' });
  }
  const token = authHeader.slice(7);

  if (!SUPABASE_URL || !jwks) {
    return res.status(503).json({ error: 'Supabase auth not configured (SUPABASE_URL required for JWKS)' });
  }

  try {
    const { payload } = await jose.jwtVerify(token, jwks);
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
