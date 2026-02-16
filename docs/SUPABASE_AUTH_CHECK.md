# בדיקה: הרשמה / כניסה לא עובדות

## 1. Provider של Email חייב להיות פעיל

ב־Supabase Dashboard:

- **Authentication** → **Providers**
- וודא ש־**Email** מופעל (Enabled).

אם Email כבוי, ההרשמה והכניסה לא יעבדו.

---

## 2. אימות אימייל (Confirm email)

**כדי שהרשמה תעביר ישר לבית (בלי אימייל):** ב-Supabase → **Authentication** → **Providers** → **Email** – כבה **Confirm email**. אז אחרי הרשמה יווצר session והאפליקציה תעביר אוטומטית ל־`/`.

- **Authentication** → **Providers** → **Email** → **Confirm email**

אם "Confirm email" **מופעל**:
- אחרי הרשמה נשלח אימייל עם קישור.
- המשתמש חייב ללחוץ על הקישור לפני שיוכל להתחבר.
- עד אז כניסה תכשל (למשל "Email not confirmed").

אם אתה ב־development ולא רוצה אימות אימייל:
- כבה **Confirm email**, או
- השתמש ב־**Authentication** → **Users** → שליחת "Magic link" / איפוס סיסמה למשתמש.

---

## 3. חיבור לטבלאות

האפליקציה **לא** כותבת ישירות ל־`profiles`.  
אחרי `signUp` ב־Auth, **טריגר** ב-DB יוצר שורה ב־`profiles`:

- טריגר: `on_auth_user_created` → פונקציה `handle_new_user()`
- מוגדר ב־`supabase/apply_migrations.sql`

אם הטבלאות נוצרו (הרצת המיגרציות), הטריגר קיים והשורה ב־`profiles` נוצרת אוטומטית בהרשמה.

---

## 4. סיכום

| בעיה | איפה לבדוק |
|------|-------------|
| "Invalid login credentials" | סיסמה/אימייל לא נכונים, או אימייל לא מאומת (Confirm email) |
| הרשמה לא מגיבה / שגיאה | Authentication → Providers → Email = ON |
| אין שורה ב־profiles אחרי הרשמה | וודא שהמיגרציות הורצו (טבלה + טריגר קיימים) |
