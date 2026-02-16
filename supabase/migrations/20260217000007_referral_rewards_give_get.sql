-- Give $10 Get $10: when referred user's first order is DELIVERED, create promo codes for both.
-- 1. Add assigned_user_id to promo_codes for referral-earned coupons
ALTER TABLE public.promo_codes
  ADD COLUMN IF NOT EXISTS assigned_user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS idx_promo_codes_assigned_user ON public.promo_codes(assigned_user_id) WHERE assigned_user_id IS NOT NULL;

-- 2. Trigger: on order DELIVERED, check if customer is a referred user; if first order, reward both
CREATE OR REPLACE FUNCTION public.reward_referral_on_first_delivered()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ref RECORD;
  v_code_referrer TEXT;
  v_code_referred TEXT;
  v_valid_until TIMESTAMPTZ := now() + interval '30 days';
BEGIN
  IF NEW.status = 'DELIVERED' AND (OLD.status IS NULL OR OLD.status IS DISTINCT FROM 'DELIVERED') THEN
    SELECT id, referrer_id, referred_id INTO v_ref
    FROM public.referrals
    WHERE referred_id = NEW.customer_id
      AND status != 'rewarded'
    ORDER BY created_at ASC
    LIMIT 1;

    IF FOUND THEN
      UPDATE public.referrals
      SET status = 'rewarded', rewarded_at = now()
      WHERE id = v_ref.id;

      v_code_referrer := 'REF-' || upper(substring(gen_random_uuid()::text from 1 for 8));
      v_code_referred := 'REF-' || upper(substring(gen_random_uuid()::text from 1 for 8));

      WHILE EXISTS (SELECT 1 FROM public.promo_codes WHERE code = v_code_referrer) LOOP
        v_code_referrer := 'REF-' || upper(substring(gen_random_uuid()::text from 1 for 8));
      END LOOP;
      WHILE EXISTS (SELECT 1 FROM public.promo_codes WHERE code = v_code_referred) LOOP
        v_code_referred := 'REF-' || upper(substring(gen_random_uuid()::text from 1 for 8));
      END LOOP;

      INSERT INTO public.promo_codes (code, discount_type, value, valid_until, usage_limit, assigned_user_id)
      VALUES (v_code_referrer, 'fixed', 10, v_valid_until, 1, v_ref.referrer_id);

      INSERT INTO public.promo_codes (code, discount_type, value, valid_until, usage_limit, assigned_user_id)
      VALUES (v_code_referred, 'fixed', 10, v_valid_until, 1, v_ref.referred_id);
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_order_delivered_reward_referral ON public.orders;
CREATE TRIGGER on_order_delivered_reward_referral
  AFTER INSERT OR UPDATE OF status ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.reward_referral_on_first_delivered();
