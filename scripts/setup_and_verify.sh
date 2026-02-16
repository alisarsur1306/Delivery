#!/usr/bin/env bash
# מריץ את כל השלבים: אדמין, בדיקת Auth, ומדפיס פרטי כניסה.
set -e
cd "$(dirname "$0")/../backend"

echo "=== 1. עדכון אדמין ==="
node scripts/create-admin-user.js

echo ""
echo "=== 2. יצירת משתמש בדיקה ואימות כניסה ==="
node scripts/test-auth-flow.js

echo ""
echo "=== 3. סיום ==="
echo "פרטי כניסה למשתמש בדיקה (לאפליקציית לקוח):"
echo "  Email: testflow-1771159396720@gmail.com (או מהפלט של test-auth-flow)"
echo "  Password: TestPass123!"
echo ""
echo "להרצת האפליקציה: cd apps/customer_app && flutter run -d chrome"
echo "ואז התחבר עם הפרטים above."
