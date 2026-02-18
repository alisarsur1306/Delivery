#!/usr/bin/env bash
# Deploys all Supabase Edge Functions to the linked project.
# Optional: set SUPABASE_PROJECT_REF to run supabase link before deploy (e.g. sxbqadziceeivwsttbjr).
# Requires: supabase CLI (brew install supabase/tap/supabase), supabase login.

set -e
cd "$(dirname "$0")/.."

if [ -n "$SUPABASE_PROJECT_REF" ]; then
  echo "Linking to project $SUPABASE_PROJECT_REF..."
  supabase link --project-ref "$SUPABASE_PROJECT_REF"
fi

echo "Deploying Edge Functions..."
supabase functions deploy

echo "Disabling JWT verification for ETA functions (anon key allowed; auth in function)..."
supabase functions deploy pre-checkout-eta --no-verify-jwt
supabase functions deploy discovery-eta --no-verify-jwt
supabase functions deploy delivery-eta --no-verify-jwt

echo "Done."
