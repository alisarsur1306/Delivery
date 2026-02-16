-- Stage 2: Modifiers (JSONB), ETA, delivery fee, payment status, invoice ref, prep/delivery radius
-- Do not edit applied migrations; this adds new columns and optional user_addresses.

-- menu_items: modifiers (flexible add-ons), prep time, category for search/filter
ALTER TABLE public.menu_items
  ADD COLUMN IF NOT EXISTS modifiers JSONB,
  ADD COLUMN IF NOT EXISTS prep_time_minutes INT,
  ADD COLUMN IF NOT EXISTS category TEXT;

-- order_items: snapshot of selected modifiers at order time
ALTER TABLE public.order_items
  ADD COLUMN IF NOT EXISTS modifiers JSONB;

-- orders: delivery fee, ETA, payment and invoice (Hyp/ITA)
ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS delivery_fee DECIMAL(10,2) DEFAULT 0 CHECK (delivery_fee >= 0),
  ADD COLUMN IF NOT EXISTS eta_minutes INT,
  ADD COLUMN IF NOT EXISTS payment_status TEXT DEFAULT 'pending' CHECK (payment_status IN ('pending', 'paid', 'refunded')),
  ADD COLUMN IF NOT EXISTS invoice_ref TEXT;

-- restaurants: default prep speed and delivery radius for availability/pricing
ALTER TABLE public.restaurants
  ADD COLUMN IF NOT EXISTS prep_speed_minutes INT DEFAULT 30,
  ADD COLUMN IF NOT EXISTS delivery_radius_km DECIMAL(6,2);

-- Optional: customer addresses for geo search and distance (pre-checkout ETA)
CREATE TABLE IF NOT EXISTS public.user_addresses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  label TEXT,
  address_text TEXT NOT NULL,
  lat DOUBLE PRECISION,
  lng DOUBLE PRECISION,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_user_addresses_user ON public.user_addresses(user_id);

ALTER TABLE public.user_addresses ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can manage own addresses" ON public.user_addresses
  FOR ALL USING (user_id = auth.uid());
