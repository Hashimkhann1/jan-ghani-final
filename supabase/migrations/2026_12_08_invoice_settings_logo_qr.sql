-- Printer Settings: logo, QR code, cashier line aur "Software by" edit karne ke liye.
-- Pehle 2026_12_05_branch_invoice_settings.sql chali honi chahiye.
-- Local PostgreSQL (store_db) par run karein:
--   psql -h 127.0.0.1 -U storeuser -d store_db -f supabase/migrations/2026_12_08_invoice_settings_logo_qr.sql

ALTER TABLE public.branch_invoice_settings
  ADD COLUMN IF NOT EXISTS cashier_label     text    NOT NULL DEFAULT 'CASHIER:',
  ADD COLUMN IF NOT EXISTS cashier_name      text    NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS cashier_at_bottom boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS credit_title      text    NOT NULL DEFAULT 'SOFTWARE BY',
  ADD COLUMN IF NOT EXISTS credit_text       text    NOT NULL DEFAULT 'www.janghani.com',
  ADD COLUMN IF NOT EXISTS logo              text    NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS logo_size         integer NOT NULL DEFAULT 50,
  ADD COLUMN IF NOT EXISTS qr_data           text    NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS qr_caption        text    NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS qr_size           integer NOT NULL DEFAULT 70;
