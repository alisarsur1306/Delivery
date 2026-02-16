-- View for "הכי נמכר" (best-selling menu items per restaurant).
CREATE OR REPLACE VIEW public.menu_item_sales AS
SELECT o.restaurant_id, oi.menu_item_id, count(*)::int AS sale_count
FROM public.order_items oi
JOIN public.orders o ON o.id = oi.order_id
GROUP BY o.restaurant_id, oi.menu_item_id;

-- Allow authenticated read (used by customer app to show popular items).
GRANT SELECT ON public.menu_item_sales TO authenticated;
