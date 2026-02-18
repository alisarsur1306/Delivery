-- Migrations are applied only via Supabase (no backend): Supabase MCP (apply_migration / execute_sql), SQL Editor, or supabase db push.
-- Run this file once in Supabase Dashboard → SQL Editor (New query) if the project is brand new.
-- If you already ran some migrations, run only the remaining ones from supabase/migrations/ in order:
--   20260115000001_initial_schema.sql
--   20260115000002_rls.sql
--   20260215000001_modifiers_eta_payment.sql
--   20260215000002_disputes.sql
--   20260215000003_promo_inventory_picking.sql

-- ========== 1. Initial schema ==========
CREATE TYPE app_role AS ENUM ('customer', 'partner', 'courier', 'admin');

CREATE TYPE order_status AS ENUM (
  'CREATED',
  'CONFIRMED',
  'REJECTED',
  'PREPARING',
  'READY_FOR_PICKUP',
  'OUT_FOR_DELIVERY',
  'DELIVERED'
);

CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT,
  avatar_url TEXT,
  role app_role NOT NULL DEFAULT 'customer',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.restaurants (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  lat DOUBLE PRECISION,
  lng DOUBLE PRECISION,
  address TEXT,
  is_open BOOLEAN NOT NULL DEFAULT false,
  partner_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.menu_groups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  restaurant_id UUID NOT NULL REFERENCES public.restaurants(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  sort_order INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.menu_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id UUID NOT NULL REFERENCES public.menu_groups(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  price DECIMAL(10,2) NOT NULL CHECK (price >= 0),
  description TEXT,
  image_url TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  restaurant_id UUID NOT NULL REFERENCES public.restaurants(id) ON DELETE CASCADE,
  courier_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  status order_status NOT NULL DEFAULT 'CREATED',
  delivery_address TEXT NOT NULL,
  delivery_notes TEXT,
  total DECIMAL(10,2) NOT NULL CHECK (total >= 0),
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.order_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  menu_item_id UUID NOT NULL REFERENCES public.menu_items(id) ON DELETE CASCADE,
  quantity INT NOT NULL CHECK (quantity > 0),
  price_snapshot DECIMAL(10,2) NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE public.courier_locations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  courier_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  lat DOUBLE PRECISION NOT NULL,
  lng DOUBLE PRECISION NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(order_id)
);

CREATE INDEX idx_restaurants_partner ON public.restaurants(partner_id);
CREATE INDEX idx_restaurants_is_open ON public.restaurants(is_open) WHERE is_open = true;
CREATE INDEX idx_menu_groups_restaurant ON public.menu_groups(restaurant_id);
CREATE INDEX idx_menu_items_group ON public.menu_items(group_id);
CREATE INDEX idx_orders_customer ON public.orders(customer_id);
CREATE INDEX idx_orders_restaurant ON public.orders(restaurant_id);
CREATE INDEX idx_orders_courier ON public.orders(courier_id);
CREATE INDEX idx_orders_status ON public.orders(status);
CREATE INDEX idx_order_items_order ON public.order_items(order_id);
CREATE INDEX idx_courier_locations_order ON public.courier_locations(order_id);

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, role)
  VALUES (NEW.id, COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.email), 'customer');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

ALTER PUBLICATION supabase_realtime ADD TABLE public.orders;
ALTER PUBLICATION supabase_realtime ADD TABLE public.courier_locations;

-- ========== 2. RLS ==========
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.restaurants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.menu_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.menu_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.courier_locations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can read own profile" ON public.profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "Admin can read all profiles" ON public.profiles FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'));

CREATE POLICY "Anyone can read open restaurants" ON public.restaurants FOR SELECT USING (is_open = true);
CREATE POLICY "Partner can read own restaurants" ON public.restaurants FOR SELECT USING (partner_id = auth.uid());
CREATE POLICY "Partner can insert own restaurant" ON public.restaurants FOR INSERT WITH CHECK (partner_id = auth.uid());
CREATE POLICY "Partner can update own restaurant" ON public.restaurants FOR UPDATE USING (partner_id = auth.uid());
CREATE POLICY "Admin can read all restaurants" ON public.restaurants FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'));

CREATE POLICY "Anyone can read menu_groups" ON public.menu_groups FOR SELECT USING (true);
CREATE POLICY "Partner can manage menu_groups for own restaurant" ON public.menu_groups FOR ALL USING (
  EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = restaurant_id AND r.partner_id = auth.uid()));

CREATE POLICY "Anyone can read menu_items" ON public.menu_items FOR SELECT USING (true);
CREATE POLICY "Partner can manage menu_items for own restaurant" ON public.menu_items FOR ALL USING (
  EXISTS (SELECT 1 FROM public.menu_groups g JOIN public.restaurants r ON r.id = g.restaurant_id WHERE g.id = group_id AND r.partner_id = auth.uid()));

