-- Sirf tab zaroori jab 3 decimal wale pack banen (misal 125 g = 0.125 kg).
-- Abhi sale / return items ki quantity numeric(12,2) hai, is liye 0.125
-- save ho kar 0.13 ban jata hai. 500 g, 250 g, 1 KG par koi farq nahi.
-- Branch ke local store_db (pgAdmin) AUR Supabase dono par chalayen.
-- Agar koi view in columns par bana ho to Postgres error dega, kuch nahi badlega.
ALTER TABLE public.sale_invoice_items ALTER COLUMN quantity TYPE numeric(12,3);
ALTER TABLE public.sale_return_items  ALTER COLUMN quantity TYPE numeric(12,3);
