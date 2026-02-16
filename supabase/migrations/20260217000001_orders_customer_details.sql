-- Add customer_name to orders for display in partner/courier/admin screens.
-- Denormalized from profiles at order creation; backfilled for existing orders.

ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS customer_name TEXT;

-- Backfill existing orders from profiles
UPDATE public.orders
SET customer_name = (SELECT full_name FROM public.profiles WHERE id = customer_id)
WHERE customer_name IS NULL;
