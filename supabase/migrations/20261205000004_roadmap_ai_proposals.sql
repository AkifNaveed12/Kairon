-- Phase 14: allow structured roadmap extraction & assistant proposals in ai_proposals (planning.md §29).

alter table public.ai_proposals drop constraint if exists ai_proposals_proposal_type_check;
alter table public.ai_proposals
  add constraint ai_proposals_proposal_type_check check (
    proposal_type in ('goal', 'task', 'availability', 'roadmap_draft', 'roadmap', 'reschedule')
  );
