#!/usr/bin/env bash
# הרצת כל תרחישי ה-E2E עם Maestro (כל ה-flows ב-.maestro/flows/).
# מכסה: לקוח, מסעדה, שליח, מנהל – לפי docs/MAESTRO_TEST_PLAN.md.
#
# דרישות: Maestro מותקן, אמולטור/סימולטור מופעל, משתמשי דמו ב-Supabase.
# להרצה על iOS: התקן את האפליקציה הרלוונטית על הסימולטור לפני כל קבוצת flows.
#
# שימוש:
#   ./scripts/run_maestro_all_scenarios.sh           # כל התרחישים (כל 4 האפליקציות)
#   ./scripts/run_maestro_all_scenarios.sh customer # רק אפליקציית לקוח
#   ./scripts/run_maestro_all_scenarios.sh partner  # רק מסעדה
#   ./scripts/run_maestro_all_scenarios.sh courier  # רק שליח
#   ./scripts/run_maestro_all_scenarios.sh admin   # רק מנהל

set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# טעינת credentials מ-backend/.env (אופציונלי)
ENV_FILE="$ROOT/backend/.env"
if [ -f "$ENV_FILE" ]; then
  export MAESTRO_EMAIL="${MAESTRO_EMAIL:-demo.customer@delivery.test}"
  export MAESTRO_PASSWORD="${MAESTRO_PASSWORD:-DemoCustomer123!}"
  while IFS= read -r line; do
    [[ $line =~ ^#.*$ ]] && continue
    if [[ $line =~ ^SUPABASE_URL=(.*)$ ]]; then
      export SUPABASE_URL="${BASH_REMATCH[1]//\"}"
    elif [[ $line =~ ^SUPABASE_ANON_KEY=(.*)$ ]]; then
      export SUPABASE_ANON_KEY="${BASH_REMATCH[1]//\"}"
    fi
  done < "$ENV_FILE"
fi

# Maestro on PATH
if [ -n "$HOME" ] && [ -d "$HOME/.maestro/bin" ]; then
  export PATH="$HOME/.maestro/bin:$PATH"
fi
if ! command -v maestro >/dev/null 2>&1; then
  echo "Error: Maestro CLI not found. Install: curl -Ls 'https://get.maestro.mobile.dev' | bash"
  exit 1
fi

FLOWS_DIR="$ROOT/.maestro/flows"
run_flow() {
  local f="$1"
  if [ ! -f "$f" ]; then
    echo "Skip (missing): $f"
    return 0
  fi
  echo ""
  echo ">>> Running: $f"
  if maestro test "$f"; then
    echo "    OK: $f"
  else
    echo "    FAILED: $f"
    return 1
  fi
}

# Customer flows (YAML) – order as in MAESTRO_TEST_PLAN.md
CUSTOMER_FLOWS=(
  "$FLOWS_DIR/launch_customer_app.yaml"
  "$FLOWS_DIR/customer_login_ios.yaml"
  "$FLOWS_DIR/customer_navigation_flow.yaml"
  "$FLOWS_DIR/full_order_flow_ios.yaml"
  "$FLOWS_DIR/customer_profile_saved_addresses_flow.yaml"
  "$FLOWS_DIR/customer_order_track_flow.yaml"
  "$FLOWS_DIR/customer_rate_order_flow.yaml"
)
# Partner flows
PARTNER_FLOWS=(
  "$FLOWS_DIR/launch_partner_app.yaml"
  "$FLOWS_DIR/partner_core_flow.yaml"
  "$FLOWS_DIR/partner_kds_flow.yaml"
)
# Courier flows
COURIER_FLOWS=(
  "$FLOWS_DIR/launch_courier_app.yaml"
  "$FLOWS_DIR/courier_core_flow.yaml"
  "$FLOWS_DIR/courier_take_delivery_flow.yaml"
)
# Admin flows
ADMIN_FLOWS=(
  "$FLOWS_DIR/launch_admin_app.yaml"
  "$FLOWS_DIR/admin_core_flow.yaml"
  "$FLOWS_DIR/admin_orders_assign_flow.yaml"
  "$FLOWS_DIR/admin_disputes_flow.yaml"
)

run_suite() {
  local name="$1"
  shift
  local arr=("$@")
  echo ""
  echo "========== $name =========="
  for f in "${arr[@]}"; do
    run_flow "$f" || true
  done
}

APP="${1:-all}"
case "$APP" in
  customer)
    run_suite "Customer app" "${CUSTOMER_FLOWS[@]}"
    ;;
  partner)
    run_suite "Partner app" "${PARTNER_FLOWS[@]}"
    ;;
  courier)
    run_suite "Courier app" "${COURIER_FLOWS[@]}"
    ;;
  admin)
    run_suite "Admin app" "${ADMIN_FLOWS[@]}"
    ;;
  all)
    run_suite "Customer app" "${CUSTOMER_FLOWS[@]}"
    run_suite "Partner app" "${PARTNER_FLOWS[@]}"
    run_suite "Courier app" "${COURIER_FLOWS[@]}"
    run_suite "Admin app" "${ADMIN_FLOWS[@]}"
    echo ""
    echo "=== All scenario suites completed ==="
    ;;
  *)
    echo "Usage: $0 [customer|partner|courier|admin|all]"
    exit 1
    ;;
esac
