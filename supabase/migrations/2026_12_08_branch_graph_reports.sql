-- ============================================================
-- Accountant → Branch Reports → "Graph Reports"
--
--  get_branch_report_page : ek report (p_kind) ka sirf ek page + total row
--  count + poore filtered data ke totals (cards ke liye).
--
--    p_kind: daily | hourly | top_products | low_stock | dead_stock |
--            staff | top_customers | expense | stock_return
--    p_search: naam par filter (hourly mein "9 AM" jaisa; daily mein nahi)
--    p_weekday: sirf daily — 1 = Mon … 7 = Sun
--
--  Return: { total, totals: {...}, rows: [...] }
--  Product wali reports mein digital aur Pull PMG products shamil nahi
--  (dashboard insights jaisa hi rule).
-- ⚠️ Supabase SQL editor mein run karein.
-- ============================================================

drop function if exists get_branch_report_page(text, uuid, timestamptz, timestamptz, text, int, int, text);

drop function if exists get_branch_report_page(text, uuid, timestamptz, timestamptz, text, int, int, text, int);

create or replace function get_branch_report_page(
  p_kind     text,
  p_store_id uuid,
  p_from     timestamptz,
  p_to       timestamptz,
  p_search   text default null,
  p_limit    int  default 100,
  p_offset   int  default 0,
  p_tz       text default 'Asia/Karachi',
  p_weekday  int  default null
)
returns jsonb
language sql
stable
set statement_timeout = '60s'
as $$
  with inv as (
    select s.id, s.user_id, s.customer_id, s.grand_total, s.total_discount,
           (s.invoice_date at time zone p_tz) as ts
    from sale_invoices s
    where s.store_id = p_store_id and s.status = 'completed' and s.deleted_at is null
      and s.invoice_date >= p_from and s.invoice_date <= p_to
  ),
  sold as (
    select i.product_id, max(i.product_name) as name,
           sum(i.quantity) as qty,
           sum(i.sale_price * i.quantity - coalesce(i.discount, 0)) as amount,
           sum((i.sale_price - i.purchase_price) * i.quantity
               - coalesce(i.discount, 0)) as profit
    from inv join sale_invoice_items i on i.invoice_id = inv.id
    where p_kind in ('top_products', 'low_stock', 'dead_stock')
    group by i.product_id
  ),
  stock as (
    select b.product_id, max(b.product_name) as name,
           greatest(sum(b.stock), 0) as qty,
           greatest(sum(b.stock * b.purchase_price), 0) as value
    from branch_stock_inventory b
    left join warehouse_categories c on c.id = b.category_id
    where p_kind in ('top_products', 'low_stock', 'dead_stock')
      and b.store_id = p_store_id and b.deleted_at is null
      and coalesce(b.product_type, 'physical') = 'physical'
      and lower(regexp_replace(coalesce(c.name, ''), '\s+', '', 'g')) not like '%pmg%'
    group by b.product_id
  ),
  -- ── daily ────────────────────────────────────────────────
  days as (
    select d::date as day
    from generate_series(
      greatest((p_from at time zone p_tz)::date, (p_to at time zone p_tz)::date - 365),
      (p_to at time zone p_tz)::date,
      interval '1 day') d
    where p_kind = 'daily'
      and (p_weekday is null or extract(isodow from d) = p_weekday)
  ),
  d_sale as (
    select ts::date as day, count(*) as invoices, sum(grand_total) as sale,
           sum(total_discount) as discount
    from inv where p_kind = 'daily' group by 1
  ),
  d_qty as (
    select inv.ts::date as day, sum(i.quantity) as qty
    from inv join sale_invoice_items i on i.invoice_id = inv.id
    where p_kind = 'daily' group by 1
  ),
  d_ret as (
    select (r.return_date at time zone p_tz)::date as day,
           count(*) as returns, sum(r.grand_total) as return_amount
    from sale_returns r
    where p_kind = 'daily' and r.store_id = p_store_id
      and r.status = 'completed' and r.deleted_at is null
      and r.return_date >= p_from and r.return_date <= p_to
    group by 1
  ),
  d_exp as (
    select (e.created_at at time zone p_tz)::date as day, sum(e.amount) as expense
    from branch_expense e
    where p_kind = 'daily' and e.store_id = p_store_id and e.deleted_at is null
      and e.created_at >= p_from and e.created_at <= p_to
    group by 1
  ),
  -- ── har kind ki rows: (ord1, ord2) se sorting, data = row ─
  chosen as (
    select to_char(d.day, 'YYYY-MM-DD') as label,
           (d.day - date '2000-01-01')::numeric as ord,
           jsonb_build_object(
             'name', to_char(d.day, 'YYYY-MM-DD'),
             'invoices', coalesce(s.invoices, 0),
             'quantity', coalesce(q.qty, 0),
             'discount', coalesce(s.discount, 0),
             'amount', coalesce(s.sale, 0),
             'returns', coalesce(r.returns, 0),
             'return_amount', coalesce(r.return_amount, 0),
             'net_sale', coalesce(s.sale, 0) - coalesce(r.return_amount, 0),
             'expense', coalesce(e.expense, 0)) as data
    from days d
    left join d_sale s on s.day = d.day
    left join d_qty  q on q.day = d.day
    left join d_ret  r on r.day = d.day
    left join d_exp  e on e.day = d.day

    union all
    -- hourly: din ke waqt ke hisaab se (12 AM pehle)
    select to_char(make_time(h, 0, 0), 'FMHH12 AM'), -h::numeric,
           jsonb_build_object('name', h::text, 'invoices', count(*),
                              'amount', sum(grand_total))
    from (select extract(hour from ts)::int as h, grand_total
          from inv where p_kind = 'hourly') x
    group by h

    union all
    select s.name, s.qty,
           jsonb_build_object('name', s.name, 'quantity', s.qty, 'amount', s.amount,
                              'profit', s.profit, 'stock', k.qty)
    from sold s join stock k on k.product_id = s.product_id
    where p_kind = 'top_products'

    union all
    select s.name, s.qty,
           jsonb_build_object('name', s.name, 'quantity', s.qty, 'amount', s.amount,
                              'stock', k.qty)
    from sold s join stock k on k.product_id = s.product_id
    where p_kind = 'low_stock' and s.qty > 0 and k.qty <= s.qty

    union all
    select k.name, k.value,
           jsonb_build_object('name', k.name, 'stock', k.qty, 'value', k.value)
    from stock k
    where p_kind = 'dead_stock' and k.qty > 0
      and not exists (select 1 from sold s where s.product_id = k.product_id)

    union all
    select coalesce(u.full_name, 'Unknown'), sum(inv.grand_total),
           jsonb_build_object('name', coalesce(u.full_name, 'Unknown'),
                              'invoices', count(*), 'amount', sum(inv.grand_total),
                              'discount', sum(inv.total_discount))
    from inv left join branch_users u on u.id = inv.user_id
    where p_kind = 'staff'
    group by u.id, u.full_name

    union all
    select c.name, sum(inv.grand_total),
           jsonb_build_object('name', c.name, 'invoices', count(*),
                              'amount', sum(inv.grand_total), 'balance', c.balance)
    from inv join customer c on c.id = inv.customer_id
    where p_kind = 'top_customers'
    group by c.id, c.name, c.balance

    union all
    select e.expense_head, extract(epoch from e.created_at)::numeric,
           jsonb_build_object('name', e.expense_head,
                              'date', to_char(e.created_at at time zone p_tz, 'YYYY-MM-DD'),
                              'note', e.description, 'amount', e.amount)
    from branch_expense e
    where p_kind = 'expense' and e.store_id = p_store_id and e.deleted_at is null
      and e.created_at >= p_from and e.created_at <= p_to

    union all
    select r.return_number::text, extract(epoch from r.returned_at)::numeric,
           jsonb_build_object('name', r.return_number, 'id', r.id,
                              'date', to_char(r.returned_at at time zone p_tz, 'YYYY-MM-DD'),
                              'status', initcap(r.status), 'quantity', r.total_items,
                              'cost', r.total_cost, 'amount', r.total_sale_price)
    from stock_returns r
    where p_kind = 'stock_return' and r.from_store_id = p_store_id and r.deleted_at is null
      and r.returned_at >= p_from and r.returned_at <= p_to
  ),
  filtered as (
    select * from chosen
    where p_kind = 'daily'
       or coalesce(p_search, '') = ''
       or label ilike '%' || p_search || '%'
  ),
  totals as (
    select jsonb_object_agg(key, total) as data
    from (
      select e.key, sum((e.value #>> '{}')::numeric) as total
      from filtered f, jsonb_each(f.data) e
      where e.key <> 'name' and jsonb_typeof(e.value) = 'number'
      group by e.key
    ) x
  ),
  page as (
    select * from filtered
    order by ord desc, label
    limit  least(greatest(coalesce(p_limit, 100), 1), 1000)
    offset greatest(coalesce(p_offset, 0), 0)
  )
  select jsonb_build_object(
    'total',  (select count(*) from filtered),
    'totals', coalesce((select data from totals), '{}'::jsonb),
    'rows',   coalesce((select jsonb_agg(data order by ord desc, label) from page), '[]'::jsonb)
  );
$$;

notify pgrst, 'reload schema';
