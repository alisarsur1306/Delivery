#!/usr/bin/env bash
# Requires SUPABASE_URL and SUPABASE_ANON_KEY (or they are loaded from backend/.env if present).
# Optional: BACKEND_URL for ETA/delivery fee from Backend (e.g. https://delivery-backend-e75e.onrender.com).

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$SCRIPT_DIR/.."
ENV_FILE="$ROOT/backend/.env"

# Load SUPABASE_URL and SUPABASE_ANON_KEY from backend/.env if not already set
if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ]; then
  if [ -f "$ENV_FILE" ]; then
    echo "Loading SUPABASE_URL and SUPABASE_ANON_KEY from backend/.env"
    while IFS= read -r line; do
      [[ $line =~ ^#.*$ ]] && continue
      if [[ $line =~ ^SUPABASE_URL=(.*)$ ]]; then
        export SUPABASE_URL="${BASH_REMATCH[1]//\"}"
      elif [[ $line =~ ^SUPABASE_ANON_KEY=(.*)$ ]]; then
        export SUPABASE_ANON_KEY="${BASH_REMATCH[1]//\"}"
      elif [[ $line =~ ^HERE_API_KEY=(.*)$ ]]; then
        export HERE_API_KEY="${BASH_REMATCH[1]//\"}"
      fi
    done < "$ENV_FILE"
  fi
fi

if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ]; then
  echo "Error: SUPABASE_URL and SUPABASE_ANON_KEY must be set"
  echo "Set them or add to backend/.env, then run: ./scripts/run_customer.sh"
  exit 1
fi

EXTRA_DEFINES=""
[ -n "$BACKEND_URL" ] && EXTRA_DEFINES="$EXTRA_DEFINES --dart-define=BACKEND_URL=$BACKEND_URL"
[ -n "$HERE_API_KEY" ] && EXTRA_DEFINES="$EXTRA_DEFINES --dart-define=HERE_API_KEY=$HERE_API_KEY"

cd "$ROOT/apps/customer_app" && flutter run -d chrome \
  --web-port=8080 \
  --dart-define=SUPABASE_URL=$SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY \
  $EXTRA_DEFINES
