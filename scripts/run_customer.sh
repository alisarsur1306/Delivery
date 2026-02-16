#!/usr/bin/env bash
# Requires SUPABASE_URL and SUPABASE_ANON_KEY environment variables.
# Optional: BACKEND_URL for ETA/delivery fee from Backend (e.g. https://delivery-backend-e75e.onrender.com).

if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ]; then
  echo "Error: SUPABASE_URL and SUPABASE_ANON_KEY must be set"
  echo "Usage: export SUPABASE_URL=your_url && export SUPABASE_ANON_KEY=your_key && ./run_customer.sh"
  exit 1
fi

EXTRA_DEFINES=""
[ -n "$BACKEND_URL" ] && EXTRA_DEFINES="--dart-define=BACKEND_URL=$BACKEND_URL"

cd "$(dirname "$0")/../apps/customer_app" && flutter run -d chrome \
  --dart-define=SUPABASE_URL=$SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY \
  $EXTRA_DEFINES
