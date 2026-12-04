-- Phase 5: learning resources and what they're linked to. URLs are http(s) only (validated in the API, enforced here too).
-- The server never fetches these URLs yet (SSRF guard arrives with Phase 19 metadata fetching).

create table public.resources (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references auth.users (id) on delete cascade,
  title             text not null check (char_length(title) between 1 and 200),
  url               text check (char_length(url) <= 2048 and url ~* '^https?://'),
  type              text not null check (type in ('course', 'book', 'docs', 'video', 'website', 'article')),
  provider          text check (char_length(provider) <= 100),
  progress_percent  smallint not null default 0 check (progress_percent between 0 and 100),
  metadata          jsonb not null default '{}' check (pg_column_size(metadata) <= 2048),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

create index resources_user_created_idx on public.resources (user_id, created_at desc);

create table public.resource_links (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references auth.users (id) on delete cascade,
  resource_id      uuid not null references public.resources (id) on delete cascade,
  goal_id          uuid references public.goals (id) on delete cascade,
  roadmap_item_id  uuid references public.roadmap_items (id) on delete cascade,
  created_at       timestamptz not null default now(),
  check (num_nonnulls(goal_id, roadmap_item_id) = 1)
);

create unique index resource_links_goal_key on public.resource_links (resource_id, goal_id) where goal_id is not null;
create unique index resource_links_item_key on public.resource_links (resource_id, roadmap_item_id)
  where roadmap_item_id is not null;
create index resource_links_goal_idx on public.resource_links (goal_id) where goal_id is not null;
create index resource_links_item_idx on public.resource_links (roadmap_item_id) where roadmap_item_id is not null;
create index resource_links_user_idx on public.resource_links (user_id);

create trigger resources_set_updated_at before update on public.resources
  for each row execute function public.set_updated_at();

alter table public.resources enable row level security;
alter table public.resource_links enable row level security;

create policy "resources: owner all" on public.resources for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "resource_links: owner all" on public.resource_links for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
