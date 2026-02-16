-- Fix: infinite recursion in RLS policy on profiles.
-- The policy "Admin can read all profiles" used EXISTS (SELECT FROM profiles ...),
-- which re-triggered RLS on profiles and caused infinite recursion.
-- Solution: SECURITY DEFINER function that checks admin role without going through RLS.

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

-- Allow RLS to call this function when evaluating policies
GRANT EXECUTE ON FUNCTION public.is_admin() TO anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_admin() TO service_role;

-- Drop the recursive policy and recreate using is_admin()
DROP POLICY IF EXISTS "Admin can read all profiles" ON public.profiles;
CREATE POLICY "Admin can read all profiles" ON public.profiles
  FOR SELECT USING (public.is_admin());
