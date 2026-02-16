-- Add order_number for human-readable display (numeric instead of hex UUID prefix)
-- Used in all apps: admin, partner, customer, courier, thermal receipts

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS order_number INTEGER;

CREATE SEQUENCE IF NOT EXISTS public.order_number_seq START 1;

-- Backfill existing orders (assign numbers by created_at)
UPDATE public.orders o
SET order_number = sub.rn
FROM (
  SELECT id, ROW_NUMBER() OVER (ORDER BY created_at) AS rn
  FROM public.orders
  WHERE order_number IS NULL
) sub
WHERE o.id = sub.id AND o.order_number IS NULL;

-- Set sequence for future inserts
SELECT setval(
  'public.order_number_seq',
  GREATEST(1, COALESCE((SELECT MAX(order_number) FROM public.orders), 0) + 1)
);

ALTER TABLE public.orders
  ALTER COLUMN order_number SET DEFAULT nextval('public.order_number_seq');

CREATE UNIQUE INDEX IF NOT EXISTS orders_order_number_key
  ON public.orders (order_number)
  WHERE order_number IS NOT NULL;
