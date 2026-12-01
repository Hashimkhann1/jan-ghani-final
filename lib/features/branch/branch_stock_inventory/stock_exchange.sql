-- ============================================================
-- Stock Exchange — STORE ke LOCAL PostgreSQL (store_db) ke liye
-- (Supabase par chalane ki zaroorat NAHI)
-- pgAdmin → store_db → Query Tool → postgres user se chalayein.
-- Dobara chalana safe hai.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.branch_stock_exchanges (
    id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    store_id              text    NOT NULL,
    from_product_id       text    NOT NULL,
    from_product_name     text    NOT NULL,
    from_unit             text    NOT NULL,
    from_quantity         numeric NOT NULL,
    to_product_id         text    NOT NULL,
    to_product_name       text    NOT NULL,
    to_unit               text    NOT NULL,
    to_quantity           numeric NOT NULL,
    moved_cost            numeric NOT NULL,
    to_old_purchase_price numeric NOT NULL,
    to_new_purchase_price numeric NOT NULL,
    to_old_sale_price     numeric NOT NULL,
    to_new_sale_price     numeric NOT NULL,
    user_id               text,
    user_name             text,
    created_at            timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_branch_stock_exchanges_store_date
    ON public.branch_stock_exchanges (store_id, created_at DESC);

-- App "storeuser" se connect hoti hai. App table check karte waqt
-- CREATE TABLE IF NOT EXISTS chalati hai, is liye schema par CREATE bhi.
ALTER TABLE public.branch_stock_exchanges OWNER TO storeuser;
GRANT USAGE, CREATE ON SCHEMA public TO storeuser;

-- Check: 18 columns aane chahiye
SELECT count(*) AS total_columns
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name   = 'branch_stock_exchanges';
