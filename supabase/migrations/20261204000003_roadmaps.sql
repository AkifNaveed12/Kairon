-- Phase 4: roadmaps (a path toward a goal, not a calendar) and their ordered, nestable items with prerequisites.
-- Positions are gap-free per sibling group; the unique constraint is deferred so reorders can swap within one transaction.

create table public.roadmaps (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references auth.users (id) on delete cascade,
  goal_id      uuid not null references public.goals (id) on delete cascade,
  title        text not null check (char_length(title) between 1 and 200),
  description  text check (char_length(description) <= 400),
  status       text not null default 'active' check (status in ('active', 'completed', 'archived')),
  target_date  date,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create index roadmaps_user_goal_idx on public.roadmaps (user_id, goal_id);
create index roadmaps_goal_idx on public.roadmaps (goal_id);

create table public.roadmap_items (
  id                 uuid primary key default gen_random_uuid(),
  user_id            uuid not null references auth.users (id) on delete cascade,
  roadmap_id         uuid not null references public.roadmaps (id) on delete cascade,
  parent_item_id     uuid references public.roadmap_items (id) on delete cascade,
  title              text not null check (char_length(title) between 1 and 200),
  description        text check (char_length(description) <= 2000),
  position           integer not null check (position >= 0),
  status             text not null default 'todo' check (status in ('todo', 'in_progress', 'completed', 'skipped')),
  estimated_minutes  integer check (estimated_minutes between 1 and 100000),
  target_date        date,
  completed_at       timestamptz,
  version            integer not null default 1,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  check (parent_item_id is null or parent_item_id <> id),
  constraint roadmap_items_sibling_position_key
    unique nulls not distinct (roadmap_id, parent_item_id, position) deferrable initially deferred
);

create index roadmap_items_user_idx on public.roadmap_items (user_id);
create index roadmap_items_parent_idx on public.roadmap_items (parent_item_id);

create table public.roadmap_item_prerequisites (
  item_id          uuid not null references public.roadmap_items (id) on delete cascade,
  prerequisite_id  uuid not null references public.roadmap_items (id) on delete cascade,
  user_id          uuid not null references auth.users (id) on delete cascade,
  created_at       timestamptz not null default now(),
  primary key (item_id, prerequisite_id),
  check (item_id <> prerequisite_id)
);

create index roadmap_item_prerequisites_prereq_idx on public.roadmap_item_prerequisites (prerequisite_id);
create index roadmap_item_prerequisites_user_idx on public.roadmap_item_prerequisites (user_id);

create trigger roadmaps_set_updated_at before update on public.roadmaps
  for each row execute function public.set_updated_at();
create trigger roadmap_items_set_updated_at before update on public.roadmap_items
  for each row execute function public.set_updated_at();

alter table public.roadmaps enable row level security;
alter table public.roadmap_items enable row level security;
alter table public.roadmap_item_prerequisites enable row level security;

create policy "roadmaps: owner all" on public.roadmaps for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "roadmap_items: owner all" on public.roadmap_items for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "roadmap_item_prerequisites: owner all" on public.roadmap_item_prerequisites for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
