-- Allow Excel (.xlsx) and CSV timetable / roadmap uploads (QA pass 2026-12-07).
-- Spreadsheets are converted to text server-side and read by a text model; contents never execute.
alter table public.files drop constraint if exists files_mime_check;
alter table public.files add constraint files_mime_check check (
  mime in (
    'application/pdf',
    'image/png',
    'image/jpeg',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'text/csv'
  )
);
