# תיקון: infinite recursion ב־RLS על profiles

אם באפליקציה מופיעה השגיאה:

```
PostgrestException: infinite recursion detected in policy for relation "profiles"
```

זה קורה כי מדיניות "Admin can read all profiles" על טבלת `profiles` בודקת `EXISTS (SELECT ... FROM profiles ...)` — כלומר קוראת ל־`profiles` מתוך policy על `profiles`, וזה יוצר רקורסיה.

## מה לעשות

הרץ ב־**Supabase Dashboard** → **SQL Editor** (New query) את המיגרציה:

**קובץ:** `supabase/migrations/20260215000004_fix_profiles_rls_recursion.sql`

או העתק והרץ את התוכן:

```sql
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role = 'admin'
  );
$$;

DROP POLICY IF EXISTS "Admin can read all profiles" ON public.profiles;
CREATE POLICY "Admin can read all profiles" ON public.profiles
  FOR SELECT USING (public.is_admin());
```

אחרי ההרצה – רענן את אפליקציית הלקוח; מסעדות פתוחות (כולל מסעדת הדימו) אמורות להופיע בלי השגיאה.
