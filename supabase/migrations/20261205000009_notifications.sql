-- Phase 20: in-app notifications + preferences (planning.md §35, decision B7: no remote push).

create table public.notifications (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references auth.users (id) on delete cascade,
  category     text not null check (
                 category in ('schedule_change', 'weekly_review', 'missed_session', 'deadline_warning',
                              'session_reminder', 'integration')
               ),
  title        text not null check (char_length(title) between 1 and 120),
  body         text check (body is null or char_length(body) <= 500),
  payload      jsonb not null default '{}'::jsonb check (pg_column_size(payload) <= 2000),  -- ids only, never secrets
  deep_link    text check (deep_link is null or (deep_link ~ '^/[A-Za-z0-9/_?=&.-]*$' and char_length(deep_link) <= 200)),
  dedupe_key   text not null check (char_length(dedupe_key) between 1 and 200),
  visible_at   timestamptz not null default now(),  -- pushed past quiet hours by the outbox
  read_at      timestamptz,
  dismissed_at timestamptz,
  expires_at   timestamptz not null default now() + interval '14 days',
  created_at   timestamptz not null default now(),
  unique (user_id, dedupe_key)
);

create index notifications_user_feed_idx on public.notifications (user_id, visible_at desc)
  where dismissed_at is null;

alter table public.notifications enable row level security;

-- Clients read their own feed (and receive Realtime events through this policy); writes go through the API.
create policy "notifications: owner read" on public.notifications for select to authenticated
  using ((select auth.uid()) = user_id);

create table public.notification_preferences (
  user_id             uuid primary key references auth.users (id) on delete cascade,
  disabled_categories text[] not null default '{}' check (
                        disabled_categories <@ array['schedule_change', 'weekly_review', 'missed_session',
                          'deadline_warning', 'session_reminder', 'integration']::text[]
                      ),
  quiet_hours_start   time,
  quiet_hours_end     time,
  updated_at          timestamptz not null default now(),
  check ((quiet_hours_start is null) = (quiet_hours_end is null))
);

create trigger notification_preferences_set_updated_at before update on public.notification_preferences
  for each row execute function public.set_updated_at();

alter table public.notification_preferences enable row level security;

create policy "notification_preferences: owner all" on public.notification_preferences for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

alter publication supabase_realtime add table public.notifications;
