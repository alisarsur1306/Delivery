-- Update streak_weeks when order is DELIVERED. Streak = consecutive weeks with at least one delivered order.

CREATE OR REPLACE FUNCTION public.update_loyalty_streak(p_user_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_streak INT := 0;
  v_week TIMESTAMPTZ;
  v_prev_week TIMESTAMPTZ := NULL;
  v_row RECORD;
BEGIN
  FOR v_row IN
    SELECT date_trunc('week', o.updated_at) AS wk
    FROM public.orders o
    WHERE o.customer_id = p_user_id AND o.status = 'DELIVERED'
    ORDER BY wk DESC
  LOOP
    v_week := v_row.wk;
    IF v_prev_week IS NULL THEN
      v_streak := 1;
      v_prev_week := v_week;
    ELSIF v_prev_week - v_week = interval '7 days' THEN
      v_streak := v_streak + 1;
      v_prev_week := v_week;
    ELSE
      EXIT;
    END IF;
  END LOOP;

  INSERT INTO public.loyalty_accounts (user_id, streak_weeks, last_order_at, updated_at)
  VALUES (p_user_id, v_streak, now(), now())
  ON CONFLICT (user_id) DO UPDATE SET
    streak_weeks = v_streak,
    last_order_at = now(),
    updated_at = now();
END;
$$;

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
    PERFORM public.update_loyalty_streak(NEW.customer_id);
  END IF;
  RETURN NEW;
END;
$$;
