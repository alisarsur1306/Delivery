-- Phase 7: Replace remaining EXISTS (SELECT FROM profiles ...) with is_admin() to avoid
-- recursion risk and centralize admin checks. Applies to disputes, promo_codes, restaurants,
-- orders, order_items (policies that check admin via profiles subquery).

-- Disputes
DROP POLICY IF EXISTS "Admin can manage disputes" ON public.disputes;
CREATE POLICY "Admin can manage disputes" ON public.disputes
  FOR ALL USING (public.is_admin());

-- Promo codes (from 20260215000003)
DROP POLICY IF EXISTS "Admin can manage promo_codes" ON public.promo_codes;
CREATE POLICY "Admin can manage promo_codes" ON public.promo_codes
  FOR ALL USING (public.is_admin());

-- Restaurants: Admin can read all
DROP POLICY IF EXISTS "Admin can read all restaurants" ON public.restaurants;
CREATE POLICY "Admin can read all restaurants" ON public.restaurants
  FOR SELECT USING (public.is_admin());

-- Orders: Admin can read all
DROP POLICY IF EXISTS "Admin can read all orders" ON public.orders;
CREATE POLICY "Admin can read all orders" ON public.orders
  FOR SELECT USING (public.is_admin());

-- Order items: Read with order access (includes admin)
DROP POLICY IF EXISTS "Read order_items with order access" ON public.order_items;
CREATE POLICY "Read order_items with order access" ON public.order_items
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.orders o WHERE o.id = order_id AND (
      o.customer_id = auth.uid() OR
      o.courier_id = auth.uid() OR
      EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = o.restaurant_id AND r.partner_id = auth.uid()) OR
      public.is_admin()
    ))
  );
