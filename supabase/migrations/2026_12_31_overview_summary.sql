-- ============================================================
-- Accountant Overview: ek hi RPC mein sab kuch (sirf ek branch).
--
-- Pehle app client par page-by-page rows kheench kar jama karti thi (slow).
-- Ab sab server par, maujooda indexes se:
--   sale_invoices   → idx_sale_invoices_store_status_date
--   sale_returns    → idx_sale_returns_store_status_date
--   sale_*_items    → idx_sale_invoice_items_invoice / idx_return_items_return
--   customer        → idx_customer_store_balance
--   branch_stock_inventory → idx_branch_stock_inventory_store
-- Sale / returns / profit sirf PHYSICAL products ka (Digital + Pull PMG bahar).
-- ============================================================

-- Covering indexes: items table ka seq scan khatam (9s → 0.3s).
create index if not exists idx_sale_invoice_items_invoice_cover
  on sale_invoice_items (invoice_id)
  include (product_id, sale_price, purchase_price, quantity, discount);
create index if not exists idx_sale_return_items_return_cover
  on sale_return_items (return_id)
  include (product_id, sale_price, purchase_price, quantity, discount);
analyze sale_invoice_items;
analyze sale_return_items;

create or replace function overview_period(
  p_store uuid, p_from timestamptz, p_to timestamptz)
returns table (sale numeric, returns numeric, profit numeric)
language sql stable
set statement_timeout = '60s'
as $$
  with sp as materialized (
    select distinct b.product_id::text as pid
    from branch_stock_inventory b
    left join warehouse_categories c on c.id::text = b.category_id::text
    where b.store_id = p_store
      and (coalesce(b.product_type, 'physical') <> 'physical'
           or regexp_replace(lower(coalesce(c.name, '')), '\s+', '', 'g') like '%pmg%')
  ),
  inv as materialized (
    select id, grand_total from sale_invoices
    where store_id = p_store and status = 'completed' and deleted_at is null
      and invoice_date >= p_from and invoice_date <= p_to
  ),
  items as materialized (
    select i.invoice_id, (sp.pid is not null) as is_special,
           (i.sale_price - i.purchase_price) * i.quantity - coalesce(i.discount, 0) as pr
    from sale_invoice_items i
    join inv on inv.id = i.invoice_id
    left join sp on sp.pid = i.product_id::text
  ),
  inv_flag as (
    select invoice_id, bool_or(is_special) as has_special,
           sum(pr) filter (where not is_special) as phys_profit
    from items group by invoice_id
  ),
  ret as materialized (
    select id, grand_total from sale_returns
    where store_id = p_store and status = 'completed' and deleted_at is null
      and return_date >= p_from and return_date <= p_to
  ),
  ritems as (
    select (sp.pid is not null) as is_special,
           ri.sale_price * ri.quantity - coalesce(ri.discount, 0) as amt,
           (ri.sale_price - ri.purchase_price) * ri.quantity - coalesce(ri.discount, 0) as pr
    from sale_return_items ri
    join ret on ret.id = ri.return_id
    left join sp on sp.pid = ri.product_id::text
  )
  select
    (select coalesce(sum(inv.grand_total), 0)
       from inv left join inv_flag f on f.invoice_id = inv.id
      where not coalesce(f.has_special, false)),
    (select coalesce(sum(grand_total), 0) from ret)
      - (select coalesce(sum(amt) filter (where is_special), 0) from ritems),
    (select coalesce(sum(phys_profit), 0) from inv_flag)
      - (select coalesce(sum(pr) filter (where not is_special), 0) from ritems);
$$;

create or replace function get_overview_summary(
  p_store      uuid,
  p_last_from  timestamptz,
  p_last_to    timestamptz,
  p_cur_from   timestamptz,
  p_cur_to     timestamptz
)
returns table (
  inventory_value numeric,
  customer_value  numeric,
  last_sale numeric, last_returns numeric, last_profit numeric,
  cur_sale  numeric, cur_returns  numeric, cur_profit  numeric
)
language sql stable
set statement_timeout = '60s'
as $$
  select
    (select coalesce(sum(b.stock * b.purchase_price), 0)
       from branch_stock_inventory b
      where b.store_id = p_store and b.deleted_at is null
        and not exists (select 1 from warehouse_products w
                         where w.id::text = b.product_id::text
                           and w.deleted_at is not null)),
    (select coalesce(sum(balance), 0) from customer
      where store_id = p_store and deleted_at is null and balance > 0),
    l.sale, l.returns, l.profit,
    c.sale, c.returns, c.profit
  from overview_period(p_store, p_last_from, p_last_to) l,
       overview_period(p_store, p_cur_from,  p_cur_to)  c;
$$;

notify pgrst, 'reload schema';
