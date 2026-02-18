#!/usr/bin/env bash
# העלאה ישירה של אפליקציית הלקוח (customer_app) ל-TestFlight.
# דורש: IPA קיים (הרץ קודם ./scripts/build_customer_for_stores.sh) ואימות Apple.

set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IPA_DIR="$ROOT/apps/customer_app/build/ios/ipa"
IPA="$IPA_DIR/customer_app.ipa"

if [ ! -f "$IPA" ]; then
  # Fallback to any .ipa in folder
  IPA=$(find "$IPA_DIR" -maxdepth 1 -name "*.ipa" 2>/dev/null | head -1)
fi
if [ -z "$IPA" ] || [ ! -f "$IPA" ]; then
  echo "Error: IPA not found. Run: ./scripts/build_customer_for_stores.sh"
  exit 1
fi

echo ">>> מעלה ל-TestFlight: $IPA"
echo ""

# 1) App Store Connect API Key (מומלץ – בלי סיסמה באינטראקטיבי)
if [ -n "$APPLE_API_KEY_ID" ] && [ -n "$APPLE_API_ISSUER_ID" ]; then
  echo "Using API Key (APPLE_API_KEY_ID + APPLE_API_ISSUER_ID)"
  xcrun altool --upload-app --type ios -f "$IPA" \
    --apiKey "$APPLE_API_KEY_ID" \
    --apiIssuer "$APPLE_API_ISSUER_ID"
  exit 0
fi

# 2) Apple ID + App-Specific Password (משתנה סביבה או Keychain)
if [ -z "$APPLE_ID" ]; then
  echo "Error: Set APPLE_ID (Apple ID email) and one of:"
  echo "  - APPLE_APP_SPECIFIC_PASSWORD  (App-Specific Password from appleid.apple.com)"
  echo "  - Or store password in Keychain: name=AC_PASSWORD, then use: APPLE_ID=you@email.com ./scripts/upload_customer_to_testflight.sh"
  echo "  - Or API Key: APPLE_API_KEY_ID + APPLE_API_ISSUER_ID (with .p8 in ~/.appstoreconnect/private_keys/)"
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
