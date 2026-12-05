-- Phase 23: targeted composite & partial indexes from query-plan analysis (planning.md §38).

create index if not exists focus_sessions_user_active_idx
  on public.focus_sessions (user_id, started_at desc)
  where status in ('active', 'paused');

create index if not exists progress_records_user_recorded_idx
  on public.progress_records (user_id, recorded_at desc);

create index if not exists roadmap_items_user_roadmap_idx
  on public.roadmap_items (user_id, roadmap_id, "position");

create index if not exists schedule_blocks_user_active_window_idx
  on public.schedule_blocks (user_id, start_at, end_at)
  where status <> 'cancelled';
