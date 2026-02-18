# הרצת מיגרציה – איסוף עצמי (payment_method, order_type)

אם הזמנה עם **איסוף עצמי** נכשלת עם השגיאה:

```text
PGRST202: Could not find the function public.create_order_from_cart(...p_order_type, p_payment_method...)
```

הסיבה: בפרויקט Supabase עדיין רצה גרסה ישנה של הפונקציה (בלי `p_order_type` ו-`p_payment_method`). יש להריץ את המיגרציה שמעדכנת את הפונקציה והטבלאות.

## איך להריץ

### אפשרות 1: Supabase Dashboard (SQL Editor)

1. פתח [Supabase Dashboard](https://supabase.com/dashboard) → בחר את הפרויקט.
2. תפריט צד: **SQL Editor**.
3. העתק את **כל** התוכן של הקובץ:
   `supabase/migrations/20260220000001_payment_method_order_type_profile.sql`
4. הדבק בחלון ה-SQL ולחץ **Run**.

### אפשרות 2: Supabase CLI (אם הפרויקט מקושר)

משורש הפרויקט:

```bash
supabase link --project-ref YOUR_PROJECT_REF   # אם עדיין לא מקושר
supabase db push
```

אחרי ההרצה, הפונקציה `create_order_from_cart` תקבל 10 פרמטרים (כולל `p_order_type` ו-`p_payment_method`) ואיסוף עצמי יעבוד.
