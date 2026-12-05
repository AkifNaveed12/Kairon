-- Phase 11: offline cache & sync queue support (planning.md §26, doc 18).

alter table public.profiles
  add column if not exists version integer not null default 1 check (version >= 1);

create table if not exists public.idempotency_records (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references public.profiles(id) on delete cascade,
  idempotency_key text not null check (char_length(idempotency_key) between 1 and 128),
  method          text not null,
  path            text not null,
  request_hash    text not null,
  status_code     integer not null,
  response_body   jsonb not null,
  created_at      timestamptz not null default now(),
  unique (user_id, idempotency_key, method, path)
);

create index if not exists idempotency_records_user_created_idx
  on public.idempotency_records (user_id, created_at desc);

create index if not exists tasks_user_updated_idx
  on public.tasks (user_id, updated_at desc);

create index if not exists schedule_blocks_user_updated_idx
  on public.schedule_blocks (user_id, updated_at desc);

alter table public.idempotency_records enable row level security;

create policy idempotency_records_owner_all on public.idempotency_records
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
