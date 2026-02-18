#!/usr/bin/env bash
# העלאה ישירה של אפליקציית השליח (courier_app) ל-TestFlight.
# דורש: IPA קיים (הרץ קודם בניית courier: ראו למטה) ואימות Apple.

set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IPA_DIR="$ROOT/apps/courier_app/build/ios/ipa"
IPA="$IPA_DIR/courier_app.ipa"

if [ ! -f "$IPA" ]; then
  IPA=$(find "$IPA_DIR" -maxdepth 1 -name "*.ipa" 2>/dev/null | head -1)
fi
if [ -z "$IPA" ] || [ ! -f "$IPA" ]; then
  echo "Error: IPA not found. Build first:"
  echo "  export \$(grep -E '^SUPABASE_URL=|^SUPABASE_ANON_KEY=' backend/.env | xargs)"
  echo "  cd apps/courier_app && flutter build ipa --dart-define=SUPABASE_URL=\$SUPABASE_URL --dart-define=SUPABASE_ANON_KEY=\$SUPABASE_ANON_KEY"
  exit 1
fi

echo ">>> מעלה ל-TestFlight: $IPA"
echo ""

if [ -n "$APPLE_API_KEY_ID" ] && [ -n "$APPLE_API_ISSUER_ID" ]; then
  echo "Using API Key (APPLE_API_KEY_ID + APPLE_API_ISSUER_ID)"
  xcrun altool --upload-app --type ios -f "$IPA" \
    --apiKey "$APPLE_API_KEY_ID" \
    --apiIssuer "$APPLE_API_ISSUER_ID"
  echo ""
  echo ">>> ההעלאה נשלחה. בדוק ב-App Store Connect → TestFlight."
  exit 0
fi

if [ -z "$APPLE_ID" ]; then
  echo "Error: Set APPLE_ID (Apple ID email) and one of:"
  echo "  - APPLE_APP_SPECIFIC_PASSWORD  (מ־appleid.apple.com)"
  echo "  - Or Keychain: AC_PASSWORD, then: APPLE_ID=you@email.com $0"
  echo "  - Or API Key: APPLE_API_KEY_ID + APPLE_API_ISSUER_ID"
  echo ""
  echo "אלטרנטיבה: גרור את הקובץ ל-Transporter או פתח Archive ב-Xcode:"
  echo "  open $ROOT/apps/courier_app/build/ios/archive/Runner.xcarchive"
  exit 1
fi

if [ -n "$APPLE_APP_SPECIFIC_PASSWORD" ]; then
  echo "Using APPLE_ID + APPLE_APP_SPECIFIC_PASSWORD"
  xcrun altool --upload-app --type ios -f "$IPA" \
    -u "$APPLE_ID" \
    -p "$APPLE_APP_SPECIFIC_PASSWORD"
else
  echo "Using APPLE_ID + Keychain (AC_PASSWORD)"
  xcrun altool --upload-app --type ios -f "$IPA" \
    -u "$APPLE_ID" \
    -p '@keychain:AC_PASSWORD'
fi

echo ""
echo ">>> ההעלאה נשלחה. בדוק ב-App Store Connect → TestFlight."
