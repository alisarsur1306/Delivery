# שגיאות נפוצות ופתרונות

מסמך זה מרכז שגיאות שחזרו בפרויקט והפתרונות המהירים.

---

## 1. Postgres / Supabase API

### 42703 – column does not exist

**תיאור:** השגיאה מופיעה כשהאפליקציה או ה-API מבקשים עמודה שלא קיימת בטבלה (למשל אחרי שינוי סכמה שלא הופעל ב-DB).

**דוגמה:** `column restaurants_1.image_url does not exist` בשאילתה עם `restaurants(id, name, image_url)`.

**פתרון:**
- וודא שהמיגרציה שמגדירה את העמודה **הורצה** בפרויקט Supabase (SQL Editor או `supabase db push` או Supabase MCP).
- עמודה `restaurants.image_url` מוגדרת במיגרציה `20260220000002_ratings_addresses.sql`. אם הפעלת רק חלק מהקובץ, הרץ:
  ```sql
  ALTER TABLE restaurants ADD COLUMN IF NOT EXISTS image_url TEXT;
  ```

### PGRST202 – Could not find the function ... in the schema cache

**תיאור:** ה-PostgREST לא מוצא פונקציה עם החתימה שנשלחה (למשל RPC עם פרמטרים חדשים).

**דוגמה:** `create_order_from_cart(...p_order_type, p_payment_method...)` – הפונקציה ב-DB עדיין עם חתימה ישנה (בלי הפרמטרים האלה).

**פתרון:** הרץ את המיגרציה שמעדכנת את ה-RPC. למשל איסוף עצמי: `supabase/migrations/20260220000001_payment_method_order_type_profile.sql`. ראה [MIGRATION_PICKUP_ORDER_TYPE.md](MIGRATION_PICKUP_ORDER_TYPE.md).

### Admin dashboard – 404 על admin_dashboard_stats / סטטיסטיקות אפס

**תיאור:** באפליקציית Admin, הדשבורד קורא ל-RPC `admin_dashboard_stats` ומקבל 404 (הפונקציה לא קיימת ב-DB). האפליקציה מציגה אפסים ולא קורסת.

**פתרון:** הרץ את המיגרציה: `supabase/migrations/20260220000007_admin_dashboard_stats.sql` – דרך **Supabase MCP** (`apply_migration` / `execute_sql`), **SQL Editor** ב-Dashboard, או `supabase db push`. בפרויקט אין backend; מיגרציות רצות רק דרך Supabase.

### Policy "..." for table "..." already exists

**תיאור:** הרצה חוזרת של מיגרציה שיוצרת policy בלי `IF NOT EXISTS` (PostgreSQL לא תומך ב-IF NOT EXISTS ל-policies).

**פתרון:** המיגרציה כבר הופעלה; אין צורך להריץ שוב. אם מוסיפים שינויים – כתוב מיגרציה חדשה שמשתמשת ב־`DROP POLICY IF EXISTS` ואז `CREATE POLICY`.

---

## 2. Flutter / UI

### No TextDirection found (AlignmentDirectional)

**תיאור:** widget שמשתמש ב־`AlignmentDirectional` (למשל בתוך `LinearGradient`) רץ בהקשר שבו אין `Directionality` – למשל בתוך `shaderCallback` של `ShaderMask`, שאין בו גישה ל-context.

**פתרון:** ב־gradient/shader שנבנה ב־`shaderCallback` או ב־`paint()` השתמש ב־**`Alignment`** (ערכים מספריים) במקום `AlignmentDirectional`. ראה [.cursor/rules/flutter-rtl-shader-directionality.mdc](../.cursor/rules/flutter-rtl-shader-directionality.mdc).

### Menu / תפריט לא מופיע – Loading skeleton קורס

**תיאור:** במסך תפריט מסעדה מוצג skeleton (MenuItemSkeleton) ואז נזרקת שגיאת TextDirection; התפריט לא נטען.

**פתרון:** לרוב אותה סיבה – ShaderMask עם AlignmentDirectional. תקן את ה-skeleton (delivery_ui) לשימוש ב־Alignment, או וודא ש־Directionality עוטף את כל העץ לפני ה-skeleton.

---

## 3. Supabase CLI

### 'config.config' has invalid keys: project

**פתרון:** ב־`supabase/config.toml` החלף `[project]` + `id = "..."` ב־שורה אחת: `project_id = "delivery"` (או את ה-ref של הפרויקט). ראה [.cursor/rules/supabase-cli-config.mdc](../.cursor/rules/supabase-cli-config.mdc).

### Access token not provided (supabase link / db push)

**פתרון:** הרץ `supabase login` או הגדר `SUPABASE_ACCESS_TOKEN`. ללא זה אי אפשר להריץ `supabase link` או `supabase db push` מהמכונה.

---

## 4. מיגרציות – סדר הרצה

- **ALTER TYPE ... ADD VALUE** – מומלץ להריץ **לבד** (בקשה נפרדת) לפני שאר המיגרציה, במיוחד כשיש CREATE POLICY ו-CREATE TRIGGER באותו קובץ. דוגמה: [MIGRATION_RATINGS_ADDRESSES.md](MIGRATION_RATINGS_ADDRESSES.md).
- **הרצת מיגרציות:** Supabase MCP (`apply_migration` / `execute_sql`), SQL Editor ב-Dashboard, או `supabase db push` אחרי `supabase link`.

---

*לעדכון המסמך: כשאתה נתקל בשגיאה חוזרת עם פתרון ברור, הוסף סעיף כאן ועדכן את docs/MASTER_DOCS.md.*
