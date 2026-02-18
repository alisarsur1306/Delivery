# הרצת מיגרציה – דירוגים וכתובות (CANCELLED, order_reviews, saved_addresses)

מיגרציה: `supabase/migrations/20260220000002_ratings_addresses.sql`

---

## איך להריץ

### 1. ב-Cursor (Supabase MCP)

אמור ל-Agent:

1. **Run this SQL via Supabase MCP:**  
   `ALTER TYPE order_status ADD VALUE IF NOT EXISTS 'CANCELLED';`
2. **Then run the rest of the file**  
   `supabase/migrations/20260220000002_ratings_addresses.sql`  
   (כל הקובץ מלבד השורה הראשונה – ה-Agent יריץ קודם את ה-`ALTER TYPE` ואז את שאר ה-SQL).

---

### 2. ב-Supabase Dashboard

1. היכנס ל-[Supabase Dashboard](https://supabase.com/dashboard) → הפרויקט.
2. **SQL Editor**.
3. הדבק את **כל** התוכן של הקובץ  
   `supabase/migrations/20260220000002_ratings_addresses.sql`
4. **Run**.

---

### 3. אם אתה רוצה שאני אריץ (מחוץ ל-Dashboard)

שלח את **Database URL** העדכני:

- Dashboard → **Settings** → **Database** → **Connection string** → **URI**  
  (למשל `postgresql://postgres.[ref]:[YOUR-PASSWORD]@aws-0-[region].pooler.supabase.com:6543/postgres`)

עם ה-URL אפשר להריץ את ה-SQL מקומית (למשל עם `psql` או סקריפט Node).
