-- Performance indexes for common query patterns

-- Orders: customer order history (most recent first)
CREATE INDEX IF NOT EXISTS idx_orders_customer_created
  ON orders (customer_id, created_at DESC);

-- Orders: partner KDS (restaurant + status filter)
CREATE INDEX IF NOT EXISTS idx_orders_restaurant_status
  ON orders (restaurant_id, status);

-- Order reviews: restaurant rating aggregation
CREATE INDEX IF NOT EXISTS idx_order_reviews_restaurant
  ON order_reviews (restaurant_id);

-- Promo codes: expiration filtering
CREATE INDEX IF NOT EXISTS idx_promo_codes_valid_until
  ON promo_codes (valid_until);

-- Promo redemptions: per-user tracking
CREATE INDEX IF NOT EXISTS idx_promo_redemptions_user
  ON promo_redemptions (user_id);

-- Courier locations: courier tracking lookup
CREATE INDEX IF NOT EXISTS idx_courier_locations_courier
  ON courier_locations (courier_id);

-- Saved addresses: customer lookup
CREATE INDEX IF NOT EXISTS idx_saved_addresses_customer
  ON saved_addresses (customer_id);
