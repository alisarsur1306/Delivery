-- Add is_default column to saved_addresses
ALTER TABLE saved_addresses
  ADD COLUMN IF NOT EXISTS is_default BOOLEAN DEFAULT false;

-- Ensure at most one default address per customer
CREATE OR REPLACE FUNCTION clear_other_default_addresses()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.is_default = true THEN
    UPDATE saved_addresses
      SET is_default = false
      WHERE customer_id = NEW.customer_id
        AND id != NEW.id
        AND is_default = true;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_clear_other_default_addresses ON saved_addresses;
CREATE TRIGGER trg_clear_other_default_addresses
  AFTER INSERT OR UPDATE OF is_default ON saved_addresses
  FOR EACH ROW
  WHEN (NEW.is_default = true)
  EXECUTE FUNCTION clear_other_default_addresses();
