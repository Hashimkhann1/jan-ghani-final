-- Branch database backups ka PRIVATE, "sirf upload" bucket.
-- Poori file Supabase SQL editor mein run karein. Dobara chalana safe hai.
-- Koi user / email banane ki zaroorat nahi.
--
-- App ki (anon) key se sirf nayi file upload ho sakti hai. Padhna, download,
-- badalna aur mitana band hai. Files Dashboard → Storage → db-backups mein
-- dikhti hain; purani files wahin se mitayen.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('db-backups', 'db-backups', false, 52428800, array['application/gzip'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists db_backups_select on storage.objects;
drop policy if exists db_backups_update on storage.objects;
drop policy if exists db_backups_insert on storage.objects;

create policy db_backups_insert on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'db-backups' and name like '%.sql.gz');

-- Check: db-backups ke liye sirf db_backups_insert honi chahiye. Agar koi aur
-- SELECT policy sab buckets ko khula rakhti hai (bucket_id ki shart ke baghair)
-- to backup download ho sakta hai — woh policy band karein.
select policyname, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'storage' and tablename = 'objects';
