# context.md

## 2026-12-02 — Flutter foundation + screens S01–S06 (frontend-first)

Changed:
Design tokens and Material theme (`mobile/lib/core/theme`), go_router (`core/routing`), Riverpod onboarding draft state, and screens S01 Splash, S02 Welcome, S03 Auth, S04 Domains, S05 Timetable, S06 Goals, matched against the Stitch PNGs at 390 dp.

Issue / Root Cause:
`SliverFillRemaining` + shrink-wrapped `GridView` threw on intrinsic sizing; the comps also place footers in flow, not pinned to the bottom.

Resolution:
Onboarding uses a plain scroll column with a 40 dp footer gap; the domain grid is two plain rows. The font is bundled (no runtime fetch). Auth, timetable import and step 4 navigation are marked `shortcut:` until the backend phases land.

Affected:
mobile/lib/{app,core/theme,core/routing,shared/widgets,features/auth,features/onboarding}, mobile/assets, pubspec (flutter_svg added, google_fonts removed), DESIGN.md (accentWash token, icon weight 400).

## 2026-12-02 — Onboarding S07–S11 and Today S12 (frontend-first)

Changed:
Roadmap, Resources, Review, Plan Generation and Plan Review steps plus the Today workspace with its 5-tab shell. Review reads the real onboarding draft; S11 → Today replaces the stack.

Issue / Root Cause:
No scheduler backend exists yet, but S10–S12 need a plan; the Android build also failed on Kotlin incremental caches across drives (C: pub cache vs D: project).

Resolution:
`PlanRepository` is the single seam; `FixturePlanRepository` (marked `shortcut:`) returns a deterministic week until the FastAPI scheduler lands. `kotlin.incremental=false` in android/gradle.properties. Resource input only becomes a link for http(s).

Affected:
mobile/lib/features/{onboarding,plan,today}, mobile/lib/app/workspace_shell.dart, core/routing, core/utilities, shared/widgets (OrDivider, showNotYetAvailable).

## 2026-12-02 — Progress report and secrets guide

Changed:
Added `Kairon_Documentation/Developement_Documentation/PROGRESS.md`: build status (Wave 1 UI 12/21, frontend ~40 %, V1 ~15 %), what is intentionally fake, pending frontend order (tab shell → S13/S21 → S14–S16 → S17–S20 → Wave 2 → quality gate), backend phases, and where env vars/API keys go.

Issue / Root Cause:
Teammates had no single place to see status, and no rule yet for where secrets live.

Resolution:
Secrets only in `backend/.env` (git-ignored; `.env.example` committed) and platform secret stores; Flutter gets public config only (API URL, Supabase URL + anon key) via `--dart-define-from-file=env/dev.json`. `test`/`dev` branches still to be created before backend work.

Affected:
Kairon_Documentation/Developement_Documentation/PROGRESS.md (keep it updated at the end of every feature branch).

## 2026-12-02 — Workspace S13–S18 (Plan, Goals, Roadmaps, Step/Task Detail, Focus Mode)

Changed:
Moved WorkspaceShell to `go_router` `StatefulShellRoute.indexedStack` (5 branches + Wave 2 placeholders for Resources/Settings), added `AppTheme.focusDark` + `AppTypography.display`, extracted `AdaptiveBanner`/`ChecklistItemCard`/`ResourceItemTile`, and built S13 Plan (Week/Day), S14 Goals Hub, S15 Goal Detail/Roadmap, S16 Step Detail, S17 Task Detail, and S18 Focus Mode with a wall-clock `FocusSessionTimer`.

Issue / Root Cause:
Task Detail (S17) can be entered from Today, Plan, or Goals while keeping the bottom bar visible (unlike full-screen Focus Mode S18), and timer state must survive app backgrounding without relying on tick counts.

Resolution:
Mounted `tasks/:taskId` as a sub-route under Today, Plan, and Goals branches (plus a `/tasks/:taskId` deep-link redirect) while placing `/focus/:sessionId` on `_rootNavigatorKey`; `FocusSessionTimer` computes elapsed/remaining from `startedAt` + accumulated duration. Fixture repositories (`FixturePlanRepository`, `FixtureGoalsRepository`, `FixtureTaskRepository`) and Wave 2 actions remain marked `shortcut:`.

Affected:
mobile/lib/{app/workspace_shell.dart,core/routing/app_router.dart,core/theme/app_{theme,typography}.dart,shared/widgets/{adaptive_banner,checklist_item_card,resource_item_tile}.dart,features/{plan,today,goals,tasks,focus_session}}, mobile/test/features/{focus_session/focus_timer_test.dart,workspace/workspace_screens_test.dart}, PROGRESS.md.

## 2026-12-02 — Adaptive Loop S19–S21 (Session Summary, Updated Today, Plan Upcoming)

Changed:
Built S19 Session Summary (`/sessions/:sessionId/summary`), S20 Today "What changed?" adaptive state (`/today?changed=1` with timeline rail, expandable 3-adjustment list, rescheduled block styling, and tomorrow recap), and S21 Plan Upcoming horizon inside the unified `PlanScreen` (`Today | Week | Upcoming` + week summary + Move/Adjust/Open detail actions). Added `mobile/web/` so the app runs locally on Chrome.

Issue / Root Cause:
Finishing Focus Mode (S18) previously popped with a placeholder snackbar, and S12's Details / Something changed? actions had nowhere to show what the adaptive reschedule moved.

Resolution:
Wired S18 Finish confirmation → S19 Session Summary → S20 `/today?changed=1` → S21 `/plan?horizon=upcoming`, completing the full 21-screen Wave 1 loop on fixtures; Move/Adjust and GitHub activity taps remain marked `shortcut:`.

Affected:
mobile/lib/{core/routing/app_router.dart,features/focus_session/presentation/screens/{focus_mode_screen,session_summary_screen}.dart,features/plan/{domain/plan_models,data/plan_repository,presentation/screens/plan_screen,presentation/widgets/schedule_block_card}.dart,features/today/presentation/screens/today_screen.dart}, mobile/test/features/workspace/workspace_screens_test.dart, mobile/web/, PROGRESS.md.

## 2026-12-03 — Backend roadmap, skeleton and env files

Changed:
Rewrote planning.md as a backend-only roadmap (Phase 1 = backend foundation + Supabase + Google/email auth → Phase 29 release), recorded backend decisions B1–B12, auth/session design, API/schema gaps the built UI needs, and per-phase gates. Created the `backend/` modular-monolith skeleton, `supabase/{migrations,seed,tests}`, `backend/.env.example`, and git-ignored `backend/.env` + `mobile/env/dev.json`.

Issue / Root Cause:
Docs disagreed on backend layout (architecture.md §7 layered vs docs 05/06 per-module), queue tech and migration ownership; Firebase was assumed for push.

Resolution:
Per-module layout (docs 05/06), Supabase SQL migrations as the only schema source, Postgres SKIP LOCKED job table (no Redis), JWKS JWT verification, Gemini + Groq behind AIProvider, Supabase-only notifications (in-app + local; no remote push).  Old phase numbers map via planning.md §8.3.

Affected:
Kairon_Documentation/Developement_Documentation/{planning.md,PROGRESS.md}, backend/, supabase/, mobile/env/, .gitignore.

## 2026-12-03 — Settings, Resources and email auth (Wave 2 UI)

Changed:
Built `/auth/email` (sign-in, sign-up, forgot password with validation), the Settings tab (profile, account, planning, notifications, integrations, privacy & data, about, sign out, delete account with confirmation) and the Resources tab (resources grouped by goal with filters). Avatar now opens Settings. Env templates trimmed to required keys; Google Sheets removed from scope.

Issue / Root Cause:
Resources/Settings were placeholders and the auth buttons skipped straight to onboarding, so sign-out and account deletion had nowhere to live.

Resolution:
`AuthRepository` + `AuthController` with a `FixtureAuthRepository` (swap for Supabase in backend Phase 1); `endSession()` in `app/session.dart` signs out/deletes and invalidates every user-scoped provider so the next account starts clean.

Affected:
mobile/lib/{app/session.dart,app/workspace_shell.dart,core/routing/app_router.dart,core/theme/app_colors.dart (errorSubtle),features/auth/{data,domain,presentation/screens/email_auth_screen.dart},features/settings,features/resources,shared/widgets/resource_item_tile.dart}, mobile/test/, DESIGN.md §15, backend/.env.example, mobile/env/example.json.

## 2026-12-03 — Backend Phase 1: foundation, Supabase auth, profile (`feature/auth-foundation`)

Changed:
FastAPI modular monolith (`backend/app`): pydantic-settings config that names missing keys only, async SQLAlchemy via the pooler (statement cache off), `{"error":{code,message,request_id}}` envelope, request-ID + security-header middleware, JSON logs without headers/queries, per-user in-process rate limits, `/health` + `/ready`, Supabase JWT verification via JWKS (ES256/RS256, `aud`, `iss`, `exp`). Migration `profiles` + `handle_new_user` trigger + RLS, `audit_logs`, `jobs`, private `user-uploads` bucket. `GET/PATCH /profile`, `GET /account/export`, `DELETE /account`. Flutter: `SupabaseAuthRepository` (Google via `google_sign_in` 7 → `signInWithIdToken`, email/password, reset), session in `flutter_secure_storage`, dio client (bearer, request id, 401 → refresh once → retry once on a bare client → local sign-out), `appRouterProvider` redirect by session + Splash routing by `onboarding_completed`, S04 saves domains, S11 marks onboarding done.

