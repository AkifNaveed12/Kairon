-- Phase 15: integrations metadata, encrypted integration tokens (server-only), and idempotent export mappings.

create table if not exists public.integrations (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null references public.profiles(id) on delete cascade,
  provider            text not null check (provider in ('google_calendar', 'github', 'notion', 'youtube')),
  status              text not null default 'disconnected' check (
    status in ('disconnected', 'pending', 'connected', 'syncing', 'error', 'reauthorization_required')
  ),
  external_account_id text check (external_account_id is null or char_length(external_account_id) <= 160),
  scopes              text[] not null default '{}',
  sync_cursor         text,
  last_sync_at        timestamptz,
  last_error          text check (last_error is null or char_length(last_error) <= 500),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  unique (user_id, provider)
);

create index if not exists integrations_user_provider_idx
  on public.integrations (user_id, provider);

create trigger integrations_set_updated_at before update on public.integrations
  for each row execute function public.set_updated_at();

alter table public.integrations enable row level security;

create policy integrations_owner_all on public.integrations
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Encrypted OAuth access/refresh tokens: RLS enabled with zero Data API client policies so encrypted secrets
-- are never readable by anon/authenticated clients (planning.md §30, doc 15 §18).
create table if not exists public.integration_tokens (
  id                      uuid primary key default gen_random_uuid(),
  integration_id          uuid not null unique references public.integrations(id) on delete cascade,
  user_id                 uuid not null references public.profiles(id) on delete cascade,
  encrypted_access_token  text not null,
  encrypted_refresh_token text,
  expires_at              timestamptz,
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now()
);

create index if not exists integration_tokens_user_idx
  on public.integration_tokens (user_id);

create trigger integration_tokens_set_updated_at before update on public.integration_tokens
  for each row execute function public.set_updated_at();

alter table public.integration_tokens enable row level security;

create table if not exists public.calendar_export_mappings (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references public.profiles(id) on delete cascade,
  provider          text not null check (provider in ('google_calendar')),
  schedule_block_id uuid not null references public.schedule_blocks(id) on delete cascade,
  external_event_id text not null check (char_length(external_event_id) between 1 and 256),
  last_exported_at  timestamptz not null default now(),
  unique (user_id, provider, schedule_block_id)
);

alter table public.calendar_export_mappings enable row level security;

create policy calendar_export_mappings_owner_all on public.calendar_export_mappings
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
