-- Phase 2: recurring availability rules and calendar events (fixed commitments).
-- Times of day are local to the event's/user's IANA timezone; instants are timestamptz (B10).
-- Recurrence is stored as a rule and expanded on read for the requested window only.

create table public.availability_rules (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references auth.users (id) on delete cascade,
  weekday      smallint not null check (weekday between 1 and 7),            -- ISO: Monday = 1
  start_time   time not null,
  end_time     time not null,                                               -- end <= start means it ends next day
  kind         text not null default 'available' check (kind in ('available', 'blocked', 'sleep')),
  valid_from   date,
  valid_until  date,
  is_active    boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  check (start_time <> end_time),
  check (valid_from is null or valid_until is null or valid_from <= valid_until)
);

create index availability_rules_user_weekday_idx on public.availability_rules (user_id, weekday);

create trigger availability_rules_set_updated_at
  before update on public.availability_rules
  for each row execute function public.set_updated_at();

alter table public.availability_rules enable row level security;

create policy "availability_rules: owner all" on public.availability_rules
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create table public.calendar_events (
  id                   uuid primary key default gen_random_uuid(),
  user_id              uuid not null references auth.users (id) on delete cascade,
  title                text not null check (char_length(title) between 1 and 200),
  location             text check (char_length(location) <= 200),
  start_at             timestamptz not null,                                -- first occurrence
  end_at               timestamptz not null,
  timezone             text not null default 'UTC' check (char_length(timezone) between 1 and 64),
  recurrence_weekdays  smallint[] check (
                         recurrence_weekdays is null
                         or (cardinality(recurrence_weekdays) between 1 and 7
                             and recurrence_weekdays <@ array[1,2,3,4,5,6,7]::smallint[])
                       ),
  recurrence_until     date,
  is_fixed             boolean not null default true,
  source               text not null default 'manual' check (source in ('manual', 'import', 'google')),
  external_id          text check (char_length(external_id) <= 256),
  version              integer not null default 1,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  check (end_at > start_at),
  check (end_at - start_at <= interval '24 hours'),
  check (recurrence_until is null or recurrence_weekdays is not null),
  check ((source = 'manual') = (external_id is null)),
  unique (user_id, source, external_id)
);

create index calendar_events_user_start_idx on public.calendar_events (user_id, start_at);

create trigger calendar_events_set_updated_at
  before update on public.calendar_events
  for each row execute function public.set_updated_at();

alter table public.calendar_events enable row level security;

create policy "calendar_events: owner all" on public.calendar_events
  for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
