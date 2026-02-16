-- Stage 6: Disputes table (admin only). RLS: only profiles.role = 'admin' can select/update.

CREATE TABLE IF NOT EXISTS public.disputes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  raised_by TEXT NOT NULL CHECK (raised_by IN ('customer', 'partner', 'courier')),
  type TEXT,
  description TEXT,
  attachments_urls JSONB DEFAULT '[]',
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved')),
  created_at TIMESTAMPTZ DEFAULT now(),
  resolved_at TIMESTAMPTZ,
  resolved_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_disputes_order ON public.disputes(order_id);
CREATE INDEX IF NOT EXISTS idx_disputes_status ON public.disputes(status);

ALTER TABLE public.disputes ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Admin can manage disputes" ON public.disputes
  FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'admin')
  );

-- Customer/partner/courier can insert a dispute for their own order (raised_by must match role)
CREATE POLICY "User can insert dispute for own order" ON public.disputes
  FOR INSERT WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.orders o
      LEFT JOIN public.restaurants r ON r.id = o.restaurant_id
      WHERE o.id = order_id
        AND (
          (o.customer_id = auth.uid() AND raised_by = 'customer')
          OR (o.courier_id = auth.uid() AND raised_by = 'courier')
          OR (r.partner_id = auth.uid() AND raised_by = 'partner')
        )
    )
  );
