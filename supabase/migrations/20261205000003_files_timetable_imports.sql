-- Phase 13: private file references and timetable imports (planning.md §28, database_schema.md §70-71).

create table if not exists public.files (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles(id) on delete cascade,
  storage_path text not null check (char_length(storage_path) between 1 and 500),
  mime         text not null check (mime in ('application/pdf', 'image/png', 'image/jpeg')),
  size         integer not null check (size > 0 and size <= 10485760),
  sha256       text not null check (char_length(sha256) = 64),
  status       text not null default 'pending_upload' check (
    status in ('pending_upload', 'uploaded', 'processed', 'failed', 'deleted')
  ),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create index if not exists files_user_sha256_idx
  on public.files (user_id, sha256);

create trigger files_set_updated_at before update on public.files
  for each row execute function public.set_updated_at();

alter table public.files enable row level security;

create policy files_owner_all on public.files
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create table if not exists public.timetable_imports (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  file_id    uuid not null references public.files(id) on delete cascade,
  job_id     uuid references public.jobs(id) on delete set null,
  status     text not null default 'processing' check (
    status in ('processing', 'review_required', 'confirmed', 'rejected', 'failed')
  ),
  events     jsonb not null default '[]'::jsonb check (jsonb_typeof(events) = 'array'),
  errors     jsonb not null default '[]'::jsonb check (jsonb_typeof(errors) = 'array'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists timetable_imports_user_created_idx
  on public.timetable_imports (user_id, created_at desc);

create trigger timetable_imports_set_updated_at before update on public.timetable_imports
  for each row execute function public.set_updated_at();

alter table public.timetable_imports enable row level security;

create policy timetable_imports_owner_all on public.timetable_imports
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
