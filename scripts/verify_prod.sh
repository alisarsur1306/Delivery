#!/usr/bin/env bash
# בדיקות פרוד: Backend health + Edge Function pre-checkout-eta (אם SUPABASE_URL + SUPABASE_ANON_KEY מוגדרים).
# הרצה: ./scripts/verify_prod.sh
# אופציונלי: export SUPABASE_URL=... SUPABASE_ANON_KEY=... לבדיקת Edge Function.

set -e
BACKEND_URL="${BACKEND_URL:-https://delivery-backend-e75e.onrender.com}"
FAILED=0

echo "=== 1. Backend health ==="
HTTP=$(curl -s -o /tmp/verify_health.json -w "%{http_code}" "$BACKEND_URL/api/health")
if [ "$HTTP" = "200" ]; then
  echo "  OK $BACKEND_URL/api/health -> $(cat /tmp/verify_health.json)"
else
  echo "  FAIL health: HTTP $HTTP"
  FAILED=1
fi

echo ""
echo "=== 2. Edge Function pre-checkout-eta (anon key) ==="
if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ]; then
  echo "  Skip (set SUPABASE_URL and SUPABASE_ANON_KEY to test)"
else
  FUNC_URL="${SUPABASE_URL}/functions/v1/pre-checkout-eta"
  HTTP=$(curl -s -o /tmp/verify_eta.json -w "%{http_code}" -X POST "$FUNC_URL" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer $SUPABASE_ANON_KEY" \
    -d '{"restaurantId":"00000000-0000-0000-0000-000000000000"}')
  if [ "$HTTP" = "200" ]; then
    echo "  OK pre-checkout-eta -> $(cat /tmp/verify_eta.json)"
  elif [ "$HTTP" = "404" ]; then
    echo "  OK pre-checkout-eta (404 = restaurant not found; JWT accepted)"
  elif [ "$HTTP" = "401" ]; then
    echo "  FAIL pre-checkout-eta: 401 Unauthorized (JWT/verify_jwt?)"
    FAILED=1
  else
    echo "  pre-checkout-eta HTTP $HTTP -> $(cat /tmp/verify_eta.json 2>/dev/null || true)"
    [ "$HTTP" -ge 400 ] && FAILED=1
  fi
fi

echo ""
if [ $FAILED -eq 0 ]; then
  echo "=== All checks passed ==="
  exit 0
else
  echo "=== Some checks failed ==="
  exit 1
fi
