#!/usr/bin/env bash
# בניית אפליקציית הלקוח (customer_app) להעלאה לחנות: IPA (iOS) + App Bundle (Android).
# טוען SUPABASE_URL ו-SUPABASE_ANON_KEY מ-backend/.env אם לא מוגדרים.

set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/backend/.env"

if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ]; then
  if [ -f "$ENV_FILE" ]; then
    echo "טוען SUPABASE_URL ו-SUPABASE_ANON_KEY מ-backend/.env"
    while IFS= read -r line; do
      [[ $line =~ ^#.*$ ]] && continue
      if [[ $line =~ ^SUPABASE_URL=(.*)$ ]]; then
        export SUPABASE_URL="${BASH_REMATCH[1]//\"}"
      elif [[ $line =~ ^SUPABASE_ANON_KEY=(.*)$ ]]; then
        export SUPABASE_ANON_KEY="${BASH_REMATCH[1]//\"}"
      fi
    done < "$ENV_FILE"
  fi
fi

if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ]; then
  echo "Error: SUPABASE_URL and SUPABASE_ANON_KEY must be set"
  echo "Set them or add to backend/.env, then run: ./scripts/build_customer_for_stores.sh"
  exit 1
fi

DART_DEFINES="--dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"
cd "$ROOT/apps/customer_app"

echo "=== בניית אפליקציית לקוח להעלאה לחנות ==="
echo ""

echo ">>> בונה IPA (iOS)..."
flutter build ipa $DART_DEFINES
echo "    IPA: apps/customer_app/build/ios/ipa/"
echo ""

echo ">>> בונה App Bundle (Android)..."
flutter build appbundle $DART_DEFINES
echo "    AAB: apps/customer_app/build/app/outputs/bundle/release/app-release.aab"
echo ""

echo "=== הסתיים ==="
echo ""
echo "העלאה:"
echo "  iOS    – העלה את ה-IPA ל-App Store Connect (Xcode Organizer או xcrun altool)"
echo "  Android – העלה את app-release.aab ל-Google Play Console"
echo ""
echo "מדריך מלא: docs/CUSTOMER_APP_STORE_UPLOAD.md"
