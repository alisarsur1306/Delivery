-- Security: Server-side order creation with price validation.
-- Prevents price tampering: prices are read from menu_items, not from client.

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
  v_price DECIMAL(10,2);
  v_restaurant_open BOOLEAN;
BEGIN
  IF v_customer_id IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  -- Validate input length (prevents abuse / DoS)
  IF LENGTH(COALESCE(p_delivery_address, '')) < 5 OR LENGTH(p_delivery_address) > 500 THEN
    RAISE EXCEPTION 'Invalid delivery address length';
  END IF;
  IF p_delivery_notes IS NOT NULL AND LENGTH(p_delivery_notes) > 500 THEN
    RAISE EXCEPTION 'Invalid delivery notes length';
  END IF;

  -- Validate restaurant exists and is open
  SELECT is_open INTO v_restaurant_open
  FROM public.restaurants
  WHERE id = p_restaurant_id;
  IF NOT FOUND OR NOT v_restaurant_open THEN
    RAISE EXCEPTION 'Restaurant not found or closed';
  END IF;

  -- Validate delivery_fee range (0-100)
  IF p_delivery_fee < 0 OR p_delivery_fee > 100 THEN
    RAISE EXCEPTION 'Invalid delivery fee';
  END IF;

  -- Validate eta_minutes range (5-180) if provided
  IF p_eta_minutes IS NOT NULL AND (p_eta_minutes < 5 OR p_eta_minutes > 180) THEN
    RAISE EXCEPTION 'Invalid ETA';
  END IF;

  -- Build subtotal from DB prices only (prevents price tampering)
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_menu_item_id := (v_item->>'menu_item_id')::UUID;
    v_qty := GREATEST(0, COALESCE((v_item->>'quantity')::INT, 0));
    IF v_qty <= 0 THEN CONTINUE; END IF;

    SELECT mi.price INTO v_price
    FROM public.menu_items mi
    JOIN public.menu_groups mg ON mg.id = mi.group_id
    WHERE mi.id = v_menu_item_id
      AND mg.restaurant_id = p_restaurant_id
      AND COALESCE(mi.is_available, true) = true;

    IF v_price IS NULL THEN
      RAISE EXCEPTION 'Invalid menu item: %', v_menu_item_id;
    END IF;
    v_subtotal := v_subtotal + (v_price * v_qty);
  END LOOP;

  IF v_subtotal <= 0 THEN
    RAISE EXCEPTION 'Cart is empty or invalid';
  END IF;

  -- Cap promo_discount at subtotal
  IF p_promo_discount < 0 OR p_promo_discount > v_subtotal THEN
    RAISE EXCEPTION 'Invalid promo discount';
  END IF;

  v_total := v_subtotal + p_delivery_fee - p_promo_discount;
  IF v_total < 0 THEN v_total := 0; END IF;

  -- Insert order
  INSERT INTO public.orders (
    customer_id, restaurant_id, status, delivery_address, delivery_notes,
    total, delivery_fee, eta_minutes
  )
  VALUES (
    v_customer_id, p_restaurant_id, 'CREATED', p_delivery_address, NULLIF(TRIM(COALESCE(p_delivery_notes, '')), ''),
    v_total, p_delivery_fee, p_eta_minutes
  )
  RETURNING id INTO v_order_id;

  -- Insert order_items with SERVER prices only
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_menu_item_id := (v_item->>'menu_item_id')::UUID;
    v_qty := GREATEST(0, COALESCE((v_item->>'quantity')::INT, 0));
    IF v_qty <= 0 THEN CONTINUE; END IF;

    SELECT mi.price INTO v_price
    FROM public.menu_items mi
    JOIN public.menu_groups mg ON mg.id = mi.group_id
    WHERE mi.id = v_menu_item_id AND mg.restaurant_id = p_restaurant_id;

    IF v_price IS NOT NULL THEN
      INSERT INTO public.order_items (order_id, menu_item_id, quantity, price_snapshot)
      VALUES (v_order_id, v_menu_item_id, v_qty, v_price);
    END IF;
  END LOOP;

  RETURN v_order_id;
END;
$$;

-- Grant execute to authenticated users only
REVOKE EXECUTE ON FUNCTION public.create_order_from_cart(UUID, TEXT, TEXT, DECIMAL, INT, DECIMAL, JSONB) FROM anon;
GRANT EXECUTE ON FUNCTION public.create_order_from_cart(UUID, TEXT, TEXT, DECIMAL, INT, DECIMAL, JSONB) TO authenticated;
