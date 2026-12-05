-- Phase 16: GitHub activity as evidence (never proof) of work toward a goal (planning.md §31).

-- Provider activity lands in the existing activity_records stream, deduplicated by provider id.
alter table public.activity_records
  add column provider    text check (provider is null or provider in ('github')),
  add column external_id text check (external_id is null or char_length(external_id) between 1 and 200),
  add column occurred_at timestamptz;

alter table public.activity_records drop constraint activity_records_activity_type_v2_check;
alter table public.activity_records add constraint activity_records_activity_type_v3_check check (
  activity_type in (
    'session_started', 'session_paused', 'session_resumed', 'session_completed', 'session_skipped',
    'session_partial', 'manual_reschedule',
    'task_created', 'task_completed', 'task_paused', 'task_resumed', 'task_skipped', 'task_archived',
    'task_estimate_changed', 'github_commit'
  )
);

create unique index activity_records_provider_external_key
  on public.activity_records (user_id, provider, external_id) where external_id is not null;
create index activity_records_user_provider_time_idx
  on public.activity_records (user_id, provider, occurred_at desc) where provider is not null;

-- Which public repositories count toward which goal.
create table public.github_repo_links (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references auth.users (id) on delete cascade,
  goal_id         uuid not null references public.goals (id) on delete cascade,
  repo_full_name  text not null check (
                    char_length(repo_full_name) <= 140 and repo_full_name ~ '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$'
                  ),
  created_at      timestamptz not null default now(),
  unique (user_id, goal_id, repo_full_name)
);

create index github_repo_links_goal_idx on public.github_repo_links (goal_id);

alter table public.github_repo_links enable row level security;

create policy "github_repo_links: owner all" on public.github_repo_links for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
