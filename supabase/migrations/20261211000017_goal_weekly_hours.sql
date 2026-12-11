-- Weekly time commitment per goal (e.g. 600 = 10 h/week). The scheduler plans exactly what is left of it each week,
-- spreads it over the remaining days and compensates missed sessions inside the same week.
alter table public.goals
  add column if not exists weekly_target_minutes integer
    check (weekly_target_minutes is null or weekly_target_minutes between 15 and 5040);