Issue / Root Cause:
The system Python 3.12 is 32-bit (greenlet won't build); Windows has no IANA tz database; Supabase's `AuthUser` clashes with ours; retrying inside a `QueuedInterceptor` with the same Dio deadlocks on a second error; refreshing while offline would have signed users out.

Resolution:
`python-preference = "only-managed"` (uv 64-bit 3.12), `tzdata` dependency, `hide AuthUser`, retry on a bare Dio, keep the session on `AuthRetryableFetchException`. Account deletion calls the Supabase admin API first and relies on `on delete cascade`, so no transaction is held across the external call. Unit tests never read real secrets; integration/RLS tests run only with `KAIRON_TEST_ENV=real`.

Affected:
backend/{pyproject.toml,uv.lock,Dockerfile,README.md,app/{core,api/v1,modules/{profile,audit,jobs}},tests}, supabase/{config.jsonc,migrations/20261203000001_profiles_audit_jobs.sql}, mobile/lib/{main.dart,app/app.dart,core/{config,networking,routing/app_router.dart},features/{auth,profile},features/onboarding/.../{domains,plan_review}_screen.dart}, mobile/android (INTERNET permission, auth deep link, debug cleartext to 10.0.2.2), mobile/test/support/fakes.dart, API_SPECIFICATION.md §30–31, database_schema.md §11.

## 2026-12-04 — Backend Phase 2: fixed schedule + availability (`feature/fixed-schedule`)

Changed:
Migration `availability_rules` + `calendar_events` (weekly recurrence as `recurrence_weekdays` + `recurrence_until` + event timezone, expanded on read), `/calendar/events` CRUD + `/calendar/occurrences`, `/availability` CRUD + `/availability/free`, fixed-event conflict detection (`409 SCHEDULE_CONFLICT`), optimistic `version`, `IntegrityError` → `409 CONFLICT`, shared `time`/`pagination`/`ownership` helpers. Flutter: `CalendarRepository`, shared `showKaironSheet`, Wave 2 manual commitment sheet on S05, S09 lists commitments, S04 sends the device IANA timezone (`flutter_timezone`).

Issue / Root Cause:
`Mapped[datetime]` defaulted to `timestamp without time zone`, so asyncpg rejected aware datetimes — only the live DB showed it. The dev DB host is IPv6-only and the `.env` URL was malformed, so migrations ran through the IPv4 session pooler (`aws-1-ap-southeast-1`).

Resolution:
`Base.type_annotation_map = {datetime: DateTime(timezone=True)}` once for every model; DB password is percent-encoded in config. Integration fixtures moved to `tests/integration/conftest.py` (fresh user pair per module).

Affected:
supabase/migrations/20261204000001_fixed_schedule.sql, backend/app/{core/{config,database,errors}.py,shared,modules/{calendar,availability}}, backend/tests, mobile/lib/{features/schedule,shared/widgets/kairon_sheet.dart,features/onboarding/.../{timetable,review,domains}_screen.dart,features/profile}, API_SPECIFICATION.md §72.1, database_schema.md §24.1.

## 2026-12-04 — Backend Phase 3: goals (`feature/goals`)

Changed:
Migration `goals` (category, target date, priority low|normal|high, status incl. planned/paused/archived, completed_at, version) + RLS; `/goals` CRUD with status filter (archived hidden by default), lifecycle rules in `goals/domain.py` (`409 INVALID_STATUS_TRANSITION`), optimistic version. Flutter: `goalsProvider` is now an `AsyncNotifier` over `ApiGoalsRepository` (mutate → reload, errors surface as snackbars via `runGuarded`); Goals tab has skeleton/error states; S15 Pause/Resume/Archive persist; S06 creates/deletes goals on the server and keeps their ids on the draft.

Issue / Root Cause:
Detail screens fell back to `goals.first`, which crashes on an empty list once data is real.

Resolution:
`GoalUnavailable` covers loading, error and "no longer available". The UI keeps three tabs: API `planned` + `paused` both show under "Planned"; Pause sends `paused`. Scheduler-derived goal fields (sessions this week, upcoming work) stay empty until Phases 7–8. `FixtureGoalsRepository` moved to `mobile/test/support`.

Affected:
supabase/migrations/20261204000002_goals.sql, backend/app/modules/goals, backend/tests/{unit/test_goals.py,integration/test_goals_api.py}, mobile/lib/{features/goals,features/onboarding/{domain,presentation},features/resources,shared/widgets/async_states.dart}, mobile/test, API_SPECIFICATION.md §36.1, database_schema.md §12.1.

## 2026-12-04 — Backend Phase 4: roadmaps + items (`feature/roadmaps`)

Changed:
Migration `roadmaps`, `roadmap_items` (nestable, gap-free positions per level), `roadmap_item_prerequisites`, all with RLS. `/roadmaps` CRUD with derived progress, items CRUD, `reorder`, `prerequisites` (cycle → `409 DEPENDENCY_CYCLE`), nesting ≤ 5 levels, ≤ 500 items. Flutter: goals load their roadmap + items (flattened depth-first into steps); step complete/reopen, Wave 2 add/edit step sheet, skip, delete behind a confirm dialog; S07 saves the onboarding roadmap for the chosen goal.

Issue / Root Cause:
Reordering swaps positions, which a plain unique constraint rejects mid-transaction.

Resolution:
`unique nulls not distinct (roadmap_id, parent_item_id, position) deferrable initially deferred`; the service renumbers whole sibling groups. Progress is computed (completed ÷ non-skipped), never stored. Client derives "current step" with `normalizeSteps`; the step's tasks stay local until Phase 7.

Affected:
supabase/migrations/20261204000003_roadmaps.sql, backend/app/modules/roadmaps, backend/tests/{unit/test_roadmaps_domain.py,integration/test_roadmaps_api.py}, mobile/lib/features/{goals,onboarding}, mobile/test/{support/fixture_goals.dart,features/goals}, API_SPECIFICATION.md §45.1, database_schema.md §14.1.

## 2026-12-04 — Backend Phase 5: resources (`feature/resources`)

Changed:
Migration `resources` + `resource_links` (goal xor roadmap item) with RLS. `/resources` CRUD, `PUT /resources/{id}/links`, filters by goal/step/type. `GET /account/export` now dumps every app table owned by the user (Phases 2–5 had been missing). Flutter: goals and steps load their linked resources; Wave 2 add-link sheet on S15/S16; S08 saves each resource linked to the roadmap's goal; links open through `url_launcher` (http/https only) on S15, S16, task detail, focus mode and the Resources tab; API field errors are shown instead of "Request validation failed."

Issue / Root Cause:
Resource URLs are user input that the app later opens — `javascript:`/`intent:`/`file:` links would be an attack path.

Resolution:
Checked three times: Pydantic `normalize_url` (scheme, host, no credentials/control chars), a DB check `url ~* '^https?://'`, and `openLink` on the device (only http(s) ever launches). The server never fetches URLs yet.

Affected:
supabase/migrations/20261204000004_resources.sql, backend/app/modules/{resources,profile/service.py}, backend/tests/{unit/test_resources.py,integration/test_resources_api.py,integration/test_profile_api.py}, mobile/lib/features/{goals,resources,onboarding}, mobile/lib/shared/widgets/{open_link,kairon_sheet}.dart, AndroidManifest `<queries>`, API_SPECIFICATION.md §46.1, database_schema.md §15.1.

## 2026-12-04 — Backend Phase 6: weekly targets (`feature/weekly-targets`)

Changed:
Migration `weekly_targets` (Monday `week_start` check, metric minutes|sessions|items, unique per goal/week/metric) with RLS. `/weekly-targets` CRUD; any `week_start` normalizes to its Monday; default week = current week in the profile timezone. Progress computed on read: `items` = roadmap steps completed inside the local week; minutes/sessions return 0 until Phase 7 progress records. Account export includes targets. Flutter: S15 progress card gets a pacing line ("This week: 1 of 3 steps") with a Wave 2 set/edit/remove target sheet; S21 shows a "Weekly targets" card for the viewed week (hidden when none).

Issue / Root Cause:
Spec §85 has `target_minutes` + stored `completed_minutes`; planning §21 wants metrics and derived progress — a stored counter drifts from real work.

Resolution:
Followed planning: `metric` + `target_value`, no counter column. Week bounds go through `shared/time.local_datetime` so DST weeks are 167/169 h; tested with a step completed one minute before Monday 00:00 Asia/Karachi.

Affected:
supabase/migrations/20261204000005_weekly_targets.sql, backend/app/modules/weekly_targets, backend/app/modules/profile/service.py, backend/tests/{unit/test_weekly_targets.py,integration/test_weekly_targets_api.py}, mobile/lib/features/goals/{data/weekly_targets_repository.dart,presentation}, mobile/lib/features/plan/presentation/screens/plan_screen.dart, mobile/test, API_SPECIFICATION.md §86.1, database_schema.md §28.1.

## 2026-12-04 — Backend Phase 7: tasks, checklists, focus sessions & progress (`feature/tasks-focus`)

Changed:
Migration `tasks`, `task_dependencies` (unique pair, self-check), `task_checklist_items` (deferrable unique positions), `focus_sessions`, `progress_records` (unique `focus_session_id`), and `activity_records` with RLS (`"owner all"`) and triggers. Implemented `/api/v1/tasks` CRUD + `complete`/`pause`/`resume`/`archive`, dependency cycle check (`409 DEPENDENCY_CYCLE`), checklist CRUD, `/api/v1/focus-sessions` (`start`/`pause`/`resume`/`finish`/`PATCH note`), `/api/v1/tasks/{id}/progress`, `/api/v1/progress/summary`, and `/api/v1/activity`. Replaced the `weekly_targets` `minutes`/`sessions` `0` placeholder with real queries over `progress_records`; added all 6 tables to `GET /account/export`. Flutter: replaced `FixtureTaskRepository` (moved to `mobile/test/support/fixture_tasks.dart`) with `ApiTaskRepository` + `ApiFocusRepository`, wired S16 step tasks, S17 task/checklist/note, S18 focus timer & API lifecycle, and S19 summary + note persistence.

Issue / Root Cause:
1. Under Supabase's PgBouncer transaction pooler (`port 6543`), SQLAlchemy's default `prepared_statement_cache` + named `__asyncpg_<uuid>__` statements raised `InvalidSQLStatementNameError` on multi-query transactions.
2. Freshly minted Supabase JWTs checked within milliseconds hit `401 AUTH_INVALID` when the Auth server clock led local time by ~1s.

Resolution:
Set `prepared_statement_cache_size: 0` alongside `statement_cache_size: 0` and `prepared_statement_name_func: lambda: ""` in `core/database.py`, and added `leeway=5` to `jwt.decode` in `core/auth.py`. Kept `schedule_block_id` as a nullable UUID without FK until Phase 8 introduces `schedule_blocks`. Verified with `ruff`, `mypy --strict`, `KAIRON_TEST_ENV=real pytest -q tests` (85 passed incl. RLS), `flutter analyze`, and `flutter test` (18 passed).

Affected:
supabase/migrations/20261204000006_tasks_focus.sql, backend/app/{api/v1/router.py,core/{auth,database}.py,modules/{tasks,focus_sessions,progress,profile/service.py,weekly_targets/service.py}}, backend/tests/{unit/{test_tasks,test_focus_sessions}.py,integration/test_tasks_focus_api.py}, mobile/{lib/{app/session.dart,core/routing/app_router.dart,features/{focus_session,goals,tasks}},test/{features/{tasks,workspace}/,support/fixture_{goals,tasks}.dart,widget_test.dart}}, API_SPECIFICATION.md §63.1/§90.1, database_schema.md §28.1, planning.md §8.1, PROGRESS.md, HANDOFF.md, Versions_Documentation/v0.7.0-tasks-focus.md.

## 2026-12-04 — Backend Phase 8: Scheduler V1, onboarding submit & jobs (`feature/scheduler-v1`)

Changed:
Migration `schedule_runs`, `schedule_blocks` (indexed on `(user_id, start_at)`), and `schedule_changes` with RLS (`"owner all"`), triggers, and foreign keys from `focus_sessions.schedule_block_id` / `progress_records.schedule_block_id`. Implemented `scheduling/engine/` (`types`, deterministic `scoring`, split/dependency `allocator`, hard-constraint `validator`), `/api/v1/schedule` (`GET`, `POST /generate` with `Idempotency-Key`, `GET /runs/{id}`, `POST /blocks/{id}/lock|unlock`), `/api/v1/onboarding/complete`, `/api/v1/jobs/{id}`, and `app/workers/runner.py` (`FOR UPDATE SKIP LOCKED` worker + retry backoff/dead-letter). Added `schedule_runs`, `schedule_blocks`, `schedule_changes`, `jobs` to `/account/export`. Flutter: moved `FixturePlanRepository` to `mobile/test/support/fixture_plan.dart`, implemented `ApiPlanRepository`, wired S10 job stage polling (`goals` → `schedule` → `roadmap` → `time` → `plan`), S11 review handoff, S12 Today & NOW, and S13/S21 block lock/unlock.

Issue / Root Cause:
1. Launching `BackgroundTasks` while `Depends(get_session)` still held an open transaction on `profiles` caused an uncommitted-row wait lock timeout when the worker read `profiles`.
2. Pre-enqueuing an idempotency job with `{}` before creating onboarding goals/tasks caused the queued job to keep the empty window payload instead of the request's `start`/`end`.

Resolution:
Committed `onboarding/complete` explicitly via `get_sessionmaker().begin()` before scheduling `BackgroundTasks` and checked idempotency by querying `jobs` first without inserting `{}`. Verified with `ruff`, `mypy --strict` (97 files), `KAIRON_TEST_ENV=real pytest -q tests` (92 passed incl. RLS), `flutter analyze`, `flutter test` (19 passed), `flutter build web`, and Chrome debug launch at `http://localhost:5000`.

Affected:
supabase/migrations/20261204000007_scheduler_v1.sql, backend/Dockerfile, backend/app/{api/v1/router.py,workers/runner.py,modules/{jobs,onboarding,profile/{schemas,service}.py,scheduling}}, backend/tests/{unit/test_scheduler_engine.py,integration/test_scheduler_api.py}, mobile/{lib/features/{onboarding,plan,today},test/{features/**,support/fixture_plan.dart,widget_test.dart}}, API_SPECIFICATION.md §80.1, database_schema.md §27.1, planning.md §8.1, PROGRESS.md, HANDOFF.md, Versions_Documentation/v0.8.0-scheduler-v1.md.

## 2026-12-04 — Backend Phase 9: Dynamic rescheduling & change explanations (`feature/dynamic-rescheduling`)

Changed:
Migration `20261204000008_dynamic_rescheduling.sql` (`profiles.planning_version`, expanded `schedule_changes` actions for execution outcomes, indexed `(user_id, schedule_run_id)`, expanded `activity_records` types for `session_partial` & `manual_reschedule`). Implemented `app/modules/rescheduling/` (`domain.py` selective horizon & diff reconciler + human-readable reason formatting, `schemas.py`, `service.py`, `router.py` exposing `POST /api/v1/schedule/reschedule`, `GET /api/v1/schedule/changes`, `PATCH /api/v1/schedule/blocks/{id}`, `POST .../complete|miss|partial`), stale `planning_version`/`version` conflict checks (`409 VERSION_CONFLICT`), `Profile FOR UPDATE` serialization, worker `schedule.reschedule` job handling, and automatic mutation triggers in `tasks`, `calendar`, `availability`, and `focus_sessions`. Flutter: updated `PlanRepository`/`ApiPlanRepository`/`FixturePlanRepository` with block actions, `changes`, and `reschedule`; built Wave 2 `showBlockRescheduleSheet` & `showHorizonRescheduleSheet`; wired S11–S13, S16–S17, and S19–S21 change banners & adaptive adjustment cards (eliminating all 6 Phase 9 `shortcut:` placeholders).

Issue / Root Cause:
1. Initial partial/complete triggers used `reason="progress_changed"` without respecting `pivot_at`, pulling future scheduled blocks backward before `block.end_at`, and single-block manual moves (`< 1d` window) risked narrowing subsequent horizon lookups.
2. Postgres `activity_records_activity_type_check` rejected `session_partial` and `manual_reschedule`, and inside Wave 2 bottom sheets `Row(children: [Expanded(TextField), OutlinedButton])` triggered unbounded-width layout assertions because `AppTheme` defaults button width to infinity.

Resolution:
Honored `pivot_at` on `progress_changed` and scoped auto-horizon anchor queries to runs `>= 1 day`, expanded `activity_records` and `schedule_changes` check constraints idempotently in `000008`, and constrained inline `OutlinedButton`s (`minimumSize: Size(0, 48)`). Verified with `ruff check` & `format --check` (127 files), `mypy` (102 source files), `KAIRON_TEST_ENV=real pytest -q tests` (96 passed incl. concurrency & RLS), `flutter analyze`, `flutter test` (20 passed), and `flutter build web`.

Affected:
supabase/migrations/20261204000008_dynamic_rescheduling.sql, backend/app/{api/v1/router.py,workers/runner.py,modules/{rescheduling,scheduling,profile,tasks,calendar,availability,focus_sessions}}, backend/tests/{unit/test_rescheduling_domain.py,integration/test_rescheduling_api.py}, mobile/{lib/features/{plan,today,focus_session,tasks,goals,onboarding},test/{support/fixture_plan.dart,features/plan/rescheduling_flow_test.dart}}, API_SPECIFICATION.md §83.1, database_schema.md §27.2, PROGRESS.md, HANDOFF.md, Versions_Documentation/v0.9.0-dynamic-rescheduling.md.

## 2026-12-04 — Backend Phase 10: Minimum viable day & planning preferences (`feature/planning-preferences`)

Changed:
Migration `20261204000009_planning_preferences.sql` adding `profiles_preferences_object_check` (`jsonb_typeof(preferences) = 'object'`). Implemented `profile/preferences.py` (`PlanningPreferences` defaults: `day_mode`, `minimum_day_minutes` 60, `normal_day_minutes` 180, `deep_work_day_minutes` 300, `preferred_session_minutes` 60, `break_minutes` 10, `latest_work_time` `22:00`, `sleep_start` `23:00`, `sleep_end` `07:00`, plus `validate_preferences` rejecting inverted day budgets, <4h/>14h sleep windows, or cutoff inside sleep), strict `PlanningPreferencesPatch` (`extra="forbid"`) on `PATCH /api/v1/profile`, hydrated `ProfileOut.preferences`, and automatic rescheduling when preferences change. Integrated soft preference scoring (`window_preference_bonus`, configurable chunk size up to 120m, break spacing that avoids stranding tight fits, default sleep protection when no explicit sleep rules exist, `DAY_OVERLOAD` warnings, and `context_hash` inclusion) into `scheduling/engine/` and `scheduling/service.py`. Flutter: added `PlanningPreferences`, `DayMode`, and `profileProvider` in `profile_repository.dart`, updated `FakeProfileRepository` & `endSession`, built Wave 2 `PlanningPreferencesSheet`, and wired Settings → Planning preferences row.

Issue / Root Cause:
Disposing `TextEditingController`s inside a `finally` block right after `await showKaironSheet(...)` ran immediately upon `Navigator.pop` while the bottom-sheet exit transition frames were still painting the `TextField`s.

Resolution:
Moved the controllers and form state into a dedicated `_PlanningPreferencesForm` `StatefulWidget` so Flutter disposes them only after the route transition unmounts cleanly. Verified with `ruff check` & `format --check` (130 files), `mypy` (103 source files), `KAIRON_TEST_ENV=real pytest -q tests` (100 passed incl. conflicts, overload reporting, determinism & RLS), `flutter analyze`, `flutter test` (21 passed), and `flutter build web`.

Affected:
supabase/migrations/20261204000009_planning_preferences.sql, backend/app/modules/{profile/{preferences,schemas,service}.py,scheduling/{service.py,engine/{allocator,scoring,types}.py}}, backend/tests/{unit/test_planning_preferences.py,integration/test_planning_preferences_api.py}, mobile/{lib/{app/session.dart,features/{profile/data/profile_repository.dart,settings/presentation/{screens/settings_screen.dart,widgets/planning_preferences_sheet.dart}}},test/{support/fakes.dart,features/settings/planning_preferences_test.dart}}, API_SPECIFICATION.md §31.2, database_schema.md §11.1, PROGRESS.md, HANDOFF.md, Versions_Documentation/v0.10.0-planning-preferences.md.

## 2026-12-05 — Backend Phase 11: Offline cache and sync queue (`feature/offline-sync`)

Changed:
Migration `20261205000001_offline_sync.sql` (`profiles.version`, `public.idempotency_records` with SHA-256 request hashing + owner RLS `(select auth.uid()) = user_id`, and `(user_id, updated_at desc)` indexes on `tasks` and `schedule_blocks`). Added `backend/app/shared/sync.py` (`parse_if_match`, `resolve_expected_version`, `run_idempotent`), `GET /api/v1/schedule/today`, `updated_since` cursors + `synced_at` timestamps on `/tasks`, `/schedule`, and `/schedule/today`, `If-Match` + `Idempotency-Key` support across profile/tasks/checklist/focus-sessions/schedule-blocks mutations, and doc 18 §24 completion conflict merge on `complete_task` & `complete_block`. Flutter: added `sqflite` + `shared_preferences` behind non-secret user-scoped `OfflineStore` (`SqliteOfflineStore` on mobile, `PrefsOfflineStore` on Web, `MemoryOfflineStore` in tests), implemented `SyncController` (FIFO outbox, bounded 5-attempt backoff, server-authoritative `409` handling, `syncRevision` invalidation, sign-out wipe in `endSession`), wired caching & offline queueing into `ApiPlanRepository`, `ApiTaskRepository`, `ApiProfileRepository`, `TodayScreen`, `PlanScreen`, `SettingsScreen`, and added `OfflineSyncBanner` to `WorkspaceShell`.

Issue / Root Cause:
1. Dart tuple `(a, b).wait` wraps concurrent Dio network failures inside `ParallelWaitError` instead of throwing `DioException`, bypassing `on DioException` offline fallbacks in `ApiPlanRepository.today`/`week` and `ApiTaskRepository.fetchTask`.
2. Using `await Future<void>.delayed(Duration.zero)` inside `testWidgets` hangs under `FakeAsync` before `tester.pump()`.

Resolution:
Switched parallel repository fetches from record `.wait` to `Future.wait([...])` so network errors throw `DioException` directly and hit cached offline snapshots reliably; updated widget test setup to pump frames cleanly via `tester.pumpAndSettle()` + `addTearDown`. Verified with `ruff format --check` (133 files), `ruff check`, `mypy` (104 source files, 0 issues), `KAIRON_TEST_ENV=real pytest -q tests` (103 passed incl. RLS), `flutter analyze` (0 issues), `flutter test` (26 passed), and `flutter build web`. Also completed a Phases 8–10 `ponytail` + `impeccable` review/polish pass (`2684d4a` -> `be967a6` on `main`) extracting shared `effective_rules`, clamping onboarding estimate bounds, wrapping `PlanningPreferencesSheet` buttons cleanly, and guarding sheet `TextEditingController` lifecycles.

Affected:
supabase/migrations/20261205000001_offline_sync.sql, backend/app/{shared/sync.py,modules/{profile,tasks,scheduling,rescheduling,focus_sessions}/*}, backend/tests/{unit/test_sync.py,integration/test_offline_sync_api.py}, mobile/{pubspec.yaml,pubspec.lock,lib/{app/{session,workspace_shell}.dart,core/{networking/api_client,storage/offline_store*,sync/sync_controller}.dart,shared/widgets/offline_sync_banner.dart,features/{plan,tasks,profile,settings,today}/**},test/core/offline_sync_test.dart}, API_SPECIFICATION.md §31.3, database_schema.md §11.2, PROGRESS.md, Versions_Documentation/{README,v0.11.0-offline-sync}.md.

## 2026-12-05 — Backend Phase 12: Voice input (`feature/voice-input`)

Changed:
Migration `20261205000002_ai_voice_proposals.sql` adding `public.ai_interactions` (privacy-minimized metadata + budget ledger, owner-select RLS) and `public.ai_proposals` (`pending_confirmation -> applied | rejected | expired`, owner-all RLS, `updated_at` trigger). Implemented `backend/app/modules/ai/` (`providers/{base,groq,gemini,router}.py`, `prompts/voice.py`, `schemas/voice.py`, `models.py`, `service.py`, `router.py`), configured AI defaults/budgets in `core/config.py`, mounted `/api/v1/ai/voice/{transcribe,parse}` and `/api/v1/ai/proposals/{id}[/{confirm,reject}]`, and added `ai_interactions`/`ai_proposals` to `/account/export`. Flutter: added `record`, `RECORD_AUDIO`/`NSMicrophoneUsageDescription`, `RecordAudioRecorder` (PCM-16 in-memory WAV encoder) & `ApiVoiceRepository`, built `showVoiceDraftSheet` (`Idle → Listening → Processing → Preview → Confirm` + mic permission recovery + typing fallback), and wired S07 `"Voice draft"`.

Issue / Root Cause:
1. Initial FastAPI `confirm_proposal` handler used `Depends(ProposalConfirmIn)` instead of `Body(default_factory=ProposalConfirmIn)`, treating body fields as query parameters, and integration tests overrode `app.main.app` instead of the fresh `create_app()` instance inside the `api` fixture.
2. Calling `Notifier` state mutators inside the widget test before `ProviderScope` ran `build()` raised Riverpod uninitialized-notifier errors.

Resolution:
Switched `confirm_proposal` to `Body(default_factory=ProposalConfirmIn)`, overrode `api._transport.app.dependency_overrides` cleanly in integration tests, and seeded test state with a `_SeededOnboardingController` `Notifier` subclass. Verified with `ruff format --check` (144 files), `ruff check`, `mypy app` (113 source files, 0 issues), `KAIRON_TEST_ENV=real pytest -q tests` (109 passed incl. budget, prompt injection & RLS), `flutter analyze` (0 issues), `flutter test` (28 passed), and `flutter build web`.

Affected:
supabase/migrations/20261205000002_ai_voice_proposals.sql, backend/{pyproject.toml,uv.lock,app/{core/config.py,api/v1/router.py,modules/{ai/**,profile/service.py}},tests/{unit/test_ai_voice.py,integration/test_ai_voice_api.py}}, mobile/{pubspec.yaml,pubspec.lock,android/app/src/main/AndroidManifest.xml,ios/Runner/Info.plist,lib/features/{voice/**,onboarding/presentation/screens/roadmap_screen.dart},test/features/voice/voice_draft_flow_test.dart}, API_SPECIFICATION.md §100.1, database_schema.md §35.1, PROGRESS.md, Versions_Documentation/{README,v0.12.0-voice-input}.md.

## 2026-12-05 — Backend Phase 13: Timetable image / PDF import (`feature/timetable-import`)

Changed:
Migration `20261205000003_files_timetable_imports.sql` creating `public.files` (MIME allowlist, 10 MB size bound, 64-char `sha256`, owner RLS `(select auth.uid()) = user_id`, `(user_id, sha256)` index) and `public.timetable_imports` (`processing | review_required | confirmed | rejected | failed`, JSONB `events`/`errors`, owner RLS). Extended `core/config.py`, `AIProvider`/`GeminiProvider`/`ModelRouter` with `analyze_document(...)` for Gemini Vision timetable extraction, added `backend/app/modules/files/` (`PrivateStorageClient`, `SupabaseStorageClient`, magic/PNG-dimension/PDF-active-content/`<= 25` page/`<= 10 MB` validator, opaque `{user_id}/{uuid4()}{ext}` keys, SHA-256 dedupe, `POST /files/upload-url`, `GET /files/{id}/signed-url`), built `backend/app/modules/timetable_import/` (`POST /timetable/import`, `POST /timetable/import-file`, `GET /timetable/imports/{id}`, idempotent `POST /confirm` creating fixed recurring `calendar_events` with `source="import"` and single end-of-batch rescheduling trigger, `POST /reject`), wired `timetable.extract` in `workers/runner.py` and `/account/export` in `profile/service.py`. Flutter: added `file_picker: ^13.4.1`, `TimetableFilePicker`, `ApiTimetableImportRepository`, `showTimetableImportSheet`, and wired S05 `"Import timetable (PDF / image)"`.

Issue / Root Cause:
1. `file_picker 13.4.1` (`file_picker_platform_interface 4.3.0`) removed `withData` on `FilePicker.pickFiles` and reads bytes via `await file.readAsBytes()`.
2. Wrapping `CheckboxListTile` directly in a `Container` with a `BoxDecoration(color: ...)` triggered Flutter's Material ancestor assertion (`ListTile background color or ink splashes may be invisible`).

Resolution:
Updated `DeviceTimetableFilePicker` to call `await file.readAsBytes()` without `withData`, and replaced the colored `Container` in `TimetableImportSheet` with `Material(color: ..., borderRadius: AppRadii.md, clipBehavior: Clip.antiAlias, child: CheckboxListTile(...))`. Verified with `uv run ruff format --check app tests` (155 files), `ruff check`, `mypy app` (122 source files, 0 issues), `KAIRON_TEST_ENV=real pytest -q tests` (111 passed incl. live dedupe/conflicts/confirm/RLS), `flutter analyze` (0 issues), `flutter test` (29 passed incl. `timetable_import_flow_test.dart` at `360dp @ 1.3x`), and `flutter build web --dart-define-from-file=env/dev.json`.

Affected:
supabase/migrations/20261205000003_files_timetable_imports.sql, backend/app/{core/config.py,api/v1/router.py,workers/runner.py,modules/{ai/providers/**,files/**,timetable_import/**,profile/service.py}}, backend/tests/{unit/test_timetable_import.py,integration/{test_ai_voice_api.py,test_timetable_import_api.py}}, mobile/{pubspec.yaml,pubspec.lock,lib/features/{onboarding/presentation/screens/timetable_screen.dart,schedule/**},test/features/schedule/timetable_import_flow_test.dart}, API_SPECIFICATION.md §106.1, database_schema.md §71.1, PROGRESS.md, HANDOFF.md, Versions_Documentation/{README,v0.13.0-timetable-import}.md.

## 2026-12-05 — Backend Phase 14: AI roadmap extraction & planning assistant (`feature/roadmap-ai`)

Changed:
Migration `20261205000004_roadmap_ai_proposals.sql` extending `ai_proposals.proposal_type` check constraint cleanly (`'roadmap'`, `'reschedule'`). Added `POST /api/v1/files` (reusing Phase 13 validation/storage pipeline), `backend/app/modules/ai/{prompts/roadmap.py,schemas/roadmap.py,roadmap_service.py}`, `POST /api/v1/ai/extract-roadmap` (`202` queued `roadmap.extract` job in `workers/runner.py` supporting S07 text, `http(s)` links, and Phase 13 files, validating DAGs via `roadmaps/domain`, deduplicating steps & resources, and persisting `ai_proposals`), and `POST /api/v1/ai/assistant` (`<untrusted_message>` prompt isolation + authoritative `rescheduling_service` confirm path). Flutter: added `GoalsRepository.updateRoadmap`, `ApiRoadmapAiRepository`, `showRoadmapProposalSheet` (`Input -> Extracting -> Proposal Review -> Apply/Discard`), and wired S07 `"AI arranges into stages"` & `"Import existing roadmap"`.

Issue / Root Cause:
1. Initial `confirm_reschedule_proposal` passed `reason="ai_assistant"` to `rescheduling_service.reschedule`, violating `schedule_runs.reason` DB check constraint (`20261204000007_scheduler_v1.sql`) and causing a `409` IntegrityError.
2. `RoadmapProposalSheet` initially referenced non-existent `AppTypography.titleMd` / `AppColors.warningSubtle` tokens and lacked `updateRoadmap` on `FixtureGoalsRepository`.

Resolution:
Passed `reason="manual"` for user-confirmed assistant reschedule actions to satisfy `schedule_runs_reason_check`, mapped `RoadmapProposalSheet` to `AppTypography.headlineSm` & `AppColors.accentSubtle`, and implemented `updateRoadmap` on `GoalsRepository` + `FixtureGoalsRepository`. Verified with `uv run ruff format --check app tests` (160 files), `ruff check`, `mypy app` (125 source files, 0 issues), `KAIRON_TEST_ENV=real pytest -q tests` (115 passed incl. DAG cycle, injection, dedupe, RLS & budget checks), `flutter analyze` (0 issues), `flutter test` (30 passed incl. `roadmap_ai_flow_test.dart` at `360dp @ 1.3x`), and `flutter build web --dart-define-from-file=env/dev.json`.

Affected:
supabase/migrations/20261205000004_roadmap_ai_proposals.sql, backend/app/{workers/runner.py,modules/{files/{router,service}.py,ai/{router,service,roadmap_service}.py,ai/{prompts,schemas}/roadmap.py,ai/schemas/voice.py}}, backend/tests/{unit/test_ai_roadmap.py,integration/test_ai_roadmap_api.py}, mobile/{lib/features/{goals/data/goals_repository.dart,onboarding/presentation/screens/roadmap_screen.dart,roadmaps/**},test/{support/fixture_goals.dart,features/roadmaps/roadmap_ai_flow_test.dart}}, API_SPECIFICATION.md §§95.1,98.1, database_schema.md §35.1, PROGRESS.md, HANDOFF.md, Versions_Documentation/{README,v0.14.0-roadmap-ai}.md.

## 2026-12-05 — Backend Phase 15: Google Calendar integration (`feature/google-calendar`)

Changed:
Migration `20261205000005_integrations.sql` adding `public.integrations`, `public.integration_tokens` (Fernet-encrypted tokens with RLS enabled & zero Data API client policies), and `public.calendar_export_mappings`. Implemented `backend/app/modules/integrations/` (`models.py`, `schemas.py`, `security.py`, `service.py`, `router.py`, `providers/google_calendar/adapter.py`), optional `google_oauth_*` settings in `core/config.py`, `calendar.sync` handler in `workers/runner.py`, mounted `integrations_router`, and exported non-secret integration metadata in `/account/export`. Flutter: added `integrations_repository.dart`, `GoogleCalendarSheet` in `settings/presentation/widgets/`, wired `integrationsProvider` into `SettingsScreen` (replacing the Google Calendar `shortcut:`) and `endSession`, and added `google_calendar_integration_test.dart`.

Issue / Root Cause:
1. Initial `GoogleSync` failure paths inside request-scoped `get_session()` would roll back persisted `error` / `reauthorization_required` states on `integrations` when raising an exception, and Google multi-day events can exceed `calendar_events` `24 hours` DB check constraint.
2. Live Supabase Auth HTTPS (`*.supabase.co:443`) began throwing `ConnectionResetError: [WinError 10054]` (`httpcore.ConnectError`) during integration user fixture setup on this network, preventing live Auth integration execution even though Postgres pooler (`6543`) remained reachable.

Resolution:
Committed `integrations` error/reauth states explicitly before returning error/409 in `sync_google_calendar`, clamped normalized Google events to `<= 24h`, verified live Postgres migration + RLS (`PG_RLS_VERIFIED_OK`), added `httpx.MockTransport` adapter HTTP tests (`89` backend unit tests passing, `mypy` `0` issues across `131` files, `ruff` clean), and verified `31` Flutter tests + `flutter build web`. Live Auth HTTPS integration test `test_google_calendar_api.py` remains flagged to re-run once `*.supabase.co:443` connectivity clears.

Affected:
supabase/migrations/20261205000005_integrations.sql, backend/app/{core/config.py,api/v1/router.py,workers/runner.py,modules/{profile/service.py,integrations/**}}, backend/tests/{unit/test_google_calendar_integration.py,integration/test_google_calendar_api.py}, mobile/{lib/{app/session.dart,features/settings/{data/integrations_repository.dart,presentation/{screens/settings_screen.dart,widgets/google_calendar_sheet.dart}}},test/{support/fakes.dart,features/settings/{planning_preferences_test.dart,google_calendar_integration_test.dart}}}, API_SPECIFICATION.md §111.1, database_schema.md §32.1, PROGRESS.md, HANDOFF.md, Versions_Documentation/{README,v0.15.0-google-calendar}.md.

## 2026-12-05 — Phase 15 live test fix (`fix/google-calendar-live-test`)

Changed:
`test_google_calendar_api.py` used routes and params that don't exist (`/calendar-events`, `GET /schedule` without a window, `blocks` key). Now uses `/calendar/events`, a 14-day `start`/`end` window and `items`. The live test passes; the earlier `WinError 10054` was the network, not the code.

## 2026-12-05 — Backend Phase 16: GitHub activity evidence (`feature/github`)

Changed:
Migration `20261205000006_github.sql` extends `activity_records` (`provider`, `external_id`, `occurred_at`, `github_commit`, partial unique dedupe index) and adds `github_repo_links`. Provider error types moved to `integrations/providers/errors.py` (shared by every adapter). New `GitHubPort`/`HttpxGitHubAdapter` (`read:user`, PKCE), `github_service.py`, `/integrations/github/*`, `github.sync` job. Flutter: Settings → GitHub sheet, shared `IntegrationStatusCard`, live S19 chip.

Decisions:
- Commits reuse `activity_records` instead of a new table: they are activity evidence like session events, and the unique `(user_id, provider, external_id)` index makes re-syncs harmless (`on conflict do nothing`).
- Scope `read:user` only (public repos). Private repos would need `repo`, which grants write access — not worth it for evidence.
- Sync is a job (`POST /sync` → 202 + job id) so n8n (Phase 17) can enqueue the same thing. One pending job per user.
- A repo linked to several goals counts for the first-linked goal only, so a commit is never double-counted.
- Disconnect deletes the token and links but keeps past commit evidence (it is the user's history; account deletion still cascades).

Affected:
supabase/migrations/20261205000006_github.sql, backend/app/{core/config.py,workers/runner.py,modules/{progress/models.py,profile/service.py,integrations/{models,schemas,router,service,github_service}.py,integrations/providers/{errors.py,github/adapter.py,google_calendar/adapter.py}}}, backend/.env.example, backend/tests/{unit/test_github_adapter.py,integration/test_github_api.py,integration/test_google_calendar_api.py}, mobile/lib/features/{settings/{data/integrations_repository.dart,presentation/{screens/settings_screen.dart,widgets/{github_sheet,integration_status_card,google_calendar_sheet}.dart}},focus_session/presentation/screens/session_summary_screen.dart}, mobile/test/{support/fakes.dart,features/{settings/github_integration_test.dart,tasks/tasks_focus_flow_test.dart}}, API_SPECIFICATION.md §112.1, database_schema.md §30.1, PROGRESS.md, HANDOFF.md, Versions_Documentation/{README,v0.16.0-github}.md.

## 2026-12-05 — Backend Phase 17: n8n automation (`feature/n8n`)

Changed:
New `app/modules/automation/` with `POST /internal/triggers/{github-sync,calendar-sync,weekly-review}` (bearer `INTERNAL_API_TOKEN`, rate category `internal`, hidden from OpenAPI). Workflows in `workflows/n8n/`. Removed a duplicate GitHub block I had added to `.env.example` in Phase 16.

Decisions:
- One generic trigger route instead of one route per workflow: n8n only says *when*; the triggers map to job types the app already runs. Weekly review = `schedule.reschedule` (reason `system`), so no new business logic.
- Idempotency comes from the existing `jobs (user_id, idempotency_key)` unique key: `n8n:<trigger>:<run_key>`, with `run_key` = the hour or ISO week. Duplicate n8n executions are no-ops; concurrent duplicates can't 409 because the insert uses `on conflict do nothing`.
- Route answers 404 when no token is configured, so an unconfigured deployment exposes nothing.

Affected:
backend/app/{core/config.py,api/v1/router.py,modules/automation/**}, backend/.env.example, backend/tests/{unit/test_internal_auth.py,integration/test_internal_triggers_api.py}, workflows/n8n/**, API_SPECIFICATION.md §112.2, PROGRESS.md, HANDOFF.md, Versions_Documentation/{README,v0.17.0-n8n}.md.

## 2026-12-05 — Backend Phase 18: Notion import (`feature/notion`)

Changed:
Migration `20261205000007_notion.sql` (`integration_imports`). `providers/notion/adapter.py`, `notion_service.py`, `/integrations/notion/*`, `notion.import` job, Settings → Notion sheet. `tasks.create_task` gained `replan=False` for bulk callers.

Issue / Root Cause:
The live test caught that database rows were imported as resources: rows are Notion *pages*, and `_upsert` picked the target from the item's kind. The target now follows what the user selected (page → resource, database → its rows as tasks).

Decisions:
- One mapping table (`integration_imports`) instead of `external_id` columns on `resources` and `tasks`: imports stay copies the user fully owns, and the dedupe key lives in one place.
- Only titles (plus a row's first date as deadline) are imported. Page bodies would need block parsing and sanitizing for little planning value.
- Re-import refreshes the title in place, recreates a copy the user deleted (they explicitly picked it again), and replans once at the end instead of per row.

Affected:
supabase/migrations/20261205000007_notion.sql, backend/app/{core/config.py,workers/runner.py,modules/{tasks/service.py,profile/service.py,integrations/{models,schemas,router,notion_service}.py,integrations/providers/notion/adapter.py}}, backend/tests/{unit/test_notion_adapter.py,integration/test_notion_api.py}, mobile/lib/features/settings/{data/integrations_repository.dart,presentation/{screens/settings_screen.dart,widgets/notion_sheet.dart}}, mobile/test/{support/fakes.dart,features/settings/notion_integration_test.dart}, API_SPECIFICATION.md §113.1, database_schema.md §32.2, PROGRESS.md, HANDOFF.md, Versions_Documentation/{README,v0.18.0-notion}.md.

## 2026-12-05 — Backend Phase 19: YouTube resources (`feature/youtube`)

Changed:
Migration `20261205000008_youtube.sql` (`youtube_cache`). `providers/youtube/adapter.py`, `youtube_service.py`, `/integrations/youtube/*`, YouTube status in `GET /integrations`. Flutter "Find on YouTube" sheet in `features/resources/presentation/`, opened from Settings and goal detail.

Issue / Root Cause:
The live test caught that a cached "missing" marker for a deleted video never persisted: it was written in the request transaction and the 404 rolled it back. Cache writes now use their own short transaction.

Decisions:
- SSRF guard = never fetch user URLs. A strict parser extracts a validated id from a short host allow-list; only googleapis.com is called.
- One shared cache (not per user): the data is public and the quota is the server's. Stale data is served during outages or quota exhaustion.
- Save is create-or-get by video/playlist id (`metadata.youtube.id`), so different URL forms of the same video don't duplicate. Progress is never set.

Affected:
supabase/migrations/20261205000008_youtube.sql, backend/app/{core/config.py,modules/integrations/{models,schemas,router,service,youtube_service}.py,modules/integrations/providers/youtube/adapter.py}, backend/tests/{unit/test_youtube_adapter.py,integration/test_youtube_api.py}, mobile/lib/features/{resources/presentation/youtube_sheet.dart,settings/{data/integrations_repository.dart,presentation/screens/settings_screen.dart},goals/presentation/screens/goal_detail_screen.dart}, mobile/test/{support/fakes.dart,features/settings/youtube_search_test.dart}, API_SPECIFICATION.md §114.1, database_schema.md §32.3, PROGRESS.md, HANDOFF.md, Versions_Documentation/{README,v0.19.0-youtube}.md.

## 2026-12-05 — Backend Phase 20: Notifications (`feature/notifications`)

Changed:
Migration `20261205000009_notifications.sql` (`notifications`, `notification_preferences`, Realtime). `app/modules/notifications/` (outbox `notify()`, feed, read/dismiss/read-all, preferences). Producers in `rescheduling/service.py` (`system` replans, and Google sync replans via `notify_user=True`) and the GitHub/Notion/Google reauth paths. Flutter `features/notifications/` (repository, Realtime, local reminders, bell, feed and preference sheets); Settings row wired; `main.dart` enables device features.

Issue / Root Cause:
- Manual calendar edits share the `calendar_changed` reason with Google sync, so notifying on the reason alone would notify users about their own edits. Replans now notify only for `system` or when the caller passes `notify_user=True`.
- `flutter_local_notifications` 23 compiles against Android SDK 37 ("Failed to find target android-37" with AGP 9.0.1); pinned to ^21 (SDK 36).

Decisions:
- Outbox = insert in the producer's transaction, so a notice exists only if the change committed. No push (B7): Realtime while open, local reminders otherwise.
- Clients can only read notifications; all writes go through the API.
- Quiet hours delay visibility (`visible_at`) rather than dropping notices.
- Notifications UI is a sheet from the bell, matching the existing sheet pattern, instead of a new route.

Affected:
supabase/migrations/20261205000009_notifications.sql, backend/app/{api/v1/router.py,modules/{notifications/*,rescheduling/service.py,profile/service.py,integrations/{service,github_service,notion_service}.py}}, backend/tests/{unit/test_notification_rules.py,integration/test_notifications_api.py}, mobile/{pubspec.yaml,pubspec.lock,android/app/{build.gradle.kts,src/main/AndroidManifest.xml},lib/{main.dart,app/workspace_shell.dart,features/notifications/*,features/settings/presentation/screens/settings_screen.dart}}, mobile/test/{support/fakes.dart,features/notifications/notifications_test.dart,+8 shell tests (fake override)}, API_SPECIFICATION.md §114.2, database_schema.md §32.4, PROGRESS.md, HANDOFF.md, Versions_Documentation/{README,v0.20.0-notifications}.md.

## 2026-12-05 — Backend Phase 21: Adaptive personalization (`feature/personalization`)

Changed:
Migration `20261205000010_personalization.sql` (`personalization_profiles`, `personalization_proposals` with owner RLS). New `app/modules/personalization/` (`domain.py` pure engine + `service.py` + `router.py`), `/personalization*` endpoints, soft bounded scheduler window bias (`scheduling/engine/types.py`, `allocator.py`, `service.py`), export support in `profile/service.py`. Flutter `features/personalization/` + Settings → Adaptive personalization sheet (`personalization_sheet.dart`), cache clear in `session.dart`.

Decisions:
- Pure signal engine enforces `MIN_EVIDENCE_SESSIONS = 5`, excludes abnormal `<5m` or `>240m` completed sessions, weights <=28d at 2x vs 29..90d at 1x, and never stores raw private titles in signals.
- Soft scheduler bonus (`personalization_slot_bonus`) is capped at `+18` (vs priority `+300` and deadlines `+500..+1000`) and turns off immediately when `enabled = false`.
- Proposals require explicit `accept` before patching `profile.preferences` (never silently rewrites settings).

Affected:
supabase/migrations/20261205000010_personalization.sql, backend/app/{api/v1/router.py,modules/{personalization/*,scheduling/{service.py,engine/{types,allocator}.py},profile/service.py}}, backend/tests/{unit/test_personalization.py,integration/test_personalization_api.py}, mobile/{lib/{app/session.dart,features/{personalization/*,settings/presentation/screens/settings_screen.dart}},test/{support/fakes.dart,features/personalization/personalization_test.dart}}, API_SPECIFICATION.md §114.3, database_schema.md §32.5, PROGRESS.md, Versions_Documentation/{README,v0.21.0-personalization}.md.

## 2026-12-05 — Backend Phase 22: Analytics & Dashboard (`feature/analytics`)

Changed:
Migration `20261205000011_analytics.sql` (`daily_analytics_snapshots` keyed by `(user_id, metric_date)` with owner RLS). New `app/modules/analytics/` (`domain.py` local-date bucketing + trend math, `service.py` bounded snapshot aggregator + `get_dashboard` / `get_overview`, `router.py`), worker `analytics.aggregate` job (`workers/runner.py`), `/account/export` integration. Flutter `features/analytics/` + Settings → Progress & analytics sheet (`analytics_sheet.dart`) + `session.dart` invalidation.

Decisions:
- Pre-aggregate daily planned/actual/available minutes and session counts into `daily_analytics_snapshots` with 5-minute freshness fallback and worker job support instead of recomputing full history per request.
- Bucket dates in the user's configured IANA timezone (`local_date`) and return `None` for trend percentage when previous baseline is zero (`doc 17 §21`).
- Keep `GET /progress/summary` contract untouched while serving rich snapshots via `GET /dashboard` and `GET /analytics/overview`.

Affected:
supabase/migrations/20261205000011_analytics.sql, backend/app/{api/v1/router.py,workers/runner.py,modules/{analytics/*,profile/service.py}}, backend/tests/{unit/test_analytics.py,integration/test_analytics_api.py}, mobile/{lib/{app/session.dart,features/{analytics/*,settings/presentation/screens/settings_screen.dart}},test/{support/fakes.dart,features/analytics/analytics_test.dart,features/settings/google_calendar_integration_test.dart}}, API_SPECIFICATION.md §114.4, database_schema.md §32.6, PROGRESS.md, Versions_Documentation/{README,v0.22.0-analytics}.md.

## 2026-12-05 — Backend Phase 23: Caching & Performance (`feature/performance`)

Changed:
Migration `20261205000012_performance_indexes.sql` adds 4 missing composite/partial indexes (`focus_sessions_user_active_idx`, `progress_records_user_recorded_idx`, `roadmap_items_user_roadmap_idx`, `schedule_blocks_user_active_window_idx`). Added bounded `UserScopedCache` (`backend/app/core/cache.py`) on `analytics.get_overview` with write invalidation (`record_progress`, `aggregate_snapshots`, `update_profile`, `delete_account`). Removed N+1 queries in `onboarding/service.py` (`_ensure_starter_tasks`) and added bulk `GET /api/v1/roadmaps/items` wired into `ApiGoalsRepository.fetchGoals`.

Decisions:
- Only cache immutable Pydantic DTOs (never SQLAlchemy ORM instances) under strict `(user_id, namespace, key)` keys so cache entries can never detach or leak across users.
- Register `/roadmaps/items` before `/roadmaps/{roadmap_id}` so UUID path matching never shadows the bulk endpoint.

Affected:
supabase/migrations/20261205000012_performance_indexes.sql, backend/app/{core/cache.py,modules/{analytics/service.py,onboarding/service.py,profile/service.py,progress/service.py,roadmaps/{router,service}.py}}, backend/tests/{unit/test_performance.py,integration/test_performance_api.py}, mobile/lib/features/goals/data/goals_repository.dart, API_SPECIFICATION.md §114.5, database_schema.md §32.7, PROGRESS.md, Versions_Documentation/{README,v0.23.0-performance}.md.

## 2026-12-05 — Backend Phase 24: Production Security Hardening (`feature/security-hardening`)

Changed:
Migration `20261205000013_security_hardening.sql` (`oauth_consumed_states`). Replaced process-local OAuth replay guard on Google/GitHub/Notion callbacks with atomic Postgres `consume_oauth_state`, added per-IP rate limiting on OAuth callback routes, added private Storage object cleanup in `profile/service.py` `delete_account` + `files/storage.py`. Hardened Flutter `ApiClient` against concurrent `401` refresh races and non-string field errors, bounded job/import polling loops, and fixed modal sheet `TextEditingController` disposal via `SheetTextControllerScope` (`kairon_sheet.dart`).

Decisions:
- Disposing modal sheet controllers inside a `StatefulWidget` wrapper (`SheetTextControllerScope`) rather than `.whenComplete(...)` avoids use-after-dispose crashes during modal exit animations (`tasks_focus_flow_test.dart`).
- Added automated cross-endpoint security suite (`backend/tests/security/test_security_audit.py`) and Flutter client refresh race tests (`security_hardening_test.dart`); verified `uvx pip-audit` reports zero known CVEs.

Affected:
supabase/migrations/20261205000013_security_hardening.sql, backend/app/modules/{integrations/{security,service,github_service,notion_service,router}.py,files/storage.py,profile/service.py}, backend/tests/security/test_security_audit.py, mobile/lib/{core/networking/api_client.dart,shared/widgets/kairon_sheet.dart,features/{plan/data/plan_repository,schedule/data/timetable_import_repository,roadmaps/data/roadmap_ai_repository,focus_session/presentation/screens/session_summary_screen,goals/presentation/screens/{goals,step_detail}_screen,tasks/presentation/screens/task_detail_screen}.dart}, mobile/test/features/auth/security_hardening_test.dart, API_SPECIFICATION.md §114.6, database_schema.md §32.8, PROGRESS.md, Versions_Documentation/{README,v0.24.0-security-hardening}.md.

## 2026-12-05 — Backend Phase 25: Observability (`feature/observability`)

Changed:
Added `job_id` log correlation (`core/context.py`, `core/logging.py`), centralized metrics & PII-scrubbing telemetry (`core/telemetry.py`), optional `SENTRY_DSN` setup in API/worker/Flutter (`core/config.py`, `main.py`, `workers/runner.py`, `mobile/lib/core/telemetry/app_telemetry.dart`), scheduler & AI provider latency/failure tracking, internal-only `GET /api/v1/internal/metrics`, and 8s `/ready` cold-connect tolerance (`health.py`).

Decisions:
- Keep Sentry optional at runtime (`SENTRY_DSN` blank = zero external SDK calls; non-blank enables PII-redacted hooks) so local/offline builds never fail or bloat.
- Expose metrics strictly under `/internal/metrics` gated by `INTERNAL_API_TOKEN` (404 when unconfigured, 401 when bad) instead of a public stats endpoint.

Affected:
backend/app/{core/{config,context,logging,middleware,telemetry}.py,main.py,api/v1/health.py,workers/runner.py,modules/{automation/router.py,scheduling/service.py,ai/providers/router.py}}, backend/tests/unit/test_observability.py, mobile/{lib/{main.dart,core/{config/env.dart,telemetry/app_telemetry.dart}},test/core/observability_test.dart}, API_SPECIFICATION.md §114.7, PROGRESS.md, HANDOFF.md, Versions_Documentation/{README,v0.25.0-observability}.md.

## 2026-12-05 — Pre-Phase-26 handoff & status synchronization (`docs/pre-phase-26-handoff`)

Changed:
Synchronized `HANDOFF.md`, `PROGRESS.md`, and `context.md` ahead of Phases 26–29 so verification counts (`184` backend unit+security tests, `164` mypy files, `6` live `test_profile_api.py` tests, `53` Flutter tests), active backend modules (`1..25`), migrations (`20261203000001..20261205000013`), Flutter feature modules, and next-step status (`Phase 26`) match the code on `main`. Note: `planning.md` defines Phases 1–29 (no Phase 30).

Affected:
Kairon_Documentation/Developement_Documentation/{HANDOFF,PROGRESS}.md, context.md.

## 2026-12-05 — Backend Phase 26: Background job scaling (`feature/job-scaling`)

Changed:
Migration `20261205000014_job_scaling.sql` (`jobs.{pool,lease_expires_at,heartbeat_at}` + `jobs_claim_pool_idx`, `jobs_lease_expiry_idx`, `jobs_dead_created_idx`). Added pool routing & permanent-failure classification (`jobs/domain.py`), per-pool queue backpressure (`503 QUEUE_OVERLOADED` bypassing idempotent replays), lease acquisition/heartbeat/recovery & dead-letter operator helpers (`jobs/service.py`), `--pool`/`--concurrency` worker pools with per-provider semaphores (`workers/runner.py`), `automation/router.py` `/internal/jobs/{stats,dead,{id}/requeue}`, and `test_job_scaling.py`.

Decisions:
- Keep Postgres `FOR UPDATE SKIP LOCKED` as the single durable queue (decision B4) with partial pool index `(pool, run_after, created_at)` instead of adding Redis.
- Check idempotency key before queue depth backpressure so client/webhook retries under load still deduplicate cleanly instead of failing.

Affected:
supabase/migrations/20261205000014_job_scaling.sql, backend/app/{core/{config,telemetry}.py,modules/{jobs/{domain,models,schemas,service}.py,automation/{router,service}.py,timetable_import/service.py},workers/runner.py}, backend/tests/unit/test_job_scaling.py, API_SPECIFICATION.md §114.8, database_schema.md §32.9, PROGRESS.md, Versions_Documentation/{README,v0.26.0-job-scaling}.md.

## 2026-12-05 — Backend Phase 27: Full integration gate (`feature/integration-gate` → `test` → `dev`)

Changed:
Added GitHub Actions CI workflow (`.github/workflows/ci.yml`), live OpenAPI & route auth/envelope contract test (`backend/tests/contract/test_openapi_contract.py`), critical planning-loop E2E + 500-task synthetic benchmark (`backend/tests/e2e/test_critical_flow.py`), and `SENTRY_DSN` in `mobile/env/example.json`. Verified `194` unit/security/contract/E2E tests, `uvx pip-audit` (0 vulnerabilities), and live cross-phase Supabase integration (`analytics`, `personalization`, `performance`, `rescheduling`).

Affected:
.github/workflows/ci.yml, backend/tests/{contract/test_openapi_contract.py,e2e/test_critical_flow.py}, mobile/env/example.json, PROGRESS.md, Versions_Documentation/{README,v0.27.0-integration}.md, context.md.

## 2026-12-05 — Mobile Phase 28: UI polish, a11y & dev validation gate (`feature/dev-validation` → `test` → `dev`)

Changed:
Added Retry buttons on error states, `IntrinsicHeight` metric tile alignment, `ConstrainedBox` day bars, and `Flexible` signal metadata in `analytics_sheet.dart` and `personalization_sheet.dart`; removed obsolete N+1 comment in `goals_repository.dart`. Added `mobile/test/features/settings/phase28_validation_test.dart` checking `360dp`/`412dp @ 1.3x` text scale, `disableAnimations: true`, active semantics, and Retry recovery (`flutter analyze` clean, `55` Flutter tests passing).

Affected:
mobile/lib/features/{analytics/presentation/analytics_sheet.dart,personalization/presentation/personalization_sheet.dart,goals/data/goals_repository.dart}, mobile/test/features/settings/phase28_validation_test.dart, PROGRESS.md, Versions_Documentation/{README,v0.28.0-validation}.md, context.md.

## 2026-12-05 — Production Release Phase 29 (`feature/release-v0.1.0` → `test` → `dev` → `main`, tag `v0.1.0`)

Changed:
Added deployment smoke verification CLI (`backend/scripts/smoke_check.py`) + unit suite (`backend/tests/unit/test_smoke_check.py`), documented `--pool` worker & smoke commands in `backend/README.md`, verified live `smoke_check.py` against `uvicorn` + Supabase (`health`, `ready`, `auth_guard`), verified `196` backend unit/security/contract/E2E tests, `55` Flutter tests, and `flutter build web --release`. Synchronized `HANDOFF.md`, `PROGRESS.md`, `Versions_Documentation/README.md`, `v0.29.0-production-release.md`, and tagged `v0.1.0` on `main`. Note: Android `flutter build apk --release` blocked locally only by missing `NDK 28.2.13676358` in `D:\Android\Sdk`.

Affected:
backend/{README.md,scripts/smoke_check.py,tests/unit/test_smoke_check.py}, Kairon_Documentation/{Developement_Documentation/{HANDOFF,PROGRESS}.md,Versions_Documentation/{README,v0.29.0-production-release}.md}, context.md.

## 2026-12-07 — QA & testing pass (`fix/qa-ai-models-and-env` → `test` → `dev` → `main`)

Changed:
Updated retired default AI model ids in `backend/app/core/config.py` (`ai_fast_model` → `openai/gpt-oss-120b`, `ai_gemini_model` → `gemini-3.5-flash`) and logged upstream 4xx bodies in `ai/providers/base.py`. Committed the previous session's Phase 7–15 audit tests (`backend/tests/unit/test_audit_phases_7_15.py`, `mobile/test/audit/`, `mobile/integration_test/phases_7_to_15_e2e_test.dart`).

Issue:
Five screenshots (Voice draft "transcription/parsing is not configured", Google Calendar, YouTube, Notion "not configured on this server").

Resolution:
- `backend/.env` used names the backend never reads (`GROQ`, `GEMINI`, `YOUTUBE_ANALYTICS_API`, `CLIENT_ID`, `CLIENT_SECRET`); correctly named copies + `GOOGLE_OAUTH_REDIRECT_URI` were appended locally (not committed).
- With keys loaded, live calls showed Groq `llama-3.3-70b-versatile` and Gemini `gemini-2.5-flash` are retired (404) — voice parsing and timetable vision were broken for every user. Fixed via the model defaults above; verified live (Whisper, parse, vision).
- Still blocked on credentials, not code: YouTube key `403 PERMISSION_DENIED` (enable YouTube Data API v3), Notion `NOTION_API` is an internal token (OAuth needs the public-integration secret), no GitHub OAuth app. See HANDOFF §8.

Affected:
backend/app/{core/config.py,modules/ai/providers/base.py}, backend/tests/unit/test_audit_phases_7_15.py, mobile/{test/audit/,integration_test/phases_7_to_15_e2e_test.dart,pubspec.lock}, .gitignore, Kairon_Documentation/Developement_Documentation/{HANDOFF,PROGRESS}.md, context.md.

## 2026-12-08 — QA pass 2: timetable formats, founding-user week, load, APK (`fix/qa-timetable-formats-scheduler` → `test` → `dev` → `main`)

Changed:
Excel/CSV timetable uploads (`ai/spreadsheet.py`, files sniffing, migration `20261207000015`), Gemini vision fallback chain + 120 s timeout + output-token floor, Retry-After aware retries, 16 h repeating-commitment guard, voice draft sheet `initState` fix, `/ready` 5 s cache, rate limits split by `WEB_CONCURRENCY`, httpx INFO logs silenced, release network security config, `MANUAL_TESTING.md`, `scripts/load_check.py`.

Issue:
Image timetables were read with wrong spans (2–8/12 classes) or timed out; Gemini 503s failed imports; the founding user's 17 h AM/PM-slip commitments left no time to plan; voice "Type instead" crashed on close; a `/ready` flood starved the DB pool; per-process rate limits multiplied with workers; the release APK could not reach a LAN API.

Resolution:
Spreadsheets bypass vision entirely (12/12 exact); vision retries other models; guard rejects >16 h repeating events; recorder created in `initState`; one cached DB probe; limit share = ceil(limit / workers); cleartext allowed only for emulator + dev LAN IP.

Affected:
backend/app/{api/v1/health.py,core/{config,logging,rate_limit}.py,modules/{ai,files,calendar,timetable_import}}, backend/scripts/load_check.py, backend/tests/{unit,integration}, supabase/migrations/20261207000015_spreadsheet_uploads.sql, mobile/{lib/features/{voice,schedule,onboarding},test,android}, MANUAL_TESTING.md


## 2026-12-08 — Release-readiness Phases 8–10: team bug reports, release signing, `v0.2.0` (`feat/phase6-7-oauth-integrations` → `main`)

Changed:
Quick add sheet (Today "+", Plan "Add"), Plan Month calendar, Edit profile (avatar add/change/remove via `/profile/avatar` + private `user-uploads`, name, email change by link), in-app Privacy policy/Terms, Export my data, Edit goal + archived goals, manual roadmap builder, `POST /schedule/catch-up` called on app open/resume, client `missed` block status, permanent release signing (`build.gradle.kts` + gitignored `key.properties`, keystore outside the repo), version `0.2.0+3`, `docs/RELEASE.md`, `docs/release-notes/v0.2.0.md`, GitHub release `v0.2.0`.

Issue:
"Build manually" and Plan "Add" showed "isn't available"; no month view; Settings Privacy & data rows were stubs; no edit profile; skipped sessions were never folded back into the week; missed sessions rendered as the NOW card and counted as planned; release APKs were signed with each machine's debug key.

Resolution:
Features above. Catch-up marks planned sessions that ended in the last 14 days as missed and replans once under the daily target. Release builds never fall back to the debug key. Release SHA-1 `BD:4D:7C:5A:…:99:0D` must be added as a second Android OAuth client by the teammate before Google sign-in works on `v0.2.0`.

Affected:
backend/app/modules/{profile,rescheduling}, backend/tests/integration/{test_profile_avatar_api,test_catch_up_api}.py, mobile/lib/{app,core/routing,features/{auth,goals,onboarding,plan,profile,settings,tasks,today}}, mobile/test, mobile/android/app/build.gradle.kts, mobile/pubspec.yaml, docs/{USER_JOURNEY_TEST_REPORT,RELEASE}.md, docs/release-notes/v0.2.0.md, Kairon_Deployment_Readiness_Checklist.md, HANDOFF.md

## 2026-12-11 — Weekly-target compensation, integration keys, iCal import, routine step, Timetable chart, speed (`feat/weekly-compensation` → `main`)

Changed:
Goals take `weekly_target_minutes` (migration `20261211000017`). The scheduler spreads each goal's remaining weekly minutes over the waking days left in the week; anything a day can't hold moves into the rest of the same week (weekends absorb it) and, only as a last resort, into up to `max_sleep_delay_minutes` (0/30/60) past bedtime. A missed session returns its time to the week; completed/partial work reduces it. A "weekly practice" task is kept topped up so the target never runs dry. New `POST /integrations/{notion|github|youtube}/token` (pasted key, checked with the provider, stored encrypted; empty Notion body = shared demo workspace from `NOTION_API_TOKEN`) and `POST /integrations/google-calendar/ical` (read-only import from Google's secret iCal address; later syncs via the existing `/sync`). Mobile: paste-key/iCal forms in Settings, bedtime extension, onboarding step 3 "Your daily rhythm" (routines + sleep), hours/week on goals, `/plan/timetable` Gantt chart (week/month, layer filters, sleep band, now line). Splash fetches the profile during a 0.9 s animation; Today/Plan/profile keep data for 3–5 min across tab switches.

Issue / Root Cause:
Missed days silently shrank the week; Notion/GitHub OAuth can't work with the team's credentials (`invalid_client`, no GitHub app) and Google OAuth is blocked in Testing mode; `backend/.env` stored AI/YouTube/OAuth keys under names the code doesn't read; `mobile/env/prod.json` was empty; the app re-fetched on every tab switch and waited for the splash animation before its first request. API latency on Render is ~200 ms per call, so the slowness was client-side.

Resolution:
Quotas computed in `scheduling.service.build_context` (per week the window touches, prorated for a partial week), placed first by `allocator._place_weekly_quotas`, cutoff scoring uses the waking day so 00:30 counts as the evening before. Keys and the iCal URL reuse `integration_tokens` (scopes marker `token`/`ical`; never revoked through our OAuth apps). iCal fetch only from `https://calendar.google.com/calendar/ical/….ics`, no redirects, 5 MB cap; RRULE/EXDATE/RECURRENCE-ID expanded with `python-dateutil`. Env aliases appended to `backend/.env`; `prod.json` filled for Render; `NOTION_API_TOKEN` added on Render (16 vars).

Affected:
supabase/migrations/20261211000017_goal_weekly_hours.sql, backend/app/modules/{goals,onboarding,profile,scheduling,integrations}, backend/app/core/config.py, backend/pyproject.toml, backend/tests/{unit/test_weekly_compensation,unit/test_ical_import,integration/test_weekly_compensation_api,integration/test_integration_tokens_api,integration/test_google_ical_api}.py, mobile/lib/{core/routing,core/utilities/cache_for.dart,shared/widgets/segmented_tabs.dart,features/{auth,goals,onboarding,plan,profile,schedule,settings}}, mobile/test, timetable_BSE-5B.png

## 2026-12-11 — Marketing website (`feat/website` → `main`, then follow-up fixes on `main`)

Changed:
- New standalone `website/` folder: Next.js 16.5 (App Router, TypeScript, `output: "export"` static site), GSAP 3 ScrollTrigger, Framer Motion 12, Lenis smooth scroll, `@gsap/react`, and three React Bits components copied from the official registry (`https://reactbits.dev/r/<Name>-TS-CSS.json`) into `src/components/reactbits/` (SplitText, ScrollReveal, Magnet). Fonts are the app's Hanken Grotesk TTFs (`mobile/assets/fonts`, OFL) loaded with `next/font/local`; logo `mobile/assets/logos/kairon_emblem.svg`, favicon/apple icon `mobile/assets/launcher/icon.png`.
- Live at **https://getkairon.vercel.app** (Vercel project `kairon`, team `akifnaveed12s-projects`). The Vercel-assigned alias `kairon-psi.vercel.app` also points at production.
- Page sections (all in `src/components/`): `Nav` (solid on scroll, Get the APK), `Hero` (two-line SplitText headline "Your time. / Planned intelligently.", Magnet download button, a phone with the real Today screen that rises tilted and straightens on scroll, two floating facts), `Story` (ScrollReveal statement + three "mess" scraps from the real BSE-5B week), `Chapters` (the signature: a sticky phone while six numbered chapters scroll; the active chapter swaps the real screenshot with a clip-path wipe, a terracotta rail fills with progress; on mobile the phone pins under the nav), `Loop` (dark Focus-mode band, PLAN → EXECUTE → OBSERVE → COMPARE → RECALCULATE line scrubbed by ScrollTrigger, "computed not guessed / AI only helps you get things in"), `Features` (ruled list of 8), `Demo` (phone-framed video, plays only while on screen, pause/play button), `Install` (APK button, size, Android 7.0+, Free, SHA-256 with copy button, 3 install steps, upgrade note, what's new in 0.3.0, release-notes and GitHub links), `Faq` (6 native `<details>`), `Closing` (CTA + footer).
- Content sources: screenshots captured from the v0.3.0 release build on `emulator-5554` with the demo account `kairon-demo-bse5b@example.com` (status-bar demo mode, clock 9:41), converted to 720 px WebP with sharp: `plan`, `timetable-week`, `today`, `replan` (missed session), `timetable-month`, `integrations`. Video `public/media/kairon-demo.mp4`: one unedited 100 s `adb shell screenrecord` take (720×1600, 3 Mbit/s, 5.8 MB): cold start → welcome → Continue with email → sign in → Today → Plan week/month/upcoming → Timetable chart → Planning preferences → Goals + goal detail → Settings/integrations.
- SEO: `metadata` (title, description, keywords from Firecrawl research of competing study-planner pages: "study planner app", "student planner Android", "adaptive study planner", "study schedule maker", "timetable planner", "reschedule missed study sessions", "weekly study plan", "self-study planner"), canonical, Open Graph + Twitter card (`public/og.png`, a 1200×630 capture of the hero), `SoftwareApplication` JSON-LD (free offer, version, download URL) and `FAQPage` JSON-LD, static `public/robots.txt`, `public/sitemap.xml`, `public/llms.txt`, semantic h1/h2/h3.
- `PRODUCT.md` at the repo root (product truth for design tooling: users, positioning, capabilities, evidence, principles) and `.impeccable/surfaces/website.md` (Persuade-mode brief + direction contract "phone as the spine", chosen by the user on the impeccable decision page). `.impeccable/` runtime folders are self-gitignored.

Issue / Root Cause:
- First demo video showed Google Search, not Kairon: the recording started while `com.google.android.googlequicksearchbox` was the resumed activity (an earlier stray tap had left it in front) and the frames were never checked.
- Hero phone was cut off and buttons showed through the header when scrolling: `.hero-stage` had a fixed `height: clamp(380px, 52vh, 560px)` under `.hero { overflow: clip }` while the phone is ~693 px tall, and the scrolled nav was 94 % opaque.
- `kairon.vercel.app` and `kairon-app.vercel.app` are owned by other Vercel accounts.
- `vercel link` auto-connected the GitHub repo with root directory `.`, so every push to `main` would trigger a failing Vercel build.
- Detector findings: inactive chapter text 2.1:1 contrast, icon tiles on the feature list, h2 font size on the ScrollReveal heading.

Resolution:
- Video re-recorded: `pm clear com.kairon.kairon` (local session only; data stays in Supabase), `pm grant … POST_NOTIFICATIONS`, emulator autofill temporarily set to `null` (restored to `com.google.android.gms/.autofill.service.AutofillService`) so the Google Password Manager prompt can't interrupt, foreground activity asserted before recording, every frame reviewed on a 24-frame contact sheet (rendered through headless Edge) before shipping. Copy now says "A minute and a half inside Kairon … on the Android emulator".
- `.hero` uses `overflow-x: clip`, `.hero-stage` sizes to the phone (`padding-bottom: 24px`), scrolled nav is solid `--canvas` with a soft shadow.
- Domain: third choice `getkairon.vercel.app`, added to project `kairon` (follows production).
- Git integration disconnected with `vercel git disconnect`; deploys are CLI-only from `website/`. `package.json` pins `engines.node` to `22.x`.
- Inactive chapters use `--muted` (#6B5B50, 6:1), feature icons sit in flow without tiles, ScrollReveal h2 carries the font size. Remaining detector notes are intentional (cream canvas = DESIGN.md palette; FAQ is a ruled list).
- Primary buttons use `#A85F33` (white text 4.8:1); the app accent `#C97B4A` stays for large/decorative marks.
- Claims limited to what is true: free, Android 7.0+, source public on GitHub (no LICENSE file, so never "open source"), no user counts, ratings or testimonials, no team credits.

Affected:
website/** (src/app/{layout.tsx,page.tsx,globals.css,icon.png,apple-icon.png,fonts/*}, src/components/{Nav,Hero,Story,Chapters,Loop,Features,Demo,Install,Faq,Closing,Phone,Icons,SmoothScroll}.tsx, src/components/reactbits/*, src/lib/site.ts, public/{screens/*.webp,media/kairon-demo.mp4,og.png,kairon-emblem.svg,robots.txt,sitemap.xml,llms.txt}, next.config.ts, package.json, README.md), PRODUCT.md, .impeccable/surfaces/website.md, Kairon_Documentation/Developement_Documentation/{HANDOFF,PROGRESS}.md

## 2026-12-11 — Website not updating on Vercel (fix on `main`)

Issue / Root Cause:
After the Vercel GitHub integration was reconnected, every push to `main` started a production build, but the project's Root Directory was still `.` (repo root, no `package.json` with `next`), so builds failed in 3–4 s with `NO_VERSION` ("No Next.js version detected") and Node defaulted to 26.x. The live site stayed on the last CLI deploy.

Resolution:
Project `kairon` patched with `vercel api /v9/projects/kairon -X PATCH -F rootDirectory=website -F nodeVersion=22.x` (Git Bash needs `MSYS_NO_PATHCONV=1`). Push-to-`main` deploys now build `website/`; HANDOFF §3.4/§8 updated (they described CLI-only deploys).

Affected:
Vercel project settings, Kairon_Documentation/Developement_Documentation/HANDOFF.md, context.md

## 2026-12-11 — User-feedback fixes, release v0.3.1 (Hamza Ali; `d677040`, `2692e11`, `8b5986a`, `ccdbcc7` on `main`)

Changed:
- Backend `app/api/public_pages.py`: public `GET /` (home) and `GET /privacy` HTML pages (not in OpenAPI) so the Google OAuth consent screen can be published (Google needs a home page and privacy policy on an authorised domain).
- AI vision (`ai/providers/router.py`, `base.py`, `gemini.py`, `core/config.py`): a timed-out model is not retried on the same model; per-model timeout `AI_VISION_TIMEOUT_SECONDS=60`, whole-chain budget `AI_VISION_BUDGET_SECONDS=150`; fallbacks `gemini-3.6-flash` → `gemini-3.1-flash-lite`.
- Jobs (`jobs/domain.py`, `workers/runner.py`): AI jobs that fail now fail fast with a readable message instead of being requeued for a worker that isn't deployed.
- Resources: new `POST /resources/import` (`resources/importer.py`, router, schemas): pasted text and bookmarks HTML import immediately; PDFs (links read directly, AI fallback) and images run as job `resources.import`; one batch insert; existing links are attached to the goal instead of duplicated.
- Mobile: `core/networking/job_poller.dart` (waits up to 4 min for server jobs), 2 min upload send timeout in `api_client.dart`; roadmap screen ("Add roadmap" never silently disabled, buttons always re-enable, re-saving updates rather than delete/re-create); `resource_import_sheet.dart` + `resource_import_repository.dart` (Import links or bookmarks); roadmap proposal sheet recovers from save errors.
- Release `v0.3.1` (build 5): `docs/release-notes/v0.3.1.md`, `docs/RELEASE.md` row, `mobile/pubspec.yaml` 0.3.1+5; website `site.ts`/`llms.txt` point at the new APK.

Issue / Root Cause:
v0.3.0 testers reported: timetable scan took 3–4 min (3 retries × 120 s on a slow model, then an 80–180 s fallback that misread spans); "Add roadmap" greyed out with no explanation and could stay disabled after a failed save; re-saving the roadmap deleted AI-generated stages; roadmap PDF import gave up at ~54 s; "Import links or bookmarks" was a stub.

Resolution:
As above. Scans now ~20–35 s. Tests: 252 backend (new `tests/unit/test_user_feedback_fixes.py`), 89 Flutter (new `test/features/user_feedback_fixes_test.dart`); ruff, mypy, `flutter analyze` clean. Device test not run.

Affected:
backend/app/{api/public_pages.py,main.py,core/config.py,modules/ai/providers/*,modules/jobs/domain.py,modules/resources/*,workers/runner.py}, backend/tests/unit/test_user_feedback_fixes.py, mobile/lib/{core/networking/*,features/resources/**,features/roadmaps/**,features/onboarding/**/roadmap_screen.dart,features/schedule/data/timetable_import_repository.dart}, mobile/test/**, docs/{RELEASE.md,release-notes/v0.3.1.md}, website/{src/lib/site.ts,public/llms.txt}

## 2026-12-12 — Update my plan + goals fix, release v0.3.2 (Hamza Ali; `a2eb10d`, `698d136` on `main`)

Changed:
- Goals: `goals_repository.dart` tolerates a roadmap with no steps; goal detail adds "Create / Replace roadmap with AI" (text, voice, PDF, image, link; replaces the old roadmap) and "Import links".
- Settings → **Update my plan**: Timetable (re-upload replaces previously imported classes), Daily routines & sleep, Goals & roadmaps, Rebuild my plan. Every schedule change refreshes Today, Plan and Goals.
- Commitments: `commitment_sheet.dart`/`commitment_row.dart` edit classes and routines in place; `calendar_repository.dart` gains update.
- Backend: `POST /timetable/import` accepts `replace=true`; `POST /timetable/imports/{id}/confirm` accepts `replace_previous: true` — old imported classes are deleted in the same transaction the new ones are saved (`timetable_import/service.py`, worker passes the flag). `calendar/service.py` lets imported timetable classes (`source="import"`, `external_id` `timetable:*`) be edited; Google events stay read-only. Both flags are opt-in, so sign-up is unchanged.
- Release `v0.3.2` (build 6): `docs/release-notes/v0.3.2.md`, `docs/RELEASE.md`, pubspec 0.3.2+6, website `site.ts`/`llms.txt` → v0.3.2 (63.6 MB, SHA-256 `b417c502…5e83`).

Issue / Root Cause:
A roadmap saved from a description alone during sign-up has no steps, and the goals list failed to parse it ("Couldn't load your goals"). Nothing set up during onboarding (timetable, routines, roadmaps) could be changed afterwards, and imported classes were read-only.

Resolution:
As above. Tests: 252 backend, timetable + calendar integration (`tests/integration/test_timetable_import_api.py`, replace cases), 95 Flutter (new `test/features/update_plan_test.dart`, fakes extended). Not tested on a device (emulator offline). Known limits: re-uploading the identical file reuses the earlier result; replacing a roadmap drops old steps and their progress. Website "What's new" (`Install.tsx`) still lists 0.3.0 items.

Affected:
backend/app/modules/{calendar/service.py,timetable_import/*}, backend/app/workers/runner.py, backend/tests/integration/test_timetable_import_api.py, mobile/lib/features/{goals/**,onboarding/**/{routine,timetable}_screen.dart,schedule/**,settings/**}, mobile/pubspec.yaml, mobile/test/**, docs/{RELEASE.md,release-notes/v0.3.2.md}, website/{src/lib/site.ts,public/llms.txt}

## 2026-12-12 — Timetable chart shows replanned sessions, release v0.3.3 (`7ff4013`, `25e0e9f`, merge `d89ef2e` on `main`)

Changed:
- `mobile/lib/features/plan/presentation/screens/timetable_chart_screen.dart`: `_visible` drops sessions with status `missed`, the same rule Plan and Today use (`DayPlan.sessions`); the unreachable "missed" bar style, icon and label were removed.
- New widget test in `mobile/test/features/plan/timetable_chart_test.dart`: a week with a missed session and its replanned copy draws only the new one and counts 1 session. It fails on the old code.
- Release `v0.3.3` (build 7): `mobile/pubspec.yaml` 0.3.3+7, `docs/release-notes/v0.3.3.md`, `docs/RELEASE.md` row, GitHub release https://github.com/AkifNaveed12/Kairon/releases/tag/v0.3.3 (`kairon-v0.3.3.apk`, 66.0 MB, SHA-256 `0c16def2b5fcdc30332c14631b31e83073584fbfc7aceb79562e013a08d116b2`, release key verified with `apksigner`).
- Website: `site.ts` `RELEASE`, `public/llms.txt`, `public/sitemap.xml` lastmod → v0.3.3; `Install.tsx` "What's new" now lists the 0.3.x changes (it still described 0.3.0).

Issue / Root Cause:
Users saw "Plan updated" after changing a routine or task, but the Gantt chart (Plan → Timetable) still showed the session at its old time. Data was refreshed correctly (`refreshAfterScheduleChange` invalidates `weekPlanProvider`). The cause: when the scheduler replans, the old block stays in the database as `missed` and a new block is created. Plan and Today hide missed blocks; the chart drew them as session bars. Old slots stayed on screen and totals were inflated (demo account: 18 sessions / 16 h in the chart vs 11 / 10 h on the Plan tab).

Resolution:
Chart filters missed sessions. Verified on the Pixel 8 emulator against Render with the demo account: before, 18 sessions; after, 11 sessions · 10 h matching Plan. Moving routine "Personal time" 17:00–20:00 → 21:00–23:00 updated the chart right away (sessions moved to 15:30–19:30, totals still match). Month view OK. The APK downloaded back from the GitHub release matched the SHA-256 and was installed and checked. `flutter analyze` clean, 96 Flutter tests pass. No backend change (Render redeploy is the same code).

Known (not changed): editing a repeating routine/class saves its start date as the next upcoming day, so this week's earlier days lose that routine in the chart and history (`commitment_sheet.dart` `_firstDay`). On the demo account, "Personal time" no longer shows on Mon 7 – Fri 11 Dec.

Affected:
mobile/lib/features/plan/presentation/screens/timetable_chart_screen.dart, mobile/test/features/plan/timetable_chart_test.dart, mobile/pubspec.yaml, docs/{RELEASE.md,release-notes/v0.3.3.md}, website/{src/lib/site.ts,src/components/Install.tsx,public/llms.txt,public/sitemap.xml}
