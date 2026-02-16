# Rate limiting for Edge Functions

Critical Edge Functions (`sign-payment-request`, `validate-promo`) should be protected with rate limiting to prevent abuse and brute force.

## Option 1: Upstash Redis (recommended)

1. Create an Upstash Redis database at [upstash.com](https://upstash.com).
2. In Supabase Dashboard → Project Settings → Edge Functions → Secrets, add:
   - `UPSTASH_REDIS_REST_URL`
   - `UPSTASH_REDIS_REST_TOKEN`
3. The functions check these and call Upstash REST API to increment a key per identifier (IP or user_id) and return 429 when over the limit.

Suggested limits:
- `sign-payment-request`: 10 requests per minute per user (or IP if unauthenticated).
- `validate-promo`: 30 requests per minute per IP (brute-force protection).

## Option 2: Supabase Edge middleware / API gateway

Use an API gateway (e.g. Kong, Cloudflare) in front of Supabase that applies rate limits by IP or JWT sub.

## Implementation

The Edge Functions use an inline `checkRateLimit(identifier, limit, windowSeconds)` that:
- If Upstash env vars are set: uses Upstash REST API (`INCR`, `EXPIRE`, `GET`).
- If not set: no-op (no rate limiting). Enable Upstash in production.
