-- Printer Settings screen: har branch ki receipt (Sale Invoice / Sale Return)
-- ka custom header, footer aur options. Ek store = ek row.
-- Local PostgreSQL (store_db) par run karein:
--   psql -h 127.0.0.1 -U storeuser -d store_db -f supabase/migrations/2026_12_05_branch_invoice_settings.sql
-- Yeh table Supabase sync mein nahi hai.

CREATE TABLE IF NOT EXISTS public.branch_invoice_settings (
  store_id             uuid        PRIMARY KEY,
  -- Khaali '' = branch info wala naam / address / phone chhape ga.
  store_name           text        NOT NULL DEFAULT '',
  header_note          text        NOT NULL DEFAULT '',
  address              text        NOT NULL DEFAULT '',
  phone                text        NOT NULL DEFAULT '',
  footer_note          text        NOT NULL DEFAULT E'1) NO WARRANTY WITHOUT ORIGINAL INVOICE.\n2) DAMAGED OR BURNT ITEMS HAVE NO WARRANTY.',
  thank_you            text        NOT NULL DEFAULT '',
  show_cashier         boolean     NOT NULL DEFAULT true,
  show_customer        boolean     NOT NULL DEFAULT true,
  show_discount        boolean     NOT NULL DEFAULT true,
  show_balance         boolean     NOT NULL DEFAULT true,
  show_software_credit boolean     NOT NULL DEFAULT true,
  updated_at           timestamptz NOT NULL DEFAULT NOW()
);
