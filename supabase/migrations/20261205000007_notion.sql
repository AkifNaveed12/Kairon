-- Phase 18: Notion pages/database rows imported as resources/tasks, deduplicated by provider id (planning.md §33).

create table public.integration_imports (
  id                 uuid primary key default gen_random_uuid(),
  user_id            uuid not null references auth.users (id) on delete cascade,
  provider           text not null check (provider in ('notion')),
  external_id        text not null check (char_length(external_id) between 1 and 100),
  target_type        text not null check (target_type in ('resource', 'task')),
  target_id          uuid not null,  -- resources.id or tasks.id; checked by the service, no polymorphic FK
  external_edited_at timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  unique (user_id, provider, external_id)
);

create trigger integration_imports_set_updated_at before update on public.integration_imports
  for each row execute function public.set_updated_at();

alter table public.integration_imports enable row level security;

create policy "integration_imports: owner all" on public.integration_imports for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
