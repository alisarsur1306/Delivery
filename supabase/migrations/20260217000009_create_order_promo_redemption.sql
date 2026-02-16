-- When create_order uses a promo code, record redemption and enforce usage_limit.
-- Requires promo_redemptions table (20260217000008) and assigned_user_id on promo_codes (20260217000007).

CREATE OR REPLACE FUNCTION public.create_order_from_cart(
  p_restaurant_id UUID,
  p_delivery_address TEXT,
  p_delivery_notes TEXT DEFAULT NULL,
  p_delivery_fee DECIMAL(10,2) DEFAULT 0,
  p_eta_minutes INT DEFAULT NULL,
  p_promo_discount DECIMAL(10,2) DEFAULT 0,
  p_promo_code TEXT DEFAULT NULL,
  p_items JSONB DEFAULT '[]'::jsonb
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_customer_id UUID := auth.uid();
  v_customer_name TEXT;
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
  v_validated_selected JSONB := '[]'::jsonb;
  v_validated_discount DECIMAL(10,2) := 0;
  v_promo_record RECORD;
  v_redemption_count INT;
BEGIN
  IF v_customer_id IS NULL THEN RAISE EXCEPTION 'Unauthorized'; END IF;

  SELECT full_name INTO v_customer_name FROM public.profiles WHERE id = v_customer_id;

  IF LENGTH(COALESCE(p_delivery_address, '')) < 5 OR LENGTH(p_delivery_address) > 500 THEN
    RAISE EXCEPTION 'Invalid delivery address length';
  END IF;
  IF p_delivery_notes IS NOT NULL AND LENGTH(p_delivery_notes) > 500 THEN
    RAISE EXCEPTION 'Invalid delivery notes length';
  END IF;

  SELECT is_open INTO v_restaurant_open FROM public.restaurants WHERE id = p_restaurant_id;
  IF NOT FOUND OR NOT v_restaurant_open THEN
    RAISE EXCEPTION 'Restaurant not found or closed';
  END IF;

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
    FROM public.menu_items mi
    JOIN public.menu_groups mg ON mg.id = mi.group_id
    WHERE mi.id = v_menu_item_id AND mg.restaurant_id = p_restaurant_id
      AND COALESCE(mi.is_available, true) = true;

    IF v_base_price IS NULL THEN RAISE EXCEPTION 'Invalid menu item: %', v_menu_item_id; END IF;

    v_modifiers_extra := 0;
    v_validated_selected := '[]'::jsonb;
    v_modifiers_json := v_item->'modifiers';

    IF v_modifiers_json IS NOT NULL AND v_modifiers_json != 'null'::jsonb THEN
      v_selected := v_modifiers_json->'selected';
      IF jsonb_typeof(v_selected) = 'array' AND jsonb_array_length(v_selected) > 0 THEN
        IF v_mi_modifiers IS NULL OR v_mi_modifiers = 'null'::jsonb THEN
          RAISE EXCEPTION 'Menu item % does not support modifiers', v_menu_item_id;
        END IF;
        FOR v_opt IN SELECT * FROM jsonb_array_elements(v_selected)
        LOOP
          SELECT (o->>'price')::DECIMAL INTO v_opt_price
          FROM jsonb_array_elements(v_mi_modifiers->'groups') AS g,
               jsonb_array_elements(g->'options') AS o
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

  IF p_promo_discount > 0 OR (p_promo_code IS NOT NULL AND TRIM(COALESCE(p_promo_code, '')) != '') THEN
    IF p_promo_code IS NULL OR TRIM(p_promo_code) = '' THEN
      RAISE EXCEPTION 'Promo discount requires valid promo code';
    END IF;
    SELECT id, discount_type, value, valid_until, assigned_user_id, usage_limit INTO v_promo_record
    FROM public.promo_codes WHERE code = UPPER(TRIM(p_promo_code));
    IF NOT FOUND THEN RAISE EXCEPTION 'Invalid promo code'; END IF;
    IF v_promo_record.assigned_user_id IS NOT NULL AND v_promo_record.assigned_user_id != v_customer_id THEN
      RAISE EXCEPTION 'This promo code is not for you';
    END IF;
    IF v_promo_record.valid_until IS NOT NULL AND v_promo_record.valid_until < now() THEN
      RAISE EXCEPTION 'Promo code expired';
    END IF;
    SELECT count(*)::INT INTO v_redemption_count FROM public.promo_redemptions WHERE promo_code_id = v_promo_record.id;
    IF COALESCE(v_promo_record.usage_limit, 999999) <= v_redemption_count THEN
      RAISE EXCEPTION 'Promo code limit reached';
    END IF;
    IF v_promo_record.discount_type = 'percent' THEN
      v_validated_discount := (v_subtotal * (v_promo_record.value::numeric / 100));
    ELSE
      v_validated_discount := LEAST(v_subtotal, v_promo_record.value::numeric);
    END IF;
    IF p_promo_discount > v_validated_discount THEN RAISE EXCEPTION 'Invalid promo discount'; END IF;
  ELSIF p_promo_discount < 0 OR p_promo_discount > v_subtotal THEN
    RAISE EXCEPTION 'Invalid promo discount';
  ELSE
    v_validated_discount := p_promo_discount;
  END IF;

  v_total := v_subtotal + p_delivery_fee - v_validated_discount;
  IF v_total < 0 THEN v_total := 0; END IF;

  INSERT INTO public.orders (customer_id, restaurant_id, status, delivery_address, delivery_notes, total, delivery_fee, eta_minutes, customer_name)
  VALUES (v_customer_id, p_restaurant_id, 'CREATED', p_delivery_address, NULLIF(TRIM(COALESCE(p_delivery_notes, '')), ''),
    v_total, p_delivery_fee, p_eta_minutes, COALESCE(NULLIF(TRIM(v_customer_name), ''), 'לקוח'))
  RETURNING id INTO v_order_id;

  IF p_promo_discount > 0 AND v_promo_record.id IS NOT NULL THEN
    INSERT INTO public.promo_redemptions (promo_code_id, order_id, user_id)
    VALUES (v_promo_record.id, v_order_id, v_customer_id);
  END IF;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_menu_item_id := (v_item->>'menu_item_id')::UUID;
    v_qty := GREATEST(0, COALESCE((v_item->>'quantity')::INT, 0));
    IF v_qty <= 0 THEN CONTINUE; END IF;

    SELECT mi.price, mi.modifiers INTO v_base_price, v_mi_modifiers
    FROM public.menu_items mi
    JOIN public.menu_groups mg ON mg.id = mi.group_id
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
          SELECT (o->>'price')::DECIMAL INTO v_opt_price
          FROM jsonb_array_elements(v_mi_modifiers->'groups') AS g,
               jsonb_array_elements(g->'options') AS o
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
