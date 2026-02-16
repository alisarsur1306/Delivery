# עדכון חיבור Supabase (URL + מפתח)

## מה לבדוק

- **URL** – כרגע: `https://sxbqadziceeivwsttbjr.supabase.co` (השרת מגיב).
- **anon / Publishable key** – אם האפליקציות מחזירות 401 או שההרשמה/כניסה נכשלות, עדכן את המפתח.

## איפה מעדכנים את המפתח

1. **Supabase Dashboard** → הפרויקט שלך → **Settings** → **API** (או **API Keys**).
2. העתק אחד מהבאים:
   - **Publishable key** (מתחיל ב־`sb_publishable_...`) – לפרויקטים חדשים.
   - **anon public** (מפתח JWT ארוך, מתחיל ב־`eyJ...`) – ב־**Legacy API Keys**.
3. עדכן **בכל 4 האפליקציות** את המפתח ב־`main.dart`:

| אפליקציה | קובץ |
|----------|------|
| לקוח | `apps/customer_app/lib/main.dart` |
| מסעדה | `apps/partner_app/lib/main.dart` |
| שליח | `apps/courier_app/lib/main.dart` |
| אדמין | `apps/admin_app/lib/main.dart` |

בכל קובץ, בשורת `anonKey`, החלף את ה־`defaultValue` במפתח שהעתקת:

```dart
anonKey: const String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: 'המפתח_שהעתקת_מDashboard'),
```

## בדיקת החיבור אחרי עדכון

מהטרמינל (עם המפתח ב־env):

```bash
cd backend
SUPABASE_ANON_KEY="המפתח_שהעתקת" node scripts/check-supabase-connection.js
```

אם מופיע "חיבור Supabase תקין" – המפתח נכון ואפשר להריץ את האפליקציות.

## אם שינית פרויקט ב-Supabase (URL אחר)

אם עברת לפרויקט אחר, עדכן גם את ה־**URL** באותם קבצי `main.dart`:

```dart
url: const String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://PROJECT_REF.supabase.co'),
```

וכן ב־`backend/.env`: `SUPABASE_URL` ו־`DATABASE_URL` (ה-host ב-DATABASE_URL הוא `db.PROJECT_REF.supabase.co`).
