# Secrets and API Keys

API keys and secrets must **not** be stored in client apps or in `delivery_common`. They belong only in:

- **Backend (Node)** – environment variables (e.g. `.env`, not committed). Used for:
  - `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_JWT_SECRET`
  - Google Maps / Mapbox API keys (if ETA or geocoding runs in Backend)
  - Payment provider secrets
  - Upstash Redis (if rate limiting is done in Backend)
  - Any other third‑party API keys used by the Backend

- **Supabase project** – **Secrets** (Dashboard → Project Settings → Edge Functions → Secrets), or env for Edge Functions. Used for:
  - `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` (for Edge Functions)
  - `GOOGLE_MAPS_API_KEY` (e.g. for `pre-checkout-eta` when Maps is used in Edge)
  - `SENTRY_DSN` (Edge error reporting)
  - `UPSTASH_REDIS_REST_URL`, `UPSTASH_REDIS_REST_TOKEN` (rate limiting in Edge)

## Rules

- **Never** put Maps, payment, or Redis keys in Flutter apps or in `packages/delivery_common`.
- Prefer Backend for any call that needs a secret; use Edge + Supabase Secrets only when the flow must stay in Edge.
- Rotate keys if they might have been exposed; use different keys per environment (e.g. Staging vs Production).
