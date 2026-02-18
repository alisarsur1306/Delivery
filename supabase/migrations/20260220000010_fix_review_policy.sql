-- Security fix: order_reviews INSERT policy must verify order ownership, DELIVERED status,
-- and restaurant match — not just auth.uid() = customer_id.

DROP POLICY IF EXISTS "customer_insert_own_review" ON order_reviews;

CREATE POLICY "customer_insert_own_review" ON order_reviews
  FOR INSERT WITH CHECK (
    auth.uid() = customer_id
    AND EXISTS (
      SELECT 1 FROM orders o
      WHERE o.id = order_id
        AND o.customer_id = auth.uid()
        AND o.status = 'DELIVERED'
        AND o.restaurant_id = order_reviews.restaurant_id
    )
  );
