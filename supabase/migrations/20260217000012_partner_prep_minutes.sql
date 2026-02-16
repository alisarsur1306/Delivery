-- Partner-selected preparation time when approving order.
-- Set by partner at approval; order goes CREATED -> PREPARING with this value.
-- Options: 5, 10, 15, 20, 25, 30, 35 minutes.
ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS prep_minutes INT CHECK (prep_minutes IS NULL OR (prep_minutes >= 5 AND prep_minutes <= 60));

COMMENT ON COLUMN public.orders.prep_minutes IS 'Preparation time in minutes, set by partner when approving order. Overrides restaurant default for ETA calculation.';
