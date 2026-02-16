# עלייה לפרוד – סדר פעולות

מסמך זה מתאר את סדר הפעולות להכנת סביבת Production (Supabase, Backend, אפליקציות Flutter).  
אחרי שכל השלבים הושלמו, הרץ את [PROD_CHECK.md](PROD_CHECK.md) לבדיקות.

---

## 1. פרויקט Supabase (פרוד)

- אם עדיין אין פרויקט Supabase לפרוד: [Supabase Dashboard](https://supabase.com/dashboard) → **New Project** → בחר אזור (למשל Frankfurt לישראל).
- שמור את הערכים הבאים (נדרשים לשלבים 3 ו־4):
  - **Project URL** – למשל `https://xxxxx.supabase.co`  
    (Dashboard → Settings → API → Project URL)
  - **anon key** – מפתח ציבורי לאפליקציות  
    (Settings → API → Project API keys → anon public)
  - **service_role key** – לשימוש רק בשרת/סקריפטים  
    (Settings → API → service_role)
  - **JWT Secret** – לא נדרש ל־Backend (אימות Supabase מתבצע מול JWKS דרך SUPABASE_URL).
  - **Database connection string** – לחיבור ה־Backend ל־Postgres  
    (Settings → Database → Connection string → URI)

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
   - כולן: `supabase functions deploy`  
   - או בודדות: `supabase functions deploy pre-checkout-eta`, `supabase functions deploy delivery-eta`, `supabase functions deploy discovery-eta` (ולפי צורך: `validate-promo`, `sign-payment-request`)

משתני סביבה של פונקציות (למשל `GOOGLE_MAPS_API_KEY`, `UPSTASH_REDIS_REST_URL`) מגדירים ב-Dashboard: **Project → Edge Functions → שם הפונקציה → Settings → Secrets**.

אפשר גם להריץ את הסקריפט: `./scripts/deploy-edge-functions.sh` (דורש `SUPABASE_PROJECT_REF` או קישור קיים).

---

## 3. Backend – סביבת פרוד

השרת בפרוד (Render) זמין ב־**https://delivery-backend-e75e.onrender.com**. בדיקת health:  
`curl https://delivery-backend-e75e.onrender.com/api/health` → `{"ok":true}`.

- בתיקיית [backend/](../backend/) צור קובץ `.env` (או עדכן קיים) לפי [backend/.env.example](../backend/.env.example) עם ערכי **פרוד**:
  - `DATABASE_URL` – חיבור ל־Postgres (מ־Dashboard → Settings → Database).
  - `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` (אימות JWT מתבצע מול JWKS – אין צורך ב־SUPABASE_JWT_SECRET).
  - `JWT_SECRET` – נדרש רק ל־routes שמשתמשים ב־auth.js; לא נדרש לאימות Supabase.
  - `NODE_ENV=production` אם מריצים את ה־Backend כפרוד.
  - `ALLOWED_ORIGINS` – דומיינים/פורטים שמהם מגישים את האפליקציות. ב־Render יש להוסיף את `https://delivery-backend-e75e.onrender.com` ואת מקור אפליקציית הלקוח (למשל Flutter Web URL או `http://localhost:...` לבדיקות).

- הרצת סקריפט יצירת אדמין:
  ```bash
  cd backend && node scripts/create-admin-user.js
  ```
  **צפוי:** "Profile updated to admin" או "Admin user created successfully".  
  אם יש שגיאה – וודא ש־`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` ו־`DATABASE_URL` ב־`.env` תואמים לפרויקט הפרוד.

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

אם רוצים שאפליקציית הלקוח תקבל ETA/דמי משלוח מה-Backend (במקום Edge Function), הגדר גם `BACKEND_URL` והרץ עם הסקריפט (או העבר ידנית):  
`--dart-define=BACKEND_URL=https://delivery-backend-e75e.onrender.com`  
או: `export BACKEND_URL=https://delivery-backend-e75e.onrender.com` לפני `./scripts/run_customer.sh`.

### הרצה ידנית

```bash
cd apps/customer_app && flutter run -d chrome \
  --dart-define=SUPABASE_URL=$SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY
```

(אם משתמשים ב-Backend ל-ETA: הוסף `--dart-define=BACKEND_URL=$BACKEND_URL`.)  
אותו עיקרון ל־`partner_app`, `courier_app`, `admin_app`.

---

## 5. הרצת הבדיקות (PROD_CHECK)

אחרי ששלבים 1–4 הושלמו, הרץ את **כל** השלבים ב־**[PROD_CHECK.md](PROD_CHECK.md)**:

1. Supabase + DB (create-admin-user).
2. Backend – מקומי: `npm run dev` ו־`curl http://localhost:3000/api/health`. פרוד: `curl https://delivery-backend-e75e.onrender.com/api/health` → `{"ok":true}`.
3. Flutter – הרשמה/כניסה באפליקציית לקוח.
4. כניסת אדמין באפליקציית אדמין.

אם מופיע "Admin access only" – הרץ שוב את `node scripts/create-admin-user.js` או עדכן `profiles.role` ל־admin ב־Table Editor.

---

## אופציונלי: פרוד מלא (הוסטינג + אפליקציות)

- **Backend בהוסטינג:** לפריסת ה־Backend (לא רק localhost) – העלה לשירות (Railway, Render, Fly.io וכו') עם אותם משתני סביבה והגדר `ALLOWED_ORIGINS` בהתאם.
- **אפליקציות לטסטרים:** העלאה ל־TestFlight (iOS) מתועדת ב־[TESTFLIGHT_UPLOAD.md](TESTFLIGHT_UPLOAD.md). ב־Release build חובה להעביר `--dart-define=SUPABASE_URL=...` ו־`--dart-define=SUPABASE_ANON_KEY=...` גם בבנייה (למשל ב־CI או בסקריפט build).
