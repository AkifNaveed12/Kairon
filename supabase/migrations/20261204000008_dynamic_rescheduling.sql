-- Phase 9: dynamic rescheduling version fence & change action expansion (planning.md §24).

alter table public.profiles
  add column if not exists planning_version integer not null default 1 check (planning_version >= 1);

do $$
begin
  if exists (
    select 1 from pg_constraint
    where conname = 'schedule_changes_action_check'
      and conrelid = 'public.schedule_changes'::regclass
  ) then
    alter table public.schedule_changes drop constraint schedule_changes_action_check;
  end if;
end $$;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'schedule_changes_action_v2_check'
      and conrelid = 'public.schedule_changes'::regclass
  ) then
    alter table public.schedule_changes
      add constraint schedule_changes_action_v2_check
      check (
        action in (
          'created', 'moved', 'resized', 'removed', 'kept_locked',
          'completed', 'missed', 'partially_completed'
        )
      );
  end if;
end $$;

create index if not exists schedule_changes_user_run_idx
  on public.schedule_changes (user_id, schedule_run_id);

do $$
begin
  if exists (
    select 1 from pg_constraint
    where conname = 'activity_records_activity_type_check'
      and conrelid = 'public.activity_records'::regclass
  ) then
    alter table public.activity_records drop constraint activity_records_activity_type_check;
  end if;
end $$;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'activity_records_activity_type_v2_check'
      and conrelid = 'public.activity_records'::regclass
  ) then
    alter table public.activity_records
      add constraint activity_records_activity_type_v2_check
      check (
        activity_type in (
          'session_started', 'session_paused', 'session_resumed', 'session_completed', 'session_skipped',
          'session_partial', 'manual_reschedule',
          'task_created', 'task_completed', 'task_paused', 'task_resumed', 'task_skipped', 'task_archived',
          'task_estimate_changed'
        )
      );
  end if;
end $$;
