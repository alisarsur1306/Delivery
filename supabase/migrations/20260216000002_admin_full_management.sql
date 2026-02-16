-- Admin full management: profiles UPDATE, restaurants INSERT/UPDATE, orders UPDATE
-- Uses is_admin() from 20260215000004

-- Profiles: Admin can update (role, full_name, avatar_url)
CREATE POLICY "Admin can update profiles" ON public.profiles
  FOR UPDATE USING (public.is_admin());

-- Restaurants: Admin can insert and update
CREATE POLICY "Admin can insert restaurants" ON public.restaurants
  FOR INSERT WITH CHECK (public.is_admin());
CREATE POLICY "Admin can update restaurants" ON public.restaurants
  FOR UPDATE USING (public.is_admin());

-- Orders: Admin can update (status changes for emergencies)
CREATE POLICY "Admin can update orders" ON public.orders
  FOR UPDATE USING (public.is_admin());
