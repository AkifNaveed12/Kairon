-- Phase 8: schedule_runs, schedule_blocks, schedule_changes & Phase 7 schedule_block_id FKs (planning.md §23).

create table public.schedule_runs (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null references auth.users (id) on delete cascade,
  status              text not null default 'running' check (status in ('queued', 'running', 'completed', 'failed')),
  reason              text not null check (
                        reason in (
                          'manual', 'onboarding', 'task_created', 'deadline_changed',
                          'availability_changed', 'progress_changed', 'missed_session',
                          'calendar_changed', 'system'
                        )
                      ),
  window_start        timestamptz not null,
  window_end          timestamptz not null,
  input_hash          text check (input_hash is null or char_length(input_hash) <= 64),
  blocks_created      integer not null default 0 check (blocks_created >= 0),
  blocks_updated      integer not null default 0 check (blocks_updated >= 0),
  blocks_removed      integer not null default 0 check (blocks_removed >= 0),
  unscheduled_minutes integer not null default 0 check (unscheduled_minutes >= 0),
  warnings            jsonb not null default '[]'::jsonb,
  idempotency_key     text check (idempotency_key is null or char_length(idempotency_key) <= 128),
  version             integer not null default 1 check (version >= 1),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  check (window_end > window_start),
  unique (user_id, idempotency_key)
);

create index schedule_runs_user_created_idx on public.schedule_runs (user_id, created_at desc);

create trigger schedule_runs_set_updated_at before update on public.schedule_runs
  for each row execute function public.set_updated_at();

alter table public.schedule_runs enable row level security;

create policy "schedule_runs: owner all" on public.schedule_runs for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create table public.schedule_blocks (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references auth.users (id) on delete cascade,
  schedule_run_id   uuid references public.schedule_runs (id) on delete set null,
  task_id           uuid references public.tasks (id) on delete set null,
  calendar_event_id uuid references public.calendar_events (id) on delete cascade,
  title             text not null check (char_length(btrim(title)) between 1 and 200),
  kind              text not null default 'session' check (kind in ('fixed', 'buffer', 'session')),
  status            text not null default 'planned' check (
                      status in ('planned', 'completed', 'missed', 'cancelled', 'partially_completed')
                    ),
  source            text not null default 'scheduler' check (source in ('scheduler', 'manual', 'fixed')),
  start_at          timestamptz not null,
  end_at            timestamptz not null,
  is_locked         boolean not null default false,
  explain_reason    text check (explain_reason is null or char_length(explain_reason) <= 500),
  version           integer not null default 1 check (version >= 1),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  check (end_at > start_at)
);

create index schedule_blocks_user_start_idx on public.schedule_blocks (user_id, start_at);
create index schedule_blocks_user_run_idx on public.schedule_blocks (user_id, schedule_run_id)
  where schedule_run_id is not null;
create index schedule_blocks_user_task_idx on public.schedule_blocks (user_id, task_id)
  where task_id is not null;

create trigger schedule_blocks_set_updated_at before update on public.schedule_blocks
  for each row execute function public.set_updated_at();

alter table public.schedule_blocks enable row level security;

create policy "schedule_blocks: owner all" on public.schedule_blocks for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create table public.schedule_changes (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references auth.users (id) on delete cascade,
  schedule_run_id uuid not null references public.schedule_runs (id) on delete cascade,
  block_id        uuid references public.schedule_blocks (id) on delete set null,
  task_id         uuid references public.tasks (id) on delete set null,
  action          text not null check (action in ('created', 'moved', 'resized', 'removed', 'kept_locked')),
  before_start_at timestamptz,
  before_end_at   timestamptz,
  after_start_at  timestamptz,
  after_end_at    timestamptz,
  reason          text not null check (char_length(btrim(reason)) between 1 and 500),
  created_at      timestamptz not null default now()
);

create index schedule_changes_user_created_idx on public.schedule_changes (user_id, created_at desc);

alter table public.schedule_changes enable row level security;

create policy "schedule_changes: owner all" on public.schedule_changes for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- Connect Phase 7 execution tables to schedule_blocks now that it exists.
alter table public.focus_sessions
  add constraint focus_sessions_schedule_block_id_fkey
  foreign key (schedule_block_id) references public.schedule_blocks (id) on delete set null;

alter table public.progress_records
  add constraint progress_records_schedule_block_id_fkey
  foreign key (schedule_block_id) references public.schedule_blocks (id) on delete set null;
