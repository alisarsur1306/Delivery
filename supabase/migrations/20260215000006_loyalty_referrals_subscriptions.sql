-- Loyalty, referrals, and premium subscriptions for growth.

-- Loyalty: points and streak per customer
CREATE TABLE IF NOT EXISTS public.loyalty_accounts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE UNIQUE,
  points INT NOT NULL DEFAULT 0 CHECK (points >= 0),
  streak_weeks INT NOT NULL DEFAULT 0,
  last_order_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_loyalty_accounts_user ON public.loyalty_accounts(user_id);
ALTER TABLE public.loyalty_accounts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users read own loyalty" ON public.loyalty_accounts FOR SELECT USING (user_id = auth.uid());

-- Referrals: referrer and referred user, status, reward
CREATE TABLE IF NOT EXISTS public.referrals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  referrer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  referred_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  referral_code TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'signed_up', 'first_order', 'rewarded')),
  created_at TIMESTAMPTZ DEFAULT now(),
  rewarded_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_referrals_referrer ON public.referrals(referrer_id);
CREATE INDEX IF NOT EXISTS idx_referrals_code ON public.referrals(referral_code);
ALTER TABLE public.referrals ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users read own referrals" ON public.referrals FOR SELECT USING (referrer_id = auth.uid() OR referred_id = auth.uid());
CREATE POLICY "Users insert own as referrer" ON public.referrals FOR INSERT WITH CHECK (referrer_id = auth.uid());
CREATE POLICY "Users can add self as referred" ON public.referrals FOR INSERT WITH CHECK (referred_id = auth.uid());

-- Resolve referrer by code so client can link referral (no need to expose profile read by code).
CREATE OR REPLACE FUNCTION public.get_referrer_id_by_code(code TEXT)
RETURNS UUID
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT id FROM public.profiles WHERE referral_code = code LIMIT 1;
$$;

-- Premium subscription (e.g. free delivery)
CREATE TABLE IF NOT EXISTS public.subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  plan TEXT NOT NULL DEFAULT 'premium' CHECK (plan IN ('premium', 'plus')),
  valid_until TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_subscriptions_user ON public.subscriptions(user_id);
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users read own subscription" ON public.subscriptions FOR SELECT USING (user_id = auth.uid());

-- Add referral_code to profiles for "my code"
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS referral_code TEXT UNIQUE;

-- Trigger: on order DELIVERED, add loyalty points (e.g. 1 point per 10 NIS, min 1)
CREATE OR REPLACE FUNCTION public.credit_loyalty_on_delivered()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.status = 'DELIVERED' AND (OLD.status IS NULL OR OLD.status IS DISTINCT FROM 'DELIVERED') THEN
    INSERT INTO public.loyalty_accounts (user_id, points, last_order_at, updated_at)
    VALUES (NEW.customer_id, GREATEST(1, FLOOR((NEW.total)::numeric / 10)::int), now(), now())
    ON CONFLICT (user_id) DO UPDATE SET
      points = loyalty_accounts.points + GREATEST(1, FLOOR((NEW.total)::numeric / 10)::int),
      last_order_at = now(),
      updated_at = now();
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS on_order_delivered_credit_loyalty ON public.orders;
CREATE TRIGGER on_order_delivered_credit_loyalty
  AFTER INSERT OR UPDATE OF status ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.credit_loyalty_on_delivered();
