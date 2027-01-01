-- ============================================================
-- Reading Report (petrol reading): user ka reading + cash sale.
-- Users (dropdown): Khadim, Ukasha — app mein fixed list.
-- ⚠️ Supabase SQL editor mein run karein.
-- ============================================================

create table if not exists reading_report (
  id          uuid primary key default gen_random_uuid(),
  user_name   text        not null,
  reading     numeric(14,2) not null,
  cash_sale   numeric(14,2) not null default 0,
  created_at  timestamptz not null default now()
);

create index if not exists idx_reading_report_user_date
  on reading_report (user_name, created_at desc);

notify pgrst, 'reload schema';

-- Sale column (baad mein add hua)
alter table reading_report
  add column if not exists sale numeric(14,2) not null default 0;

notify pgrst, 'reload schema';

-- Opening / Closing (reading kis type ki hai)
alter table reading_report
  add column if not exists reading_type text not null default 'Closing';

notify pgrst, 'reload schema';
