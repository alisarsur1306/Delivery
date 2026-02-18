-- Add CANCELLED to order_status enum
ALTER TYPE order_status ADD VALUE IF NOT EXISTS 'CANCELLED';

-- Image URL for restaurant thumbnails (used in order history, cards)
ALTER TABLE restaurants ADD COLUMN IF NOT EXISTS image_url TEXT;

-- Rating columns on restaurants
ALTER TABLE restaurants ADD COLUMN IF NOT EXISTS rating NUMERIC(2,1) DEFAULT 0;
ALTER TABLE restaurants ADD COLUMN IF NOT EXISTS review_count INT DEFAULT 0;

-- Order reviews table
CREATE TABLE IF NOT EXISTS order_reviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID REFERENCES orders(id) NOT NULL UNIQUE,
  customer_id UUID REFERENCES auth.users(id) NOT NULL,
  restaurant_id UUID REFERENCES restaurants(id) NOT NULL,
  rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE order_reviews ENABLE ROW LEVEL SECURITY;

-- Customer can insert their own review
CREATE POLICY "customer_insert_own_review" ON order_reviews
  FOR INSERT WITH CHECK (auth.uid() = customer_id);

-- Anyone can read reviews (for restaurant ratings)
CREATE POLICY "anyone_read_reviews" ON order_reviews
  FOR SELECT USING (true);

-- Trigger: update restaurant average rating on review insert/update/delete
CREATE OR REPLACE FUNCTION update_restaurant_rating()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE restaurants SET
    rating = COALESCE((
      SELECT ROUND(AVG(rating)::numeric, 1)
      FROM order_reviews
      WHERE restaurant_id = COALESCE(NEW.restaurant_id, OLD.restaurant_id)
    ), 0),
    review_count = (
      SELECT COUNT(*)
      FROM order_reviews
      WHERE restaurant_id = COALESCE(NEW.restaurant_id, OLD.restaurant_id)
    )
  WHERE id = COALESCE(NEW.restaurant_id, OLD.restaurant_id);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_update_restaurant_rating ON order_reviews;
CREATE TRIGGER trg_update_restaurant_rating
  AFTER INSERT OR UPDATE OR DELETE ON order_reviews
  FOR EACH ROW EXECUTE FUNCTION update_restaurant_rating();

-- Saved addresses table
CREATE TABLE IF NOT EXISTS saved_addresses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID REFERENCES auth.users(id) NOT NULL,
  label TEXT NOT NULL,
  address TEXT NOT NULL,
  lat DOUBLE PRECISION,
  lng DOUBLE PRECISION,
  created_at TIMESTAMPTZ DEFAULT now()
);

ALTER TABLE saved_addresses ENABLE ROW LEVEL SECURITY;

-- Customer can manage their own addresses
CREATE POLICY "customer_manage_own_addresses" ON saved_addresses
  FOR ALL USING (auth.uid() = customer_id)
  WITH CHECK (auth.uid() = customer_id);
