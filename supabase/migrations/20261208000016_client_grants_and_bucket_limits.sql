-- Defense in depth on top of RLS (docs/SUPABASE_CONFIGURATION.md findings S3, S4).
--
-- Signed-out clients (anon) never need table access: the app reads data through the Kairon API (role postgres),
-- and only signed-in users read public.notifications through Realtime (role authenticated, RLS "owner read").
-- authenticated keeps its privileges because RLS policies are its barrier (and the integration suites assert that),
-- but loses TRUNCATE, which RLS does not filter and no client needs.

revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
revoke truncate on all tables in schema public from authenticated;

-- Tables and sequences created by later migrations (run as postgres) inherit the same rules.
alter default privileges for role postgres in schema public revoke all on tables from anon;
alter default privileges for role postgres in schema public revoke all on sequences from anon;
alter default privileges for role postgres in schema public revoke truncate on tables from authenticated;

-- Private upload bucket: enforce the API's own limits at the storage layer too
-- (Settings.upload_max_bytes = 10 MB; MIME list = public.files files_mime_check).
update storage.buckets
set file_size_limit = 10485760,
    allowed_mime_types = array[
      'application/pdf',
      'image/png',
      'image/jpeg',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'text/csv'
    ]
where id = 'user-uploads';
