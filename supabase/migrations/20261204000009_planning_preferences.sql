-- Phase 10: enforce JSON object shape on profiles.preferences (planning.md §25).

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'profiles_preferences_object_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_preferences_object_check
      check (jsonb_typeof(preferences) = 'object');
  end if;
end $$;
