-- Phase 22: derived daily analytics snapshots for dashboard & progress summaries (planning.md §37, doc 17 §23-30).

create table public.daily_analytics_snapshots (
  user_id              uuid not null references auth.users (id) on delete cascade,
  metric_date          date not null,
  timezone             text not null default 'UTC' check (char_length(timezone) between 1 and 64),
  planned_minutes      integer not null default 0 check (planned_minutes >= 0),
  actual_minutes       integer not null default 0 check (actual_minutes >= 0),
  available_minutes    integer not null default 0 check (available_minutes >= 0),
  completed_sessions   integer not null default 0 check (completed_sessions >= 0),
  missed_sessions      integer not null default 0 check (missed_sessions >= 0),
  rescheduled_sessions integer not null default 0 check (rescheduled_sessions >= 0),
  computed_at          timestamptz not null default now(),
  primary key (user_id, metric_date)
);

create index daily_analytics_user_date_idx on public.daily_analytics_snapshots (user_id, metric_date desc);

alter table public.daily_analytics_snapshots enable row level security;

create policy "daily_analytics_snapshots: owner all" on public.daily_analytics_snapshots for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
