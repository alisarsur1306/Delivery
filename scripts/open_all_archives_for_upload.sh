#!/usr/bin/env bash
# פותח את כל ה-Archives ב-Xcode Organizer להעלאה ל-TestFlight
# אחרי שהקבצים נפתחים – לחץ Distribute App בכל חלון

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "פותח 4 Archives ב-Xcode..."
echo ""

for app in customer_app partner_app courier_app admin_app; do
  ARCHIVE="$ROOT/apps/$app/build/ios/archive/Runner.xcarchive"
  if [ -d "$ARCHIVE" ]; then
    echo ">>> $app"
    open "$ARCHIVE"
  else
    echo ">>> $app – Archive לא נמצא. הרץ: ./scripts/build_all_for_testflight.sh"
  fi
done

echo ""
echo "Xcode ייפתח עם Organizer. לכל אפליקציה:"
echo "  1. Distribute App"
echo "  2. App Store Connect → Upload"
echo "  3. אשר והעלה"
echo ""
