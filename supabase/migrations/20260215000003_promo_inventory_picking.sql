-- Stage 7: promo_codes, menu_items.is_available, order_items.picking_status

-- Promo codes for checkout
CREATE TABLE IF NOT EXISTS public.promo_codes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT NOT NULL UNIQUE,
  discount_type TEXT NOT NULL CHECK (discount_type IN ('percent', 'fixed')),
  value DECIMAL(10,2) NOT NULL CHECK (value > 0),
  valid_until TIMESTAMPTZ,
  usage_limit INT,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_promo_codes_code ON public.promo_codes(code);

ALTER TABLE public.promo_codes ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can read promo_codes" ON public.promo_codes
  FOR SELECT USING (true);

CREATE POLICY "Admin can manage promo_codes" ON public.promo_codes
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
  );

-- Menu item availability (partner can toggle)
ALTER TABLE public.menu_items
  ADD COLUMN IF NOT EXISTS is_available BOOLEAN NOT NULL DEFAULT true;

-- Picking status for partner (optional: pending / partial / substitutes_offered)
ALTER TABLE public.order_items
  ADD COLUMN IF NOT EXISTS picking_status TEXT DEFAULT 'pending' CHECK (picking_status IN ('pending', 'partial', 'substitutes_offered'));
