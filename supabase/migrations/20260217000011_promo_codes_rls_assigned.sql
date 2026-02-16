-- Restrict promo_codes read: users can only see public codes or their own assigned codes.

DROP POLICY IF EXISTS "Anyone can read promo_codes" ON public.promo_codes;

CREATE POLICY "Users read public or own assigned promos" ON public.promo_codes
  FOR SELECT USING (
    assigned_user_id IS NULL
    OR assigned_user_id = auth.uid()
  );
