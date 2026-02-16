# כניסה אמיתית באפליקציה – בדיקה ידנית

אוטומציה של לחיצות במסך (דפדפן או integration test) לא הצליחה להשלים כניסה מהסביבה הזו. הכניסה עצמה עובדת – אומתה דרך ה-API.

## איך לעשות כניסה אמיתית ידנית

1. **הרץ את אפליקציית הלקוח**
   ```bash
   cd apps/customer_app && flutter run -d chrome
   ```
   (או `flutter run -d <device_id>` למכשיר.)

2. **פתח את המסך** – אמור להופיע מסך "Sign in".

3. **הזן פרטי משתמש בדיקה**
   - **Email:** `testflow-1771158424241@gmail.com`
   - **Password:** `TestPass123!`

4. **לחץ "Sign in"** – אמור לעבור למסך הבית.

משתמש הבדיקה נוצר עם הסקריפט `backend/scripts/test-auth-flow.js` (ללא שליחת אימייל).

## כניסה כאדמין

- **אפליקציה:** admin_app  
- **Email:** `alisarsur1306@gmail.com`  
- **Password:** מה שהגדרת ב-Supabase (איפוס סיסמה ב-Authentication → Users אם צריך).

## אוטומציה בעתיד

- במסך ההתחברות נוספו **Keys** (`auth_email`, `auth_password`, `auth_submit`) לשימוש ב-integration test.
- קובץ הבדיקה: `apps/customer_app/integration_test/app_test.dart`.
- להרצה כשהאפליקציה מציגה מסך auth (למשל אחרי ניקוי session):  
  `flutter drive --target=integration_test/app_test.dart --driver=test_driver/integration_test.dart -d macos`
