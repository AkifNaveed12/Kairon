-- Phase 7: tasks, dependencies, checklists, focus sessions, progress & activity records (planning.md §13, §22).

create table public.tasks (
  id                        uuid primary key default gen_random_uuid(),
  user_id                   uuid not null references auth.users (id) on delete cascade,
  goal_id                   uuid references public.goals (id) on delete cascade,
  roadmap_item_id           uuid references public.roadmap_items (id) on delete set null,
  weekly_target_id          uuid references public.weekly_targets (id) on delete set null,
  title                     text not null check (char_length(btrim(title)) between 1 and 200),
  description               text check (description is null or char_length(description) <= 5000),
  status                    text not null default 'todo' check (
                              status in ('todo', 'in_progress', 'paused', 'completed', 'skipped', 'cancelled', 'archived')
                            ),
  priority                  text not null default 'normal' check (priority in ('low', 'normal', 'high')),
  original_estimate_minutes integer not null default 45 check (original_estimate_minutes between 1 and 10000),
  remaining_minutes         integer not null default 45 check (remaining_minutes between 0 and 10000),
  actual_minutes            integer not null default 0 check (actual_minutes between 0 and 100000),
  deadline                  timestamptz,
  preferred_time            text check (preferred_time in ('morning', 'afternoon', 'evening', 'any')),
  energy                    text check (energy in ('low', 'medium', 'high')),
  is_locked                 boolean not null default false,
  note                      text check (note is null or char_length(note) <= 5000),
  completed_at              timestamptz,
  version                   integer not null default 1 check (version >= 1),
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now()
);

create index tasks_user_status_idx on public.tasks (user_id, status, deadline);
create index tasks_user_goal_idx on public.tasks (user_id, goal_id) where goal_id is not null;
create index tasks_user_step_idx on public.tasks (user_id, roadmap_item_id) where roadmap_item_id is not null;

create trigger tasks_set_updated_at before update on public.tasks
  for each row execute function public.set_updated_at();

alter table public.tasks enable row level security;

create policy "tasks: owner all" on public.tasks for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- Task dependencies (edges: task_id depends on depends_on_task_id). Cycles rejected in service layer.
create table public.task_dependencies (
  id                 uuid primary key default gen_random_uuid(),
  user_id            uuid not null references auth.users (id) on delete cascade,
  task_id            uuid not null references public.tasks (id) on delete cascade,
  depends_on_task_id uuid not null references public.tasks (id) on delete cascade,
  dependency_type    text not null default 'blocks' check (dependency_type in ('blocks', 'soft')),
  created_at         timestamptz not null default now(),
  check (task_id <> depends_on_task_id),
  unique (task_id, depends_on_task_id)
);

create index task_dependencies_user_task_idx on public.task_dependencies (user_id, task_id);
create index task_dependencies_depends_idx on public.task_dependencies (depends_on_task_id);

alter table public.task_dependencies enable row level security;

create policy "task_dependencies: owner all" on public.task_dependencies for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- Sub-steps within a task (S17/S18 checklist).
create table public.task_checklist_items (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users (id) on delete cascade,
  task_id    uuid not null references public.tasks (id) on delete cascade,
  title      text not null check (char_length(btrim(title)) between 1 and 200),
  subtitle   text check (subtitle is null or char_length(subtitle) <= 200),
  completed  boolean not null default false,
  position   integer not null check (position >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (task_id, position) deferrable initially deferred
);

create index task_checklist_items_user_task_idx on public.task_checklist_items (user_id, task_id, position);

create trigger task_checklist_items_set_updated_at before update on public.task_checklist_items
  for each row execute function public.set_updated_at();

alter table public.task_checklist_items enable row level security;

create policy "task_checklist_items: owner all" on public.task_checklist_items for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- Timed execution sessions (S18/S19).
create table public.focus_sessions (
  id                   uuid primary key default gen_random_uuid(),
  user_id              uuid not null references auth.users (id) on delete cascade,
  task_id              uuid references public.tasks (id) on delete set null,
  schedule_block_id    uuid, -- FK to schedule_blocks added in Phase 8 migration.
  status               text not null default 'active' check (status in ('active', 'paused', 'finished', 'abandoned')),
  started_at           timestamptz not null default now(),
  paused_at            timestamptz,
  paused_total_seconds integer not null default 0 check (paused_total_seconds >= 0),
  finished_at          timestamptz,
  planned_minutes      integer not null check (planned_minutes between 1 and 600),
  actual_minutes       integer check (actual_minutes is null or actual_minutes between 0 and 1440),
  note                 text check (note is null or char_length(note) <= 5000),
  version              integer not null default 1 check (version >= 1),
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);

create index focus_sessions_user_task_idx on public.focus_sessions (user_id, task_id, started_at desc);

create trigger focus_sessions_set_updated_at before update on public.focus_sessions
  for each row execute function public.set_updated_at();

alter table public.focus_sessions enable row level security;

create policy "focus_sessions: owner all" on public.focus_sessions for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- Append-oriented observation log: drives weekly targets (minutes, sessions) and progress summaries.
create table public.progress_records (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references auth.users (id) on delete cascade,
  task_id           uuid references public.tasks (id) on delete set null,
  goal_id           uuid references public.goals (id) on delete cascade,
  schedule_block_id uuid, -- FK to schedule_blocks added in Phase 8 migration.
  focus_session_id  uuid references public.focus_sessions (id) on delete set null unique,
  planned_minutes   integer not null check (planned_minutes >= 0),
  actual_minutes    integer not null check (actual_minutes >= 0),
  remaining_minutes integer not null check (remaining_minutes >= 0),
  status            text not null check (status in ('completed', 'partial', 'skipped', 'missed')),
  recorded_at       timestamptz not null default now(),
  created_at        timestamptz not null default now()
);

create index progress_records_user_goal_idx on public.progress_records (user_id, goal_id, recorded_at);
create index progress_records_user_task_idx on public.progress_records (user_id, task_id, recorded_at);

alter table public.progress_records enable row level security;

create policy "progress_records: owner all" on public.progress_records for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- System-generated behavior/event stream (never client-fabricated).
create table public.activity_records (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references auth.users (id) on delete cascade,
  task_id       uuid references public.tasks (id) on delete set null,
  goal_id       uuid references public.goals (id) on delete cascade,
  activity_type text not null check (
                  activity_type in (
                    'session_started', 'session_paused', 'session_resumed', 'session_completed', 'session_skipped',
                    'task_created', 'task_completed', 'task_paused', 'task_resumed', 'task_skipped', 'task_archived',
                    'task_estimate_changed'
                  )
                ),
  metadata      jsonb not null default '{}'::jsonb,
  created_at    timestamptz not null default now()
);

create index activity_records_user_created_idx on public.activity_records (user_id, created_at desc);
create index activity_records_user_task_idx on public.activity_records (user_id, task_id, created_at desc);

alter table public.activity_records enable row level security;

create policy "activity_records: owner all" on public.activity_records for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
