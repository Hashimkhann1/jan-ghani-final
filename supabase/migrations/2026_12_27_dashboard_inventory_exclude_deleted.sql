-- ============================================================
-- Accountant Dashboard → Inventory Value: delete products na ginein
--
-- Pehle sirf branch_stock_inventory.deleted_at dekha jata tha. Warehouse mein
-- delete (soft-delete) hua product agar branch row par deleted_at sync na hua
-- ho to value mein ginta tha. Ab warehouse_products.deleted_at wale bhi bahar.
-- Negative stock pehle ki tarah net mein ginta rehta hai.
--
-- Sirf `inv` subquery badli hai; baqi function 2026_09_25 jaisa hi hai.
-- ⚠️ Supabase SQL editor mein run karein.
-- ============================================================

create or replace function get_branch_dashboard_summary(
  p_store_id uuid,
  p_from     timestamptz,
  p_to       timestamptz
)
returns table (
  total_sale        numeric,
  total_return      numeric,
  cash_sale         numeric,
  card_sale         numeric,
  credit_sale       numeric,
  installment       numeric,
  gross_profit      numeric,
  cash_in           numeric,
  cash_out          numeric,
  damage            numeric,
  stock_purchase    numeric,
  stock_sale        numeric,
  outstanding       numeric
)
language sql
stable
set statement_timeout = '60s'
as $$
  select
    (select coalesce(sum(grand_total), 0) from sale_invoices
      where store_id = p_store_id and status = 'completed' and deleted_at is null
        and invoice_date >= p_from and invoice_date <= p_to),

    (select coalesce(sum(grand_total), 0) from sale_returns
      where store_id = p_store_id and status = 'completed' and deleted_at is null
        and return_date >= p_from and return_date <= p_to),

    coalesce(pay.cash, 0), coalesce(pay.card, 0), coalesce(pay.credit, 0),

    (select coalesce(sum(pay_amount), 0) from customer_ledger
      where store_id = p_store_id and deleted_at is null
        and created_at >= p_from and created_at <= p_to),

    (select coalesce(sum((i.sale_price - i.purchase_price) * i.quantity - coalesce(i.discount, 0)), 0)
       from sale_invoice_items i join sale_invoices s on s.id = i.invoice_id
      where s.store_id = p_store_id and s.status = 'completed' and s.deleted_at is null
        and s.invoice_date >= p_from and s.invoice_date <= p_to)
    -
    (select coalesce(sum((i.sale_price - i.purchase_price) * i.quantity - coalesce(i.discount, 0)), 0)
       from sale_return_items i join sale_returns r on r.id = i.return_id
      where r.store_id = p_store_id and r.status = 'completed' and r.deleted_at is null
        and r.return_date >= p_from and r.return_date <= p_to),

    coalesce(tx.cash_in, 0), coalesce(tx.cash_out, 0),

    (select coalesce(sum(stock_damage * purchase_price), 0) from branch_stock_damage
      where store_id = p_store_id and created_at >= p_from and created_at <= p_to),

    coalesce(inv.purchase, 0), coalesce(inv.sale, 0),

    (select coalesce(sum(balance), 0) from customer
      where store_id = p_store_id and deleted_at is null and balance > 0)
  from
    (select
       sum(p.amount) filter (where p.payment_method = 'cash')   as cash,
       sum(p.amount) filter (where p.payment_method = 'card')   as card,
       sum(p.amount) filter (where p.payment_method = 'credit') as credit
     from sale_invoice_payments p join sale_invoices s on s.id = p.invoice_id
     where s.store_id = p_store_id and s.status = 'completed' and s.deleted_at is null
       and s.invoice_date >= p_from and s.invoice_date <= p_to) pay,
    (select
       sum(cash_out_amount) filter (where transaction_type = 'cash_in')  as cash_in,
       sum(cash_out_amount) filter (where transaction_type is distinct from 'cash_in') as cash_out
     from branch_cash_transaction
     where store_id = p_store_id and deleted_at is null
       and created_at >= p_from and created_at <= p_to) tx,
    (select sum(b.stock * b.purchase_price) as purchase, sum(b.stock * b.sale_price) as sale
     from branch_stock_inventory b
     where b.store_id = p_store_id and b.deleted_at is null
       and not exists (select 1 from warehouse_products w
                       where w.id::text = b.product_id::text
                         and w.deleted_at is not null)) inv;
$$;

notify pgrst, 'reload schema';
