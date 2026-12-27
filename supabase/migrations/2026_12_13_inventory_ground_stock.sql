-- ============================================================
-- Inventory Ground Stock — STORE ke LOCAL PostgreSQL (store_db) ke liye
-- (Supabase par chalane ki zaroorat NAHI)
-- pgAdmin → store_db → Query Tool → postgres user se chalayein.
-- Dobara chalana safe hai.
--
-- Stock Officer jab Stock Inventory mein edit kar ke "Available Stock"
-- (ground par jo physical stock hai) save karta hai to product ki row
-- yahan aati hai: system stock ke saath available (physical) stock.
-- Har product ki ek row — dobara save karne par wahi row update hoti hai.
-- ============================================================

CREATE TABLE IF NOT EXISTS public.inventory_ground_stock (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    store_id         text    NOT NULL,
    product_id       text    NOT NULL,
    product_name     text    NOT NULL,
    barcode          text,
    category_id      text,
    category_name    text,
    sale_price       numeric NOT NULL DEFAULT 0,
    purchase_price   numeric NOT NULL DEFAULT 0,
    system_stock     numeric NOT NULL DEFAULT 0,
    available_stock  numeric NOT NULL DEFAULT 0,
    user_id          text,
    user_name        text,
    created_at       timestamptz NOT NULL DEFAULT now(),
    updated_at       timestamptz NOT NULL DEFAULT now(),
    UNIQUE (store_id, product_id)
);

CREATE INDEX IF NOT EXISTS idx_inventory_ground_stock_store
    ON public.inventory_ground_stock (store_id, updated_at DESC);

-- App "storeuser" se connect hoti hai.
ALTER TABLE public.inventory_ground_stock OWNER TO storeuser;
GRANT USAGE, CREATE ON SCHEMA public TO storeuser;

-- Check: 15 columns aane chahiye
SELECT count(*) AS total_columns
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name   = 'inventory_ground_stock';
