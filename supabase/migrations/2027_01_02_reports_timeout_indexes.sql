-- ============================================================
-- Branch reports "statement timeout (57014)" — dashboard, Physical/Digital/
-- PMG Sale Report sab timeout de rahe the.
--
-- Reports ki queries hamesha  store_id + status='completed' + deleted_at IS NULL
-- + date range  par filter karti hain. In columns par composite index na ho to
-- har query bari table ko scan karti hai aur 8 sec ki timeout cross kar deti hai.
--
-- Supabase SQL Editor (PRODUCTION project) mein chalayein. Dobara chalana safe
-- hai (IF NOT EXISTS). Sirf index banate hain, koi data change nahi hota.
-- ============================================================

-- 1) Sale invoices: store + date range (partial = sirf live/completed rows)
create index if not exists idx_sale_invoices_store_date
  on public.sale_invoices (store_id, invoice_date desc)
  where deleted_at is null and status = 'completed';

create index if not exists idx_sale_invoices_store_customer_date
  on public.sale_invoices (store_id, customer_id, invoice_date desc)
  where deleted_at is null and status = 'completed';

-- 2) Invoice ke child rows (report select mein embed hote hain)
create index if not exists idx_sale_invoice_items_invoice
  on public.sale_invoice_items (invoice_id);

create index if not exists idx_sale_invoice_payments_invoice
  on public.sale_invoice_payments (invoice_id);

-- 3) Product-wise (digital / PMG) lookup — 13 Dec wala index, agar lagna reh gaya ho
create index if not exists idx_sale_invoice_items_product
  on public.sale_invoice_items (product_id, invoice_id);

-- 4) Sale returns
create index if not exists idx_sale_returns_store_date
  on public.sale_returns (store_id, return_date desc)
  where deleted_at is null and status = 'completed';

create index if not exists idx_sale_return_items_return
  on public.sale_return_items (return_id);

create index if not exists idx_sale_return_items_product
  on public.sale_return_items (product_id, return_id);

-- 5) Customer ledger (Total Collected)
create index if not exists idx_customer_ledger_store_created
  on public.customer_ledger (store_id, created_at desc)
  where deleted_at is null;

analyze public.sale_invoices;
analyze public.sale_invoice_items;
analyze public.sale_invoice_payments;
analyze public.sale_returns;
analyze public.sale_return_items;
analyze public.customer_ledger;

-- ------------------------------------------------------------
-- DIAGNOSIS (pehle / baad mein chala kar dekhein)
-- ------------------------------------------------------------
-- a) Kya koi purani query atki hui DB ko slow kar rahi hai?
--    select pid, now() - query_start as running, state, left(query, 120)
--    from pg_stat_activity
--    where state <> 'idle' and query_start < now() - interval '10 seconds'
--    order by running desc;
--
-- b) Kaun se indexes maujood hain?
--    select tablename, indexname from pg_indexes
--    where tablename in ('sale_invoices','sale_invoice_items','sale_returns',
--                        'sale_return_items','customer_ledger')
--    order by 1, 2;
--
-- c) Table sizes:
--    select relname, n_live_tup from pg_stat_user_tables
--    where relname like 'sale_%' or relname = 'customer_ledger' order by 2 desc;
