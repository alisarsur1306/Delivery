#!/usr/bin/env bash
# בניית כל 4 האפליקציות ל-IPA להעלאה ל-TestFlight
# דורש: Xcode, Development Team ו-Provisioning Profile מוגדרים ב-ios/Runner.xcworkspace

set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

# Check for required environment variables
if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ]; then
  echo "Error: SUPABASE_URL and SUPABASE_ANON_KEY must be set"
  echo "Usage: export SUPABASE_URL=your_url && export SUPABASE_ANON_KEY=your_key && ./build_all_for_testflight.sh"
  exit 1
fi

DART_DEFINES="--dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"

APPS=(customer_app partner_app courier_app admin_app)

echo "=== בניית IPA לכל האפליקציות ==="
echo ""

for app in "${APPS[@]}"; do
  echo ">>> בונה $app..."
  cd "$ROOT/apps/$app"
  flutter build ipa $DART_DEFINES
  echo "    IPA נשמר ב: apps/$app/build/ios/ipa/"
  echo ""
done

echo "=== הסתיים ==="
echo ""
echo "קובצי IPA:"
for app in "${APPS[@]}"; do
  IPA="$ROOT/apps/$app/build/ios/ipa/"
  if [ -d "$IPA" ]; then
    ls -la "$IPA"*.ipa 2>/dev/null || echo "  $app: (בדוק build/ios/ipa/)"
  fi
done
echo ""
echo "העלאה ל-TestFlight:"
echo "  1. Xcode → Window → Organizer → Distribute App → App Store Connect"
echo "  2. או: xcrun altool --upload-app -f <path-to.ipa> -t ios -u APPLE_ID -p @keychain:AC_PASSWORD"
echo ""
