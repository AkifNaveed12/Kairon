-- Phase 1: profiles (+ new-user trigger), audit_logs, jobs, private uploads bucket.
-- The FastAPI backend connects as the database owner and enforces ownership in every query;
-- RLS is the second layer for anything reaching Postgres through the Supabase client APIs.

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- profiles ----------------------------------------------------------------------------------------

create table public.profiles (
  id                   uuid primary key references auth.users (id) on delete cascade,
  display_name         text check (char_length(display_name) <= 80),
  avatar_url           text check (char_length(avatar_url) <= 2048),
  timezone             text not null default 'UTC' check (char_length(timezone) between 1 and 64),
  domains              text[] not null default '{}'
                       check (domains <@ array['studies','learning','work','personal','fitness','projects']::text[]),
  onboarding_completed boolean not null default false,
  preferences          jsonb not null default '{}'::jsonb check (jsonb_typeof(preferences) = 'object'),
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

alter table public.profiles enable row level security;

create policy "profiles: owner can read" on public.profiles
  for select to authenticated using ((select auth.uid()) = id);

create policy "profiles: owner can update" on public.profiles
  for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

-- Insert happens only through the trigger below; delete only through the auth.users cascade.

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name, avatar_url)
  values (
    new.id,
    left(nullif(trim(coalesce(
      new.raw_user_meta_data ->> 'display_name',
      new.raw_user_meta_data ->> 'full_name',
      new.raw_user_meta_data ->> 'name'
    )), ''), 80),
    left(new.raw_user_meta_data ->> 'avatar_url', 2048)
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- audit_logs (no FK: the trail outlives account deletion; backend-only) ------------------------------

create table public.audit_logs (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid,
  action      text not null check (char_length(action) <= 100),
  metadata    jsonb not null default '{}'::jsonb,
  request_id  text,
  created_at  timestamptz not null default now()
);

create index audit_logs_user_created_idx on public.audit_logs (user_id, created_at desc);
alter table public.audit_logs enable row level security;  -- no policies: invisible to client roles

-- jobs (B4: claimed by the worker with FOR UPDATE SKIP LOCKED; first used in Phase 8) ---------------

create table public.jobs (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references auth.users (id) on delete cascade,
  type             text not null check (char_length(type) <= 100),
  status           text not null default 'queued'
                   check (status in ('queued', 'running', 'succeeded', 'failed', 'dead')),
  stage            text,
  payload          jsonb not null default '{}'::jsonb,
  result           jsonb,
  error            text,
  attempts         integer not null default 0 check (attempts >= 0),
  max_attempts     integer not null default 3 check (max_attempts > 0),
  run_after        timestamptz not null default now(),
  locked_at        timestamptz,
  locked_by        text,
  idempotency_key  text check (char_length(idempotency_key) <= 128),
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  unique (user_id, idempotency_key)
);

create index jobs_claim_idx on public.jobs (run_after) where status = 'queued';
create index jobs_user_created_idx on public.jobs (user_id, created_at desc);

create trigger jobs_set_updated_at
  before update on public.jobs
  for each row execute function public.set_updated_at();

alter table public.jobs enable row level security;

create policy "jobs: owner can read" on public.jobs
  for select to authenticated using ((select auth.uid()) = user_id);

-- storage: private uploads bucket (files are reached only through backend-issued signed URLs) --------

insert into storage.buckets (id, name, public)
values ('user-uploads', 'user-uploads', false)
on conflict (id) do nothing;
