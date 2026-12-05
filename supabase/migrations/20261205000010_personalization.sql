-- Phase 21: adaptive personalization signals & explainable proposals (planning.md §36, doc 17 §31-41).

create table public.personalization_profiles (
  user_id                   uuid primary key references auth.users (id) on delete cascade,
  enabled                   boolean not null default true,
  preferred_window          text check (preferred_window is null or preferred_window in ('morning', 'afternoon', 'evening')),
  window_confidence         text check (window_confidence is null or window_confidence in ('low', 'medium', 'high')),
  effective_session_minutes integer check (effective_session_minutes is null or effective_session_minutes between 25 and 120),
  estimate_bias_ratio       numeric(4, 2) check (estimate_bias_ratio is null or estimate_bias_ratio between 0.50 and 2.00),
  completion_rate           numeric(4, 3) check (completion_rate is null or completion_rate between 0.000 and 1.000),
  sample_count              integer not null default 0 check (sample_count >= 0),
  signals                   jsonb not null default '[]'::jsonb check (pg_column_size(signals) <= 4000),
  last_computed_at          timestamptz,
  updated_at                timestamptz not null default now()
);

create trigger personalization_profiles_set_updated_at before update on public.personalization_profiles
  for each row execute function public.set_updated_at();

alter table public.personalization_profiles enable row level security;

create policy "personalization_profiles: owner all" on public.personalization_profiles for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create table public.personalization_proposals (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references auth.users (id) on delete cascade,
  category          text not null check (category in ('session_length', 'work_window', 'capacity', 'estimate_bias')),
  title             text not null check (char_length(title) between 1 and 120),
  explanation       text not null check (char_length(explanation) between 1 and 500),
  recommended_patch jsonb not null default '{}'::jsonb check (pg_column_size(recommended_patch) <= 1000),
  evidence          jsonb not null default '{}'::jsonb check (pg_column_size(evidence) <= 1500),
  status            text not null default 'pending' check (status in ('pending', 'accepted', 'rejected', 'expired')),
  dedupe_key        text not null check (char_length(dedupe_key) between 1 and 120),
  created_at        timestamptz not null default now(),
  decided_at        timestamptz,
  unique (user_id, dedupe_key)
);

create index personalization_proposals_user_status_idx on public.personalization_proposals (user_id, status, created_at desc);

alter table public.personalization_proposals enable row level security;

create policy "personalization_proposals: owner all" on public.personalization_proposals for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
