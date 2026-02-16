-- ETA snapshots for logging and future ML (prep/travel handoff drop-off breakdown).
CREATE TABLE IF NOT EXISTS public.eta_snapshots (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID REFERENCES public.orders(id) ON DELETE SET NULL,
  restaurant_id UUID REFERENCES public.restaurants(id) ON DELETE SET NULL,
  snapshot_type TEXT NOT NULL CHECK (snapshot_type IN ('discovery', 'pre_checkout', 'delivery_live')),
  eta_minutes INT,
  prep_minutes INT,
  travel_minutes INT,
  delivery_fee DECIMAL(10,2),
  from_lat DOUBLE PRECISION,
  from_lng DOUBLE PRECISION,
  to_lat DOUBLE PRECISION,
  to_lng DOUBLE PRECISION,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_eta_snapshots_order ON public.eta_snapshots(order_id);
CREATE INDEX IF NOT EXISTS idx_eta_snapshots_restaurant ON public.eta_snapshots(restaurant_id);
CREATE INDEX IF NOT EXISTS idx_eta_snapshots_created ON public.eta_snapshots(created_at);

ALTER TABLE public.eta_snapshots ENABLE ROW LEVEL SECURITY;

-- No policies: only service_role (Edge/Backend) can read/write; anon/authenticated have no access.

COMMENT ON TABLE public.eta_snapshots IS 'Log ETA results for analytics and future ML models (T_prep, T_travel, etc.).';
