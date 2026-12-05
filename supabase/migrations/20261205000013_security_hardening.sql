-- Phase 24: persistent OAuth state replay protection (multi-worker safe, server-only).

create table public.oauth_consumed_states (
  nonce      text primary key check (char_length(nonce) between 8 and 128),
  expires_at timestamptz not null
);

create index oauth_consumed_states_expires_idx on public.oauth_consumed_states (expires_at);

alter table public.oauth_consumed_states enable row level security;
-- No policies: server/service-role only, never directly accessible to client roles.
