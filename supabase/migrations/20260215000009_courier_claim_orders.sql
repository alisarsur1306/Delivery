-- E2E fix: Courier must see available orders (READY_FOR_PICKUP, no courier) and claim them.
-- Before: Courier could only read/update orders where courier_id = auth.uid(), so "Take" and available list failed.

-- Orders: Courier can read assigned orders OR available-to-claim (READY_FOR_PICKUP, no courier)
DROP POLICY IF EXISTS "Courier can read assigned orders" ON public.orders;
CREATE POLICY "Courier can read assigned or available orders" ON public.orders
  FOR SELECT USING (
    courier_id = auth.uid()
    OR (status = 'READY_FOR_PICKUP' AND courier_id IS NULL)
  );

-- Orders: Courier can update assigned orders OR claim an available order (then WITH CHECK ensures courier_id = self)
DROP POLICY IF EXISTS "Courier can update assigned orders" ON public.orders;
CREATE POLICY "Courier can update assigned or claim orders" ON public.orders
  FOR UPDATE USING (
    courier_id = auth.uid()
    OR (courier_id IS NULL AND status = 'READY_FOR_PICKUP')
  )
  WITH CHECK (courier_id = auth.uid());
