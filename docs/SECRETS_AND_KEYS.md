# Secrets and API Keys

API keys and secrets must **not** be stored in client apps or in `delivery_common`. They belong only in:

- **Supabase Edge Functions** – בפרוד כל הסודות ב-Dashboard → Edge Functions → Secrets (מפות, Redis, תשלומים, Sentry). אין שרת Backend נפרד.

- **Backend (Node)** – אופציונלי; לא נפרס בפרוד. אם בעתיד: `.env` (SUPABASE_*, מפות, תשלומים, Redis).

- **Supabase project** – **Secrets** (Dashboard → Project Settings → Edge Functions → Secrets), or env for Edge Functions. Used for:
  - `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` (for Edge Functions)
  - `GOOGLE_MAPS_API_KEY` (e.g. for `pre-checkout-eta` when Maps is used in Edge)
  - `SENTRY_DSN` (Edge error reporting)
  - `UPSTASH_REDIS_REST_URL`, `UPSTASH_REDIS_REST_TOKEN` (rate limiting in Edge)

## Rules

- **Never** put Maps, payment, or Redis keys in Flutter apps or in `packages/delivery_common`.
- בפרוד: כל קריאה שצריכה סוד – ב-Edge Functions עם Supabase Secrets. Backend לא נטען.
- Rotate keys if they might have been exposed; use different keys per environment (e.g. Staging vs Production).
