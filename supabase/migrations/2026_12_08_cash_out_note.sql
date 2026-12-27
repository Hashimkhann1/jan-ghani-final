-- Branch Transactions → Cash Out ka note.
-- Yeh query DONO jagah chalani hai, is tarteeb se:
--   1) Supabase SQL editor
--   2) har branch PC ke local PostgreSQL (store_db) par, postgres user se:
--      psql -h 127.0.0.1 -U postgres -d store_db -f supabase/migrations/2026_12_08_cash_out_note.sql
-- Supabase pehle zaroori hai: warna note wali local rows sync nahi hongi.

ALTER TABLE public.branch_transaction_to_janghani
  ADD COLUMN IF NOT EXISTS note text;
