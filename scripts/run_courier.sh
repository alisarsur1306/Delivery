#!/usr/bin/env bash
# Requires SUPABASE_URL and SUPABASE_ANON_KEY environment variables (prod)

if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ]; then
  echo "Error: SUPABASE_URL and SUPABASE_ANON_KEY must be set"
  echo "Usage: export SUPABASE_URL=your_url && export SUPABASE_ANON_KEY=your_key && ./run_courier.sh"
  exit 1
fi

cd "$(dirname "$0")/../apps/courier_app" && flutter run -d chrome \
  --dart-define=SUPABASE_URL=$SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY
