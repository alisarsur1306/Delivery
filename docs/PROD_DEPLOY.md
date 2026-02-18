# עלייה לפרוד – סדר פעולות

מסמך זה מתאר את סדר הפעולות להכנת סביבת Production: **Supabase + Edge Functions + אפליקציות Flutter**.  
**שרת נפרד (Backend/Node) לא נטען ולא נבנה בפרוד** – כל הלוגיקה בצד שרת מתבצעת ב-Supabase (Auth, DB, Realtime, Edge Functions).  
אחרי שכל השלבים הושלמו, הרץ את [PROD_CHECK.md](PROD_CHECK.md) לבדיקות.

---

## 1. פרויקט Supabase (פרוד)

- אם עדיין אין פרויקט Supabase לפרוד: [Supabase Dashboard](https://supabase.com/dashboard) → **New Project** → בחר אזור (למשל Frankfurt לישראל).
- שמור את הערכים הבאים (נדרשים לשלבים 2, 4):
  - **Project URL** – למשל `https://xxxxx.supabase.co`  
    (Dashboard → Settings → API → Project URL)
  - **anon key** – מפתח ציבורי לאפליקציות  
    (Settings → API → Project API keys → anon public)
  - **service_role key** – לסקריפטים מקומיים (create-admin-user) ול־Edge Functions  
    (Settings → API → service_role)
  - **Database connection string** – אופציונלי; נדרש רק אם מריצים סקריפטים שצריכים חיבור ישיר ל-Postgres (Settings → Database → Connection string → URI)

---

## 2. מיגרציות ו־Auth ב־Supabase

### מיגרציות

- **אפשרות א' (Supabase CLI):**
  ```bash
  supabase link --project-ref <PROJECT_REF>
  supabase db push
  ```
  `PROJECT_REF` – מזהה הפרויקט (חלק מה־URL, למשל `xxxxx` מ־`https://xxxxx.supabase.co`).
- **אפשרות ב':** העתק את התוכן של הקבצים מתוך [supabase/migrations/](../supabase/migrations/) והרץ אותם ב־**SQL Editor** ב־Dashboard (לפי סדר התאריך בשם הקובץ).

### Authentication

- **Authentication → Providers → Email** = מופעל.
- **Confirm email** – כבוי אם רוצים כניסה מיד אחרי הרשמה; אחרת להשאיר מופעל (וידוא אימייל).
- (אופציונלי) **Leaked Password Protection** – מומלץ ([CODE_REVIEW_SECURITY.md](CODE_REVIEW_SECURITY.md)).

### Edge Functions

האפליקציה משתמשת ב־Edge Functions (pre-checkout-eta, delivery-eta, discovery-eta וכו'). יש לפרוס אותן לפרויקט Supabase אחרת יוחזר `NOT_FOUND`.

לאחר התקנת [Supabase CLI](https://supabase.com/docs/guides/cli) (למשל `brew install supabase/tap/supabase` ב-Mac):

1. **התחברות (פעם אחת):** `supabase login`
2. **קישור לפרויקט:** `supabase link --project-ref <PROJECT_REF>`  
   (PROJECT_REF = החלק מה-URL, למשל `sxbqadziceeivwsttbjr` מ־`https://sxbqadziceeivwsttbjr.supabase.co`)
3. **פריסת פונקציות:**  
   - כולן (מומלץ): `./scripts/deploy-edge-functions.sh` – מפריס את כולן ואז מגדיר `--no-verify-jwt` ל־pre-checkout-eta, discovery-eta, delivery-eta (anon key מורשה; אימות בתוך הפונקציה).  
   - ידנית: `supabase functions deploy` ואז למשל `supabase functions deploy pre-checkout-eta --no-verify-jwt` (וכן ל־discovery-eta, delivery-eta).  
   - בודדות: `supabase functions deploy pre-checkout-eta --no-verify-jwt`, `supabase functions deploy delivery-eta --no-verify-jwt`, `supabase functions deploy discovery-eta` (ולפי צורך: `validate-promo`, `sign-payment-request`).

משתני סביבה של פונקציות מגדירים ב-Dashboard: **Project → Edge Functions → (בחר פונקציה או "Add new secret") → Secrets**. מומלץ להגדיר:

- **SENTRY_DSN** – כתובת DSN של פרויקט Sentry (למשל `https://xxx@xxx.ingest.sentry.io/xxx`) כדי לאפשר מעקב שגיאות ב-Edge Functions (pre-checkout-eta, delivery-eta, sign-payment-request, validate-promo וכו'). ללא ערך – הפונקציות לא ישלחו אירועים ל-Sentry.
- **Hyp (תשלומים):** עבור `sign-payment-request` – `HYP_API_URL`, `HYP_USER`, `HYP_PASSWORD`, `HYP_TERMINAL_NUMBER`, `HYP_MID`, `HYP_REDIRECT_BASE_URL` (בסיס ל-success/error/cancel). ראה [PAYMENTS_HYP_ITA.md](PAYMENTS_HYP_ITA.md).
- **UPSTASH_REDIS_REST_URL**, **UPSTASH_REDIS_REST_TOKEN** – אופציונלי; ל-rate limiting ב-sign-payment-request ו-validate-promo.

אפשר גם להריץ את הסקריפט: `./scripts/deploy-edge-functions.sh` (דורש `SUPABASE_PROJECT_REF` או קישור קיים).

---

## 3. סקריפטים מקומיים (ללא שרת פרוד)

אין פריסת שרת Node בפרוד. האפליקציות מדברות רק עם Supabase. לפעולות מנהל (למשל יצירת אדמין) מריצים סקריפט מקומי:

- בתיקיית [backend/](../backend/) צור קובץ `.env` לפי [backend/.env.example](../backend/.env.example) עם:
  - `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` (מ־Dashboard → Settings → API).

- הרצת סקריפט יצירת אדמין (מהמכונה שלך):
  ```bash
  cd backend && node scripts/create-admin-user.js
  ```
  **צפוי:** "Profile updated to admin" או "Admin user created successfully".  
  אם יש שגיאה – וודא ש־`SUPABASE_URL` ו־`SUPABASE_SERVICE_ROLE_KEY` ב־`.env` תואמים לפרויקט הפרוד.

(הקוד ב־`backend/` נשמר לאופציה עתידית; לא נדרש לבנות או לפרוס שרת.)

---

## 4. אפליקציות Flutter – חיבור לפרוד

כל אפליקציה חייבת לקבל `SUPABASE_URL` ו־`SUPABASE_ANON_KEY` ב־**Release builds** (פרוד) דרך `--dart-define`. ב־debug אפשר להריץ בלי אם יש fallback מקומי, אך לפרוד מומלץ תמיד להעביר.

### הרצה עם משתני סביבה

הגדר פעם אחת:
```bash
export SUPABASE_URL=https://YOUR_PROJECT.supabase.co
export SUPABASE_ANON_KEY=your_anon_key
```

הרצת אפליקציה (משורש הפרויקט):

```bash
# לקוח
./scripts/run_customer.sh

# מסעדה
./scripts/run_partner.sh

# שליח
./scripts/run_courier.sh

# אדמין
./scripts/run_admin.sh
```

הסקריפטים מריצים `flutter run -d chrome` עם ה־dart-define. למכשיר פיזי: העבר `-d <device_id>` (הרץ `flutter devices` לרשימת מכשירים).  
ETA ודמי משלוח מסופקים על ידי Edge Functions (pre-checkout-eta וכו') – אין צורך ב־BACKEND_URL.

### הרצה ידנית

```bash
cd apps/customer_app && flutter run -d chrome \
  --dart-define=SUPABASE_URL=$SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY
```
אותו עיקרון ל־`partner_app`, `courier_app`, `admin_app`.

---

## 5. הרצת הבדיקות (PROD_CHECK)

אחרי ששלבים 1–4 הושלמו, הרץ את **כל** השלבים ב־**[PROD_CHECK.md](PROD_CHECK.md)**:

1. Supabase + סקריפט אדמין (create-admin-user).
2. Flutter – הרשמה/כניסה באפליקציית לקוח.
3. כניסת אדמין באפליקציית אדמין.

אם מופיע "Admin access only" – הרץ שוב את `node scripts/create-admin-user.js` או עדכן `profiles.role` ל־admin ב־Table Editor.

---

## אופציונלי: פרוד מלא (אפליקציות)

- **אפליקציית לקוח לחנות:** בנייה והעלאה ל־App Store ו־Google Play מתועדות ב־[CUSTOMER_APP_STORE_UPLOAD.md](CUSTOMER_APP_STORE_UPLOAD.md). הסקריפט `./scripts/build_customer_for_stores.sh` בונה IPA + App Bundle עם משתני Supabase מ־`backend/.env`.
- **כל האפליקציות ל־TestFlight:** [TESTFLIGHT_UPLOAD.md](TESTFLIGHT_UPLOAD.md). ב־Release build חובה להעביר `--dart-define=SUPABASE_URL=...` ו־`--dart-define=SUPABASE_ANON_KEY=...` גם בבנייה (למשל ב־CI או בסקריפט build).
