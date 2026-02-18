# Sentry ל-Edge Functions

Edge Functions בפרויקט (pre-checkout-eta, delivery-eta, discovery-eta, validate-promo, sign-payment-request) משתמשות ב-Sentry למעקב שגיאות כאשר משתנה הסביבה **SENTRY_DSN** מוגדר.

## הגדרה

1. צור פרויקט ב-[Sentry](https://sentry.io) (או השתמש בפרויקט קיים).
2. העתק את ה-**DSN** (מתחיל ב־`https://` ומסתיים במזהה פרויקט).
3. ב-Supabase Dashboard: **Project → Edge Functions → Secrets → Add new secret**
   - **Name:** `SENTRY_DSN`
   - **Value:** ה-DSN שהעתקת (למשל `https://xxx@xxx.ingest.sentry.io/1234567`).

אחרי השמירה, כל Edge Function שמופעלת תאתחל את Sentry (אם ה-DSN קיים) ותשלח אירועי שגיאות ב־`captureException`. ללא SENTRY_DSN – הקוד לא נכשל; פשוט לא נשלחים אירועים.

## אופציונלי: הגדרה מקומית

לבדיקות מקומיות עם `supabase functions serve` אפשר להעביר secrets בקובץ `.env.local` בתיקיית `supabase/` או דרך:

```bash
supabase secrets set SENTRY_DSN=https://xxx@xxx.ingest.sentry.io/xxx
```

(דורש `supabase link` ופרויקט מקושר.)
