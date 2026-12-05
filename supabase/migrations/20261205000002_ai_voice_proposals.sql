-- Phase 12: AI interactions (privacy-minimized audit & budget ledger) and schema-validated proposals (planning.md §27, doc 13).

create table if not exists public.ai_interactions (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references public.profiles(id) on delete cascade,
  interaction_type text not null check (
    interaction_type in ('voice_transcribe', 'voice_parse', 'roadmap_extract', 'timetable_extract', 'assistant')
  ),
  provider         text not null,
  model            text not null,
  input_metadata   jsonb not null default '{}'::jsonb check (jsonb_typeof(input_metadata) = 'object'),
  output_data      jsonb not null default '{}'::jsonb check (jsonb_typeof(output_data) = 'object'),
  status           text not null check (status in ('succeeded', 'failed', 'rejected', 'budget_exceeded')),
  latency_ms       integer not null default 0 check (latency_ms >= 0),
  created_at       timestamptz not null default now()
);

create index if not exists ai_interactions_user_created_idx
  on public.ai_interactions (user_id, created_at desc);

alter table public.ai_interactions enable row level security;

create policy ai_interactions_owner_select on public.ai_interactions
  for select to authenticated
  using ((select auth.uid()) = user_id);

create table if not exists public.ai_proposals (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references public.profiles(id) on delete cascade,
  proposal_type     text not null check (proposal_type in ('goal', 'task', 'availability', 'roadmap_draft')),
  source            text not null check (source in ('voice', 'roadmap_ai', 'timetable_import', 'assistant')),
  status            text not null default 'pending_confirmation' check (
    status in ('pending_confirmation', 'accepted', 'applied', 'rejected', 'expired')
  ),
  confidence        numeric(4, 3) not null default 0.500 check (confidence >= 0 and confidence <= 1),
  summary           text not null check (char_length(summary) between 1 and 500),
  payload           jsonb not null check (jsonb_typeof(payload) = 'object'),
  applied_entity_id uuid,
  expires_at        timestamptz not null,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

create index if not exists ai_proposals_user_status_created_idx
  on public.ai_proposals (user_id, status, created_at desc);

create trigger ai_proposals_set_updated_at before update on public.ai_proposals
  for each row execute function public.set_updated_at();

alter table public.ai_proposals enable row level security;

create policy ai_proposals_owner_all on public.ai_proposals
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
