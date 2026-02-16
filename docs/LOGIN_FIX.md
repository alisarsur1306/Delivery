# תיקון כניסה – לא מצליח להתחבר

## אם אתה מנסה להיכנס כאדמין (admin_app)

יש שתי בעיות אפשריות:

### 1. אין לך סיסמה

המשתמש `alisarsur1306@gmail.com` נוצר עם סיסמה זמנית אקראית שהסקריפט לא הצליח להדפיס.

**פתרון:**

1. היכנס ל־[Supabase Dashboard](https://supabase.com/dashboard) → הפרויקט.
2. **Authentication** → **Users**.
3. מצא את המשתמש עם האימייל `alisarsur1306@gmail.com` ולחץ עליו.
4. לחץ **Send password recovery** (שלח אימייל לאיפוס סיסמה) או **Reset password** והגדר סיסמה חדשה ידועה לך.

אחרי איפוס – התחבר עם האימייל והסיסמה החדשה.

### 2. מופיע "Admin access only"

זה קורה כש־**role** של המשתמש ב־`profiles` לא מוגדר כ־`admin`.

**פתרון:**

1. Supabase Dashboard → **Table Editor** → **profiles**.
2. מצא את השורה של המשתמש (לפי **id** – זהה ל־User UID ב־Authentication → Users, או לפי **full_name** אם מופיע האימייל).
3. בשדה **role** בחר **admin** ושמור.

אחרי שמירה – נסה שוב כניסה באפליקציית האדמין.

---

## אם אתה מנסה להיכנס כאפליקציית לקוח/מסעדה/שליח

- ודא ש־**Email** provider פעיל: Supabase → **Authentication** → **Providers** → **Email** = On.
- אם אין לך חשבון – באפליקציית **לקוח** יש "Create account" (יצירת חשבון).
- אם שכחת סיסמה – כרגע אין "שכחתי סיסמה" באפליקציה; אפשר לאפס מ־Supabase Dashboard (Authentication → Users → המשתמש → Send password recovery).
