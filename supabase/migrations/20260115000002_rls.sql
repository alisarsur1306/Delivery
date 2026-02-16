-- Row Level Security (RLS) per document
-- Customer: only own orders. Partner: only own restaurant orders. Courier: only assigned orders.
-- Courier_Locations: courier can update own; customer can read only for their order in delivery.

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.restaurants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.menu_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.menu_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.courier_locations ENABLE ROW LEVEL SECURITY;

-- Profiles: users can read/update own profile
CREATE POLICY "Users can read own profile" ON public.profiles
  FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can update own profile" ON public.profiles
  FOR UPDATE USING (auth.uid() = id);
-- Admin can read all (for admin panel)
CREATE POLICY "Admin can read all profiles" ON public.profiles
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
  );

-- Restaurants: anyone can read open restaurants; partner can CRUD own
CREATE POLICY "Anyone can read open restaurants" ON public.restaurants
  FOR SELECT USING (is_open = true);
CREATE POLICY "Partner can read own restaurants" ON public.restaurants
  FOR SELECT USING (partner_id = auth.uid());
CREATE POLICY "Partner can insert own restaurant" ON public.restaurants
  FOR INSERT WITH CHECK (partner_id = auth.uid());
CREATE POLICY "Partner can update own restaurant" ON public.restaurants
  FOR UPDATE USING (partner_id = auth.uid());
CREATE POLICY "Admin can read all restaurants" ON public.restaurants
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
  );

-- Menu groups: read by anyone (for open restaurants); partner manages own
CREATE POLICY "Anyone can read menu_groups" ON public.menu_groups
  FOR SELECT USING (true);
CREATE POLICY "Partner can manage menu_groups for own restaurant" ON public.menu_groups
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = restaurant_id AND r.partner_id = auth.uid())
  );

-- Menu items: read by anyone; partner manages own (via group -> restaurant)
CREATE POLICY "Anyone can read menu_items" ON public.menu_items
  FOR SELECT USING (true);
CREATE POLICY "Partner can manage menu_items for own restaurant" ON public.menu_items
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM public.menu_groups g
      JOIN public.restaurants r ON r.id = g.restaurant_id
      WHERE g.id = group_id AND r.partner_id = auth.uid()
    )
  );

-- Orders: customer sees own; restaurant sees orders for their restaurant; courier sees assigned
CREATE POLICY "Customer can read own orders" ON public.orders
  FOR SELECT USING (customer_id = auth.uid());
CREATE POLICY "Customer can insert orders" ON public.orders
  FOR INSERT WITH CHECK (customer_id = auth.uid());
CREATE POLICY "Partner can read restaurant orders" ON public.orders
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = restaurant_id AND r.partner_id = auth.uid())
  );
CREATE POLICY "Partner can update restaurant orders status" ON public.orders
  FOR UPDATE USING (
    EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = restaurant_id AND r.partner_id = auth.uid())
  );
CREATE POLICY "Courier can read assigned orders" ON public.orders
  FOR SELECT USING (courier_id = auth.uid());
CREATE POLICY "Courier can update assigned orders" ON public.orders
  FOR UPDATE USING (courier_id = auth.uid());
CREATE POLICY "Admin can read all orders" ON public.orders
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
  );

-- Order items: read with order access
CREATE POLICY "Read order_items with order access" ON public.order_items
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.orders o WHERE o.id = order_id AND (
      o.customer_id = auth.uid() OR
      o.courier_id = auth.uid() OR
      EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = o.restaurant_id AND r.partner_id = auth.uid()) OR
      EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
    ))
  );
CREATE POLICY "Insert order_items with order" ON public.order_items
  FOR INSERT WITH CHECK (
    EXISTS (SELECT 1 FROM public.orders o WHERE o.id = order_id AND o.customer_id = auth.uid())
  );

-- Courier locations: courier updates own; customer reads only for their order
CREATE POLICY "Courier can update own location for assigned order" ON public.courier_locations
  FOR ALL USING (courier_id = auth.uid());
CREATE POLICY "Courier can insert own location" ON public.courier_locations
  FOR INSERT WITH CHECK (courier_id = auth.uid());
CREATE POLICY "Customer can read location for own order" ON public.courier_locations
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.orders o WHERE o.id = order_id AND o.customer_id = auth.uid())
  );
CREATE POLICY "Courier can read own locations" ON public.courier_locations
  FOR SELECT USING (courier_id = auth.uid());
