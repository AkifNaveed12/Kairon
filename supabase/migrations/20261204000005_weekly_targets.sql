-- Phase 6: weekly targets per goal. Progress is computed from completed work, never stored (planning.md §21).

create table public.weekly_targets (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references auth.users (id) on delete cascade,
  goal_id       uuid not null references public.goals (id) on delete cascade,
  week_start    date not null check (extract(isodow from week_start) = 1), -- Monday, in the user's timezone
  metric        text not null check (metric in ('minutes', 'sessions', 'items')),
  target_value  integer not null check (target_value between 1 and 100000),
  version       integer not null default 1,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  unique (user_id, goal_id, week_start, metric)
);

create index weekly_targets_user_week_idx on public.weekly_targets (user_id, week_start);
create index weekly_targets_goal_idx on public.weekly_targets (goal_id);

create trigger weekly_targets_set_updated_at before update on public.weekly_targets
  for each row execute function public.set_updated_at();

alter table public.weekly_targets enable row level security;

create policy "weekly_targets: owner all" on public.weekly_targets for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
