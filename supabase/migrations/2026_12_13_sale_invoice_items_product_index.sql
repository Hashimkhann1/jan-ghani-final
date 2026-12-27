-- ============================================================
-- Reports "statement timeout (57014)" fix
--
-- sale_invoice_items par product_id ka koi index nahi tha. Sale Summary /
-- Digital / PMG reports aur dashboard `product_id = ANY(<digital/pmg ids>)`
-- se items dhoondte hain → poori sale_invoice_items table (2 lakh+ rows)
-- ka Parallel Seq Scan, phir har row par sale_invoices lookup. 3 mahine ke
-- range par ~4.4 sec (EXPLAIN ANALYZE), load ya bade range par 8 sec ki
-- authenticated statement_timeout se upar → "canceling statement due to
-- statement timeout".
--
-- Supabase SQL Editor mein chalayein. Dobara chalana safe hai.
-- (Table chhoti hai, index banne mein 1-2 sec; us dauran sale insert
-- bas thori der ruk sakti hai.)
-- ============================================================

create index if not exists idx_sale_invoice_items_product
  on public.sale_invoice_items (product_id, invoice_id);

analyze public.sale_invoice_items;

-- Check:
-- select indexname from pg_indexes where tablename = 'sale_invoice_items';
