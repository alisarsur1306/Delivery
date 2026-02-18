-- ============================================================
-- Opening Hours + Courier Online Status + Auto-Assignment
-- ============================================================

-- 1A: Opening hours — JSONB on restaurants
-- Format: {"0":{"open":"10:00","close":"22:00"}, "5":{"open":"10:00","close":"15:00"}}
-- Key = day of week (0=Sunday..6=Saturday), value = hours, missing key = closed
ALTER TABLE public.restaurants
  ADD COLUMN IF NOT EXISTS opening_hours JSONB;

-- 1B: Courier — online status + last known location (independent of orders)
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS is_online BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS last_lat DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS last_lng DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS last_location_at TIMESTAMPTZ;

-- 1C: Index for finding online couriers quickly
CREATE INDEX IF NOT EXISTS idx_profiles_online_couriers
  ON public.profiles (is_online) WHERE role = 'courier' AND is_online = true;

-- 1D: Function — is restaurant currently open (hours + manual override)
CREATE OR REPLACE FUNCTION is_restaurant_currently_open(
  p_is_open BOOLEAN,
  p_opening_hours JSONB
) RETURNS BOOLEAN AS $$
DECLARE
  v_now TIMESTAMPTZ := now() AT TIME ZONE 'Asia/Jerusalem';
  v_day INT := EXTRACT(DOW FROM v_now)::INT; -- 0=Sun
  v_time TEXT := to_char(v_now, 'HH24:MI');
  v_hours JSONB;
BEGIN
  -- Manual override: if partner closed it, it's closed
  IF NOT p_is_open THEN RETURN false; END IF;
  -- No schedule defined: rely on is_open flag alone
  IF p_opening_hours IS NULL THEN RETURN p_is_open; END IF;
  -- Check day schedule
  v_hours := p_opening_hours -> v_day::TEXT;
  IF v_hours IS NULL THEN RETURN false; END IF;
  -- Check time range
  RETURN v_time >= (v_hours ->> 'open') AND v_time <= (v_hours ->> 'close');
END;
$$ LANGUAGE plpgsql STABLE;

-- 1E: Function — auto-assign nearest online courier
CREATE OR REPLACE FUNCTION auto_assign_nearest_courier(p_order_id UUID)
RETURNS UUID AS $$
DECLARE
  v_order RECORD;
  v_restaurant RECORD;
  v_courier_id UUID;
BEGIN
  SELECT * INTO v_order FROM orders WHERE id = p_order_id;
  IF v_order IS NULL OR v_order.status != 'READY_FOR_PICKUP' THEN RETURN NULL; END IF;
  IF v_order.order_type = 'pickup' THEN RETURN NULL; END IF;
  IF v_order.courier_id IS NOT NULL THEN RETURN v_order.courier_id; END IF;

  SELECT * INTO v_restaurant FROM restaurants WHERE id = v_order.restaurant_id;
  IF v_restaurant IS NULL OR v_restaurant.lat IS NULL THEN RETURN NULL; END IF;

  -- Find nearest online courier with recent location (< 30 min)
  -- who is not already on a delivery
  SELECT p.id INTO v_courier_id
  FROM profiles p
  WHERE p.role = 'courier'
    AND p.is_online = true
    AND p.last_lat IS NOT NULL
    AND p.last_location_at > now() - INTERVAL '30 minutes'
    AND NOT EXISTS (
      SELECT 1 FROM orders o
      WHERE o.courier_id = p.id AND o.status = 'OUT_FOR_DELIVERY'
    )
  ORDER BY
    (p.last_lat - v_restaurant.lat)^2 + (p.last_lng - v_restaurant.lng)^2
  LIMIT 1;

  IF v_courier_id IS NOT NULL THEN
    UPDATE orders SET courier_id = v_courier_id WHERE id = p_order_id;
  END IF;

  RETURN v_courier_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 1F: Trigger — when order becomes READY_FOR_PICKUP, try auto-assign
CREATE OR REPLACE FUNCTION trg_auto_assign_on_ready() RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'READY_FOR_PICKUP'
     AND (OLD.status IS DISTINCT FROM 'READY_FOR_PICKUP')
     AND NEW.courier_id IS NULL
     AND NEW.order_type != 'pickup'
  THEN
    PERFORM auto_assign_nearest_courier(NEW.id);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_order_auto_assign ON orders;
CREATE TRIGGER trg_order_auto_assign
  AFTER UPDATE ON orders
  FOR EACH ROW
  EXECUTE FUNCTION trg_auto_assign_on_ready();
