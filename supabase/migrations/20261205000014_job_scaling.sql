-- Phase 26: Background job scaling (pools, leases/heartbeats, stale recovery, dead-letter review).

alter table public.jobs
  add column if not exists pool text not null default 'default'
    check (pool in ('default', 'ai', 'imports', 'sync', 'notifications')),
  add column if not exists lease_expires_at timestamptz,
  add column if not exists heartbeat_at timestamptz;

-- Backfill existing historical rows so queue stats & pool claims match job_type ownership.
update public.jobs
set pool = case
  when type in ('timetable.extract', 'roadmap.extract') then 'ai'
  when type in ('notion.import') then 'imports'
  when type in ('calendar.sync', 'github.sync') then 'sync'
  when type in ('notifications.deliver') then 'notifications'
  else 'default'
end
where pool = 'default'
  and type in ('timetable.extract', 'roadmap.extract', 'notion.import', 'calendar.sync', 'github.sync', 'notifications.deliver');

-- Dedicated worker pool claim path (FOR UPDATE SKIP LOCKED filtered by pool and due run_after).
create index if not exists jobs_claim_pool_idx
  on public.jobs (pool, run_after, created_at)
  where status = 'queued';

-- Fast sweep for expired running leases during stuck-job recovery.
create index if not exists jobs_lease_expiry_idx
  on public.jobs (lease_expires_at)
  where status = 'running' and lease_expires_at is not null;

-- Fast operator inspection of dead-lettered poison jobs.
create index if not exists jobs_dead_created_idx
  on public.jobs (created_at desc)
  where status = 'dead';