CREATE POLICY "Customer can read own orders" ON public.orders FOR SELECT USING (customer_id = auth.uid());
CREATE POLICY "Customer can insert orders" ON public.orders FOR INSERT WITH CHECK (customer_id = auth.uid());
CREATE POLICY "Partner can read restaurant orders" ON public.orders FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = restaurant_id AND r.partner_id = auth.uid()));
CREATE POLICY "Partner can update restaurant orders status" ON public.orders FOR UPDATE USING (
  EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = restaurant_id AND r.partner_id = auth.uid()));
CREATE POLICY "Courier can read assigned orders" ON public.orders FOR SELECT USING (courier_id = auth.uid());
CREATE POLICY "Courier can update assigned orders" ON public.orders FOR UPDATE USING (courier_id = auth.uid());
CREATE POLICY "Admin can read all orders" ON public.orders FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'));

CREATE POLICY "Read order_items with order access" ON public.order_items FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.orders o WHERE o.id = order_id AND (
    o.customer_id = auth.uid() OR o.courier_id = auth.uid() OR
    EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = o.restaurant_id AND r.partner_id = auth.uid()) OR
    EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'))));
CREATE POLICY "Insert order_items with order" ON public.order_items FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.orders o WHERE o.id = order_id AND o.customer_id = auth.uid()));

CREATE POLICY "Courier can update own location for assigned order" ON public.courier_locations FOR ALL USING (courier_id = auth.uid());
CREATE POLICY "Courier can insert own location" ON public.courier_locations FOR INSERT WITH CHECK (courier_id = auth.uid());
CREATE POLICY "Customer can read location for own order" ON public.courier_locations FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.orders o WHERE o.id = order_id AND o.customer_id = auth.uid()));
CREATE POLICY "Courier can read own locations" ON public.courier_locations FOR SELECT USING (courier_id = auth.uid());

-- ========== 3. Modifiers, ETA, payment, user_addresses ==========
ALTER TABLE public.menu_items ADD COLUMN IF NOT EXISTS modifiers JSONB, ADD COLUMN IF NOT EXISTS prep_time_minutes INT, ADD COLUMN IF NOT EXISTS category TEXT;
ALTER TABLE public.order_items ADD COLUMN IF NOT EXISTS modifiers JSONB;
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS delivery_fee DECIMAL(10,2) DEFAULT 0 CHECK (delivery_fee >= 0), ADD COLUMN IF NOT EXISTS eta_minutes INT, ADD COLUMN IF NOT EXISTS payment_status TEXT DEFAULT 'pending' CHECK (payment_status IN ('pending', 'paid', 'refunded')), ADD COLUMN IF NOT EXISTS invoice_ref TEXT;
ALTER TABLE public.restaurants ADD COLUMN IF NOT EXISTS prep_speed_minutes INT DEFAULT 30, ADD COLUMN IF NOT EXISTS delivery_radius_km DECIMAL(6,2);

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
CREATE POLICY "Users can manage own addresses" ON public.user_addresses FOR ALL USING (user_id = auth.uid());

-- ========== 4. Disputes ==========
CREATE TABLE IF NOT EXISTS public.disputes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  raised_by TEXT NOT NULL CHECK (raised_by IN ('customer', 'partner', 'courier')),
  type TEXT,
  description TEXT,
  attachments_urls JSONB DEFAULT '[]',
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved')),
  created_at TIMESTAMPTZ DEFAULT now(),
  resolved_at TIMESTAMPTZ,
  resolved_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL
);
CREATE INDEX IF NOT EXISTS idx_disputes_order ON public.disputes(order_id);
CREATE INDEX IF NOT EXISTS idx_disputes_status ON public.disputes(status);
ALTER TABLE public.disputes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Admin can manage disputes" ON public.disputes FOR ALL USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'));
CREATE POLICY "User can insert dispute for own order" ON public.disputes FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.orders o LEFT JOIN public.restaurants r ON r.id = o.restaurant_id WHERE o.id = order_id AND (
    (o.customer_id = auth.uid() AND raised_by = 'customer') OR (o.courier_id = auth.uid() AND raised_by = 'courier') OR (r.partner_id = auth.uid() AND raised_by = 'partner'))));

