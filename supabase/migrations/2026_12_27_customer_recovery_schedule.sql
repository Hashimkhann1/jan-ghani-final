-- Customer Recovery Schedule — sirf Supabase mein (local DB mein nahi).
-- Branch manager credit customers ke liye wasooli ki last date + note set
-- karta hai; Accountant isay report mein dekhta hai.
CREATE TABLE IF NOT EXISTS public.customer_recovery_schedule (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    store_id            uuid NOT NULL,
    customer_id         uuid NOT NULL,
    customer_name       text NOT NULL,
    phone               text,
    balance_at_schedule numeric NOT NULL DEFAULT 0,
    scheduled_date      date NOT NULL,
    note                text,
    status              text NOT NULL DEFAULT 'pending'
                        CHECK (status IN ('pending','done','cancelled')),
    user_id             uuid,
    created_at          timestamptz NOT NULL DEFAULT now(),
    updated_at          timestamptz NOT NULL DEFAULT now(),
    deleted_at          timestamptz
);

CREATE INDEX IF NOT EXISTS idx_crs_store_date
    ON public.customer_recovery_schedule (store_id, scheduled_date);
CREATE INDEX IF NOT EXISTS idx_crs_customer
    ON public.customer_recovery_schedule (customer_id);

-- RLS: customer / customer_ledger / sale_invoices ki tarah band (project ka
-- existing pattern), is liye yahan bhi enable nahi kiya.

-- Customers + last payment + last sale + next schedule, ek call mein.
CREATE OR REPLACE FUNCTION public.get_recovery_customers(
    p_store_id uuid, p_min numeric, p_max numeric
) RETURNS TABLE (
    id uuid, name text, phone text, address text, balance numeric,
    last_pay_amount numeric, last_pay_date timestamptz,
    last_sale_amount numeric, last_sale_date timestamptz,
    next_date date
)
LANGUAGE sql STABLE SECURITY INVOKER AS $$
    SELECT c.id, c.name::text, c.phone::text, c.address::text, c.balance,
           lp.pay_amount, lp.created_at,
           ls.grand_total, ls.invoice_date,
           ns.next_date
    FROM public.customer c
    LEFT JOIN LATERAL (
        SELECT cl.pay_amount, cl.created_at FROM public.customer_ledger cl
        WHERE cl.customer_id = c.id AND cl.deleted_at IS NULL AND cl.pay_amount > 0
        ORDER BY cl.created_at DESC LIMIT 1) lp ON true
    LEFT JOIN LATERAL (
        SELECT si.grand_total, si.invoice_date FROM public.sale_invoices si
        WHERE si.customer_id = c.id
        ORDER BY si.invoice_date DESC LIMIT 1) ls ON true
    LEFT JOIN LATERAL (
        SELECT MIN(s.scheduled_date) AS next_date
        FROM public.customer_recovery_schedule s
        WHERE s.customer_id = c.id AND s.deleted_at IS NULL
          AND s.status = 'pending') ns ON true
    WHERE c.store_id = p_store_id AND c.deleted_at IS NULL
      AND c.balance > 0 AND c.balance >= p_min AND c.balance <= p_max
    ORDER BY c.balance DESC;
$$;
GRANT EXECUTE ON FUNCTION public.get_recovery_customers(uuid, numeric, numeric)
    TO authenticated;
