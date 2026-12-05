-- Phase 19: shared cache of public YouTube metadata and search results (planning.md §34). Server-only.

create table public.youtube_cache (
  key        text primary key check (char_length(key) between 1 and 200),  -- 'video:<id>', 'playlist:<id>', 'search:<kind>:<sha256>'
  data       jsonb not null,
  fetched_at timestamptz not null default now()
);

-- Public metadata only, but the API key's quota pays for it: no client access.
alter table public.youtube_cache enable row level security;