-- ========== 5. Promo, is_available, picking_status ==========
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
CREATE POLICY "Anyone can read promo_codes" ON public.promo_codes FOR SELECT USING (true);
CREATE POLICY "Admin can manage promo_codes" ON public.promo_codes FOR ALL USING (
  EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin'));

ALTER TABLE public.menu_items ADD COLUMN IF NOT EXISTS is_available BOOLEAN NOT NULL DEFAULT true;
ALTER TABLE public.order_items ADD COLUMN IF NOT EXISTS picking_status TEXT DEFAULT 'pending' CHECK (picking_status IN ('pending', 'partial', 'substitutes_offered'));

-- ========== 6. Fix profiles RLS infinite recursion ==========
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin');
$$;
GRANT EXECUTE ON FUNCTION public.is_admin() TO anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_admin() TO service_role;
DROP POLICY IF EXISTS "Admin can read all profiles" ON public.profiles;
CREATE POLICY "Admin can read all profiles" ON public.profiles FOR SELECT USING (public.is_admin());
CREATE POLICY "Admin can update profiles" ON public.profiles FOR UPDATE USING (public.is_admin());
CREATE POLICY "Admin can insert restaurants" ON public.restaurants FOR INSERT WITH CHECK (public.is_admin());
CREATE POLICY "Admin can update restaurants" ON public.restaurants FOR UPDATE USING (public.is_admin());
CREATE POLICY "Admin can update orders" ON public.orders FOR UPDATE USING (public.is_admin());

-- ========== 7. Secure checkout RPC (with modifiers support) ==========
-- See supabase/migrations/20260216000001_modifiers_checkout.sql
CREATE OR REPLACE FUNCTION public.create_order_from_cart(
  p_restaurant_id UUID,
  p_delivery_address TEXT,
  p_delivery_notes TEXT DEFAULT NULL,
  p_delivery_fee DECIMAL(10,2) DEFAULT 0,
  p_eta_minutes INT DEFAULT NULL,
  p_promo_discount DECIMAL(10,2) DEFAULT 0,
  p_items JSONB DEFAULT '[]'::jsonb
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_customer_id UUID := auth.uid();
  v_order_id UUID;
  v_subtotal DECIMAL(10,2) := 0;
  v_total DECIMAL(10,2);
  v_item JSONB;
  v_menu_item_id UUID;
  v_qty INT;
  v_base_price DECIMAL(10,2);
  v_modifiers_json JSONB;
  v_modifiers_extra DECIMAL(10,2) := 0;
  v_item_price DECIMAL(10,2);
  v_selected JSONB;
  v_opt JSONB;
  v_mi_modifiers JSONB;
  v_opt_price DECIMAL(10,2);
  v_restaurant_open BOOLEAN;
  v_validated_selected JSONB;
BEGIN
  IF v_customer_id IS NULL THEN RAISE EXCEPTION 'Unauthorized'; END IF;
  IF LENGTH(COALESCE(p_delivery_address, '')) < 5 OR LENGTH(p_delivery_address) > 500 THEN
    RAISE EXCEPTION 'Invalid delivery address length';
  END IF;
  IF p_delivery_notes IS NOT NULL AND LENGTH(p_delivery_notes) > 500 THEN
    RAISE EXCEPTION 'Invalid delivery notes length';
  END IF;
  SELECT is_open INTO v_restaurant_open FROM public.restaurants WHERE id = p_restaurant_id;
  IF NOT FOUND OR NOT v_restaurant_open THEN RAISE EXCEPTION 'Restaurant not found or closed'; END IF;
  IF p_delivery_fee < 0 OR p_delivery_fee > 100 THEN RAISE EXCEPTION 'Invalid delivery fee'; END IF;
  IF p_eta_minutes IS NOT NULL AND (p_eta_minutes < 5 OR p_eta_minutes > 180) THEN
    RAISE EXCEPTION 'Invalid ETA';
  END IF;
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_menu_item_id := (v_item->>'menu_item_id')::UUID;
    v_qty := GREATEST(0, COALESCE((v_item->>'quantity')::INT, 0));
    IF v_qty <= 0 THEN CONTINUE; END IF;
    SELECT mi.price, mi.modifiers INTO v_base_price, v_mi_modifiers
    FROM public.menu_items mi JOIN public.menu_groups mg ON mg.id = mi.group_id
    WHERE mi.id = v_menu_item_id AND mg.restaurant_id = p_restaurant_id AND COALESCE(mi.is_available, true) = true;
    IF v_base_price IS NULL THEN RAISE EXCEPTION 'Invalid menu item: %', v_menu_item_id; END IF;
    v_modifiers_extra := 0;
    v_modifiers_json := v_item->'modifiers';
    IF v_modifiers_json IS NOT NULL AND v_modifiers_json != 'null'::jsonb THEN
      v_selected := v_modifiers_json->'selected';
      IF jsonb_typeof(v_selected) = 'array' AND jsonb_array_length(v_selected) > 0 THEN
        IF v_mi_modifiers IS NULL OR v_mi_modifiers = 'null'::jsonb THEN
          RAISE EXCEPTION 'Menu item % does not support modifiers', v_menu_item_id;
        END IF;
        FOR v_opt IN SELECT * FROM jsonb_array_elements(v_selected)
        LOOP
          v_opt_price := NULL;
          SELECT (o->>'price')::DECIMAL INTO v_opt_price
          FROM jsonb_array_elements(v_mi_modifiers->'groups') AS g, jsonb_array_elements(g->'options') AS o
          WHERE (g->>'id') = (v_opt->>'groupId') AND (o->>'id') = (v_opt->>'optionId') LIMIT 1;
          IF v_opt_price IS NULL THEN RAISE EXCEPTION 'Invalid modifier option for menu item %', v_menu_item_id; END IF;
          IF v_opt_price != COALESCE((v_opt->>'price')::DECIMAL, -999) THEN
            RAISE EXCEPTION 'Modifier price mismatch for menu item %', v_menu_item_id;
          END IF;
          v_modifiers_extra := v_modifiers_extra + v_opt_price;
        END LOOP;
      END IF;
    END IF;
    v_item_price := v_base_price + v_modifiers_extra;
    v_subtotal := v_subtotal + (v_item_price * v_qty);
  END LOOP;
  IF v_subtotal <= 0 THEN RAISE EXCEPTION 'Cart is empty or invalid'; END IF;
  IF p_promo_discount < 0 OR p_promo_discount > v_subtotal THEN RAISE EXCEPTION 'Invalid promo discount'; END IF;
  v_total := v_subtotal + p_delivery_fee - p_promo_discount;
  IF v_total < 0 THEN v_total := 0; END IF;
  INSERT INTO public.orders (customer_id, restaurant_id, status, delivery_address, delivery_notes, total, delivery_fee, eta_minutes)
  VALUES (v_customer_id, p_restaurant_id, 'CREATED', p_delivery_address, NULLIF(TRIM(COALESCE(p_delivery_notes, '')), ''), v_total, p_delivery_fee, p_eta_minutes)
  RETURNING id INTO v_order_id;
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_menu_item_id := (v_item->>'menu_item_id')::UUID;
    v_qty := GREATEST(0, COALESCE((v_item->>'quantity')::INT, 0));
    IF v_qty <= 0 THEN CONTINUE; END IF;
    SELECT mi.price, mi.modifiers INTO v_base_price, v_mi_modifiers
    FROM public.menu_items mi JOIN public.menu_groups mg ON mg.id = mi.group_id
    WHERE mi.id = v_menu_item_id AND mg.restaurant_id = p_restaurant_id;
    IF v_base_price IS NULL THEN CONTINUE; END IF;
    v_modifiers_extra := 0;
    v_validated_selected := NULL;
    v_modifiers_json := v_item->'modifiers';
    IF v_modifiers_json IS NOT NULL AND v_modifiers_json != 'null'::jsonb THEN
      v_selected := v_modifiers_json->'selected';
      IF jsonb_typeof(v_selected) = 'array' AND jsonb_array_length(v_selected) > 0 AND v_mi_modifiers IS NOT NULL THEN
        v_validated_selected := jsonb_build_object('selected', v_selected);
        FOR v_opt IN SELECT * FROM jsonb_array_elements(v_selected)
        LOOP
          v_opt_price := NULL;
          SELECT (o->>'price')::DECIMAL INTO v_opt_price
          FROM jsonb_array_elements(v_mi_modifiers->'groups') AS g, jsonb_array_elements(g->'options') AS o
          WHERE (g->>'id') = (v_opt->>'groupId') AND (o->>'id') = (v_opt->>'optionId') LIMIT 1;
          IF v_opt_price IS NOT NULL THEN v_modifiers_extra := v_modifiers_extra + v_opt_price; END IF;
        END LOOP;
      END IF;
    END IF;
    v_item_price := v_base_price + v_modifiers_extra;
    INSERT INTO public.order_items (order_id, menu_item_id, quantity, price_snapshot, modifiers)
    VALUES (v_order_id, v_menu_item_id, v_qty, v_item_price, v_validated_selected);
  END LOOP;
  RETURN v_order_id;
END;
$$;
REVOKE EXECUTE ON FUNCTION public.create_order_from_cart(UUID, TEXT, TEXT, DECIMAL, INT, DECIMAL, JSONB) FROM anon;
GRANT EXECUTE ON FUNCTION public.create_order_from_cart(UUID, TEXT, TEXT, DECIMAL, INT, DECIMAL, JSONB) TO authenticated;
