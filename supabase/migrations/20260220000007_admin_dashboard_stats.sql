-- Admin dashboard stats via RPC (avoids pulling all orders to client).
-- Required by admin_app dashboard; if not applied, dashboard shows zeros and logs once.
-- To apply: Supabase MCP (apply_migration/execute_sql), SQL Editor, or supabase db push
CREATE OR REPLACE FUNCTION admin_dashboard_stats()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today_start TIMESTAMPTZ;
  v_week_start TIMESTAMPTZ;
  v_today_count INT;
  v_week_count INT;
  v_today_revenue NUMERIC := 0;
  v_week_revenue NUMERIC := 0;
  v_active_restaurants INT;
BEGIN
  v_today_start := date_trunc('day', now() AT TIME ZONE 'Asia/Jerusalem') AT TIME ZONE 'Asia/Jerusalem';
  v_week_start := v_today_start - (EXTRACT(ISODOW FROM (now() AT TIME ZONE 'Asia/Jerusalem'))::INT - 1) * INTERVAL '1 day';

  SELECT COUNT(*), COALESCE(SUM(total), 0)
  INTO v_today_count, v_today_revenue
  FROM orders
  WHERE status = 'DELIVERED'
    AND created_at >= v_today_start;

  SELECT COUNT(*), COALESCE(SUM(total), 0)
  INTO v_week_count, v_week_revenue
  FROM orders
  WHERE status = 'DELIVERED'
    AND created_at >= v_week_start;

  SELECT COUNT(*) INTO v_active_restaurants
  FROM restaurants
  WHERE is_open = true;

  RETURN jsonb_build_object(
    'today_count', v_today_count,
    'week_count', v_week_count,
    'today_revenue', v_today_revenue,
    'week_revenue', v_week_revenue,
    'active_restaurants', v_active_restaurants
  );
END;
$$;
