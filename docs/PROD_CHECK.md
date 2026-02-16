# בדיקת Prod – רשימת בדיקה

הרץ את השלבים האלה כדי לוודא שהכל עובד בסביבת prod.  
לסדר העלייה לפרוד (Supabase, Backend, Flutter) ראו [PROD_DEPLOY.md](PROD_DEPLOY.md).

---

## בדיקה עד הסוף (מה צריך + סדר פעולות)

### מה צריך לפני שמתחילים

1. **Supabase**
   - מיגרציות הורצו (טבלאות קיימות) – אם לא: `supabase db push` או SQL Editor → הרץ את הקבצים מ־`supabase/migrations/`.
   - **Authentication → Providers → Email** = מופעל.
   - **Authentication → Providers → Email → Leaked Password Protection** = מומלץ להפעיל (ראו [CODE_REVIEW_SECURITY.md](CODE_REVIEW_SECURITY.md)).
   - **Confirm email**: לכבות אם רוצים כניסה מיד אחרי הרשמה; אחרת להשאיר מופעל ולאמת אימייל.

2. **Backend (אופציונלי ל־Auth)**
   - `backend/.env` עם `DATABASE_URL`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`.
   - הרצת `node scripts/create-admin-user.js` – כדי ש־`alisarsur1306@gmail.com` יהיה עם role אדמין.

3. **מכשיר / דפדפן**
   - מכשיר מחובר (`flutter devices`) או Chrome (`flutter run -d chrome`).

### סדר הבדיקה

| # | פעולה | איך | צפוי |
|---|--------|-----|------|
| 1 | הרצת אפליקציית לקוח | `export SUPABASE_URL=... SUPABASE_ANON_KEY=...` ואז `./scripts/run_customer.sh` (או device id) | האפליקציה נפתחת במסך כניסה |
| 2 | הרשמה | "Create account" → אימייל (לא alisarsur1306 כי קיים), סיסמה, שם → Sign up | מעבר למסך הבית, או הודעה "נשלח אימייל לאימות" |
| 3 | וידוא ב-DB | Supabase → Table Editor → **profiles** | שורה חדשה עם ה־email שהרשמת |
| 4 | כניסה | Sign in עם אותו אימייל וסיסמה | מעבר למסך הבית |
| 5 | אדמין | הרץ אפליקציית אדמין → Sign in עם `alisarsur1306@gmail.com` + סיסמה | מעבר ל־dashboard (בלי "Admin access only") |

אם בשלב 2 או 4 יש שגיאה – בדוק ב-Supabase: Providers → Email מופעל, ו־Confirm email (אם מופעל – צריך ללחוץ על קישור באימייל).  
אם בשלב 5 מופיע "Admin access only" – הרץ `node scripts/create-admin-user.js` או עדכן ב־profiles את ה־role ל־admin.

## 1. Supabase + DB

```bash
cd backend
node scripts/create-admin-user.js
```

**צפוי:** "Profile updated to admin" או "Admin user created successfully".  
אם יש שגיאה – בדוק `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` ו־`DATABASE_URL` ב־`.env`.

---

## 2. Backend

```bash
cd backend
npm run dev
```

בטרמינל אחר (מקומי):

```bash
curl http://localhost:3000/api/health
```

**פרוד (Render):** `curl https://delivery-backend-e75e.onrender.com/api/health` → `{"ok":true}`.

**צפוי:** `{"ok":true}`.  
אם Backend לא עולה – בדוק ש־`DATABASE_URL` נכון (סיסמה, host). אם פורט 3000 תפוס, עצור את התהליך הישן או שנה `PORT` ב־`.env`.

---

## 3. אפליקציות Flutter

כל אפליקציה מחוברת ל־Supabase. ב־**Release builds** (פרודקשן) חובה להעביר `--dart-define=SUPABASE_URL=...` ו־`--dart-define=SUPABASE_ANON_KEY=...` – אחרת האפליקציה תזרוק שגיאה בהפעלה. ב־debug משתמשים ב־fallback מקומי.

וודא:

- **Authentication → Providers → Email** מופעל ב-Supabase.
- אם יש "Confirm email" – או לכבות לפיתוח, או לאמת אימייל אחרי הרשמה.

הרצה (פרוד – חובה עם dart-define). הגדר משתני סביבה ואז הרץ מהשורש:

```bash
export SUPABASE_URL=... SUPABASE_ANON_KEY=...
./scripts/run_customer.sh   # לקוח
./scripts/run_partner.sh    # מסעדה
./scripts/run_courier.sh    # שליח
./scripts/run_admin.sh      # אדמין
```

למכשיר פיזי: ערוך את הסקריפט והחלף `-d chrome` ב־`-d <device_id>`, או הרץ ידנית:
`cd apps/customer_app && flutter run -d <device_id> --dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY`  
`device_id` – הרץ `flutter devices` כדי לראות.

---

## 4. כניסת אדמין

1. התחבר לאפליקציית האדמין עם `alisarsur1306@gmail.com` והסיסמה (איפוס סיסמה ב-Supabase אם צריך).
2. אם מופיע "Admin access only" – הרץ שוב את `node scripts/create-admin-user.js` או עדכן ידנית ב־Table Editor → profiles → role = admin.

---

## סיכום

| רכיב        | איך בודקים                          |
|------------|--------------------------------------|
| Supabase   | סקריפט create-admin-user רץ בהצלחה  |
| Backend    | מקומי: `curl http://localhost:3000/api/health`. פרוד: `curl https://delivery-backend-e75e.onrender.com/api/health` → `{"ok":true}` |
| Flutter    | הרשמה/כניסה עובדות באפליקציית לקוח  |
| אדמין     | כניסה עם alisarsur1306@gmail.com עובדת באפליקציית אדמין |
