# סביבות (Environments)

## Local

- **Supabase:** הרצה מקומית עם Supabase CLI (`supabase start`) או חיבור לפרויקט קיים ב-Dashboard.
- **מפתחות:** העתק מ-Supabase Dashboard → Settings → API (anon, service_role). הגדר ב-`backend/.env` ו/או ב-Flutter via `--dart-define=SUPABASE_URL=...`.
- **מיגרציות:** הרצה ידנית ב-SQL Editor או `supabase db push` אחרי `supabase link`.

## Staging

- **Supabase:** פרויקט Supabase נפרד (מומלץ). הגדר `SUPABASE_URL` ו-`SUPABASE_ANON_KEY` (ו-service_role) לסביבה זו.
- **אפליקציות:** build עם `--dart-define=FLUTTER_ENV=staging` ו-`--dart-define=SUPABASE_URL=...` (או קובץ env).

## Production

- **Supabase:** הפרויקט החי. מפתחות ייעודיים ל-Production.
- **סודות:** API keys למפות, תשלומים, Redis (Upstash), Sentry DSN – ב-Supabase Edge Secrets (אין שרת Backend נפרד בפרוד). לא להעלות מפתחות ל-Git.
- **מיגרציות:** רק אחרי ולידציה ב-CI (ראו `.github/workflows/supabase-migrations.yml`) ואישור. להריץ מיגרציות דרך Dashboard או `supabase db push` לאחר link לפרויקט Production.

## סיכום

| סביבה   | SUPABASE_URL / keys     | הערות                          |
|---------|--------------------------|---------------------------------|
| Local   | מהדשבורד או supabase start | פיתוח מקומי                     |
| Staging | פרויקט נפרד             | בדיקות לפני Production         |
| Production | פרויקט חי             | מפתחות ייחודיים, סודות ב-Secrets |
