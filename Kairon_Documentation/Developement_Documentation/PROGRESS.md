# PROGRESS.md — Kairon Build Status

**As of:** 2026-12-08 (QA pass 2) · **Branches:** `test` / `dev` / `main` (release tag `v0.1.0`) — **All 29 planning phases complete (`v0.29.0`)**
**Current strategy:** **Phases 1–29 complete (`feature/* → test → dev → main`).** Ready for production infrastructure secrets/provisioning and Founding-User APK/AAB release per `planning.md` §44.
**Source of truth for order:** `planning.md` (phases), `DESIGN.md` (screens + tokens), `idea.md` (product rules).

> **2026-12-03 — backend roadmap finalized.** `planning.md` is now backend-only: Phase 1 = backend foundation + Supabase + Google/email auth. Phase numbers changed — old numbers in this file and in code `shortcut:` comments translate via `planning.md` §8.3. Firebase is out (decision B7); env files: `backend/.env` (git-ignored, fill values) and `mobile/env/dev.json`.

> **2026-12-03 — backend Phase 1 built on `feature/auth-foundation`.** FastAPI foundation (config, pooled async DB, error envelope, request IDs, JSON logs, rate limits, `/health` `/ready`), Supabase JWT verification via JWKS, migration `profiles` + new-user trigger + RLS + `audit_logs` + `jobs` + private `user-uploads` bucket, `GET/PATCH /profile`, `GET /account/export`, `DELETE /account`. Flutter: Supabase Google + email sign-in, session in secure storage, dio client with refresh-and-retry, session-based routing; `FixtureAuthRepository` removed. **Live verification pending** (see §4.2 Phase 1 row).
>
> **2026-12-11 — `feat/website`:** landing website in `website/` (sticky phone with real app screens changing on scroll, demo video, install section with APK + SHA-256 + release notes, FAQ, SEO files), deployed to https://getkairon.vercel.app. `PRODUCT.md` added at the repo root for design tooling.
>
> **2026-12-11 — `feat/weekly-compensation` (`v0.3.0`):** hours/week per goal with same-week compensation of missed time (weekends absorb it, optional ≤ 1 h past bedtime), onboarding step "Your daily rhythm" (routines + sleep), Gantt Timetable (`/plan/timetable`, week/month, layer filters), integrations by pasted key (Notion/GitHub/YouTube) + shared Notion demo workspace + Google Calendar secret iCal link, faster splash and cached tab data. See HANDOFF §3 and context.md.
>
> **2026-12-08 — QA pass 2 (`fix/qa-timetable-formats-scheduler`):** Excel/CSV timetable import, vision model fallback, 16 h commitment guard, voice-sheet crash fix, `/ready` cache + worker-aware rate limits, founding-user week scenario test, release APK (NDK installed), `MANUAL_TESTING.md`. See HANDOFF §3.3.
>
> **2026-12-07 — QA & testing pass (`fix/qa-ai-models-and-env`):** root-caused the five "not configured" screenshots to mis-named `backend/.env` keys (fixed locally), and fixed retired default AI models (`openai/gpt-oss-120b`, `gemini-3.5-flash`) that broke voice parsing and timetable vision. Live-verified Whisper, voice parse, vision, Google OAuth client, Supabase RLS; all backend (`196` + 24 live suites) and Flutter (`55`) tests green. YouTube / Notion / GitHub still need console-side credentials — see HANDOFF §8.
>
> **2026-12-05 — Phase 29 Production Release Readiness (`v0.29.0` / tag `v0.1.0` on `main`):** added `backend/scripts/smoke_check.py` + unit tests (`196` passing), verified live `uvicorn` + Supabase smoke probes (`health`, `ready`, `auth_guard`), `.github/workflows/ci.yml` CI active, `flutter build web --release` (`Built build\web`), and finalized release docs (`planning.md` completes at Phase 29). Android APK release build awaits NDK `28.2.13676358` + release keystore. See `Versions_Documentation/v0.29.0-production-release.md`.
>
> **2026-12-05 — Phase 28 UI Polish & `dev` Validation Gate (`v0.28.0` → `dev`):** added Retry recovery actions + `1.3x` text-scale / `IntrinsicHeight` / `ConstrainedBox` fixes in Analytics & Personalization sheets, token/gradient/semantics audit clean, and `phase28_validation_test.dart` (`360dp`/`412dp @ 1.3x`, reduced motion, semantics, error recovery) passing (**55 Flutter tests**). See `Versions_Documentation/v0.28.0-validation.md`.
>
> **2026-12-05 — Phase 27 Full Integration on `test` (`v0.27.0` → `dev`):** `.github/workflows/ci.yml` CI pipeline, `tests/contract/test_openapi_contract.py` (60+ routes verified for `401`/envelope compliance + `/internal/*` hidden), `tests/e2e/test_critical_flow.py` (planning loop + 500-task benchmark), `mobile/env/example.json` updated with `SENTRY_DSN`, `uvx pip-audit` clean, and live regression suites (`analytics`, `personalization`, `performance`, `rescheduling`) passing. See `Versions_Documentation/v0.27.0-integration.md`.
>
> **2026-12-05 — Phase 26 Background Job Scaling (`v0.26.0` on `test`):** migration `20261205000014_job_scaling.sql` (`pool`, `lease_expires_at`, `heartbeat_at` + partial indexes), dedicated pool workers (`ai`, `imports`, `sync`, `notifications`, `default`), per-provider concurrency caps, per-pool queue backpressure, lease heartbeat renewal & stale recovery, poison-job dead-lettering, and `/internal/jobs/{stats,dead,{id}/requeue}`. See `Versions_Documentation/v0.26.0-job-scaling.md`.
>
> **2026-12-05 — Phase 25 Observability (`v0.25.0` on `test` → `main`):** `request_id`/`job_id` JSON log correlation with secret redaction, `/internal/metrics` (HTTP/scheduler/jobs/provider failures), optional `SENTRY_DSN` hooks for API/worker/Flutter, 8s `/ready` cold-connect handling, and failure drills verified. See `Versions_Documentation/v0.25.0-observability.md`.
>
> **2026-12-05 — Phase 24 Security Hardening (`v0.24.0` on `test`):** migration `20261205000013_security_hardening.sql` (Postgres single-use `oauth_consumed_states`), IP rate-limited OAuth callbacks, private Storage cleanup on `delete_account`, concurrent `401` refresh race fix & bounded polling in Flutter, lifecycle-safe modal `TextEditingController` scope, `pip-audit` clean, and `tests/security/test_security_audit.py`. See `Versions_Documentation/v0.24.0-security-hardening.md`.
>
> **2026-12-05 — Phase 23 Caching & Performance (`v0.23.0` on `test`):** migration `20261205000012_performance_indexes.sql`, bounded user-scoped TTL cache (`app/core/cache.py`), batched onboarding starter tasks, bulk `GET /roadmaps/items` eliminating goals N+1, and scheduler latency benchmark verified (`< 15 ms` for 100 tasks). See `Versions_Documentation/v0.23.0-performance.md`.
>
> **2026-12-05 — Phase 22 Analytics & Dashboard (`v0.22.0` on `test`):** migration `20261205000011_analytics.sql` (`daily_analytics_snapshots`), `analytics.aggregate` worker job, bounded `GET /dashboard`, `GET /analytics/overview`, and Settings → Progress & analytics sheet. See `Versions_Documentation/v0.22.0-analytics.md`.
>
> **2026-12-05 — Phase 21 Personalization (`v0.21.0` on `test`):** migration `20261205000010_personalization.sql`, bounded signal engine (minimum evidence, outlier clamp, recency), soft scheduler bias, explainable proposals (`/personalization*`), and Settings → Adaptive personalization sheet. See `Versions_Documentation/v0.21.0-personalization.md`.
>
> **2026-12-05 — Phase 20 Notifications (`v0.20.0` on `test`):** migration `20261205000009_notifications.sql`, `notify()` outbox (dedupe, daily cap, quiet hours), `/notifications` feed + preferences, notices for system replans and integrations needing reconnection, bell + feed sheet + preferences, Realtime, local session reminders. See `Versions_Documentation/v0.20.0-notifications.md`.
>
> **2026-12-05 — Phase 19 YouTube (`v0.19.0` on `test`):** migration `20261205000008_youtube.sql` (`youtube_cache`), `YouTubePort` adapter + `parse_youtube_url` guard, `/integrations/youtube/{search,metadata,resources,resources/{id}/enrich}`, YouTube search sheet. See `Versions_Documentation/v0.19.0-youtube.md`.
>
> **2026-12-05 — Phase 18 Notion (`v0.18.0` on `test`):** migration `20261205000007_notion.sql` (`integration_imports`), `NotionPort` adapter, `/integrations/notion/{connect,callback,items,import,disconnect}`, Settings → Notion sheet. See `Versions_Documentation/v0.18.0-notion.md`.
>
> **2026-12-05 — Phase 17 n8n (`v0.17.0` on `test`):** `/internal/triggers/*` (bearer `INTERNAL_API_TOKEN`, rate-limited, idempotent per `run_key`) enqueue `github.sync`, `calendar.sync` and weekly `schedule.reschedule` jobs; three importable workflows in `workflows/n8n/`. See `Versions_Documentation/v0.17.0-n8n.md`.
>
> **2026-12-05 — Phase 16 GitHub (`v0.16.0` on `test`):** migration `20261205000006_github.sql`, `GitHubPort` adapter, `/integrations/github/*` (connect, callback, repos, links, sync job, activity, disconnect), shared provider errors, Settings → GitHub sheet and live S19 chip. Phase 15's live test now passes too. See `Versions_Documentation/v0.16.0-github.md`.
>
> **2026-12-05 — backend Phases 2–15 complete (`v0.15.0` on `test`):** Phases 2–14 released through `main` (`384157f`), and Phase 15 (`feature/google-calendar`) added migration `20261205000005_integrations.sql` (`integrations`, encrypted server-only `integration_tokens`, `calendar_export_mappings`), `HttpxGoogleCalendarAdapter` behind `GoogleCalendarPort`, signed PKCE `state`, sync with `410` cursor recovery & 1-time refresh, idempotent export, outage/revocation isolation, and Settings → Google Calendar UI (`89` unit + `31` Flutter tests + `flutter build web` + live DB migration/RLS verified; live Auth HTTPS test blocked by local `*.supabase.co:443` `WinError 10054`). See `Versions_Documentation/v0.15.0-google-calendar.md`.

> Read this first if you are joining. It says what exists, what is fake on purpose, what is next, and where secrets will go.

---

## 1. Snapshot

| Area | Status | Notes |
|---|---|---|
| Phase 0 — Documentation | ✅ Done | idea, architecture, database_schema, API_SPECIFICATION, CODE_GUIDELINES, security (14), architecture docs 01–19 |
| Design system (DESIGN.md v2) | ✅ Done | Derived from the 21 Stitch screens; tokens implemented in Flutter |
| Flutter foundation | ✅ Done | Theme, routing, state management, fonts, tests |
| **Wave 1 UI screens (21)** | ✅ **21 / 21 built** | S01–S21 complete end to end on live APIs + offline cache |
| Wave 2 UI screens & sheets | ✅ Core Wave 2 shipped | Email auth, Settings, Resources, Timetable/Roadmap/Voice/Integration/Analytics/Personalization/Notification sheets |
| Backend (FastAPI, Supabase, scheduler, AI, integrations, hardening) | ✅ Phases 1–29 built | `ruff`, `mypy app` (`165` files clean), `pytest tests/{unit,security,contract,e2e}` (`196 passed`), `uvx pip-audit` clean, live DB smoke + cross-phase suites pass |
| CI/CD, environments, `test`/`dev`/`main` branches | ✅ `test`, `dev`, `main` synced (`v0.1.0`) | `.github/workflows/ci.yml` + `feature/* → test → dev → main` complete |

**Overall progress toward V1 (planning.md Phases 1–29): 29 / 29 code & QA phases complete (~100 %).** Remaining manual/external steps: installing NDK `28.2.13676358` + Android release keystore, creating production Supabase project & platform hosting secrets, and founding-user manual device pass.

---

## 2. What is done

### 2.1 Repository & tooling
- Monorepo layout per `Project_Structure/PROJECT_FOLDER_STRUCTURE.md`: `mobile/` (Flutter), docs in `Kairon_Documentation/`. `backend/` and `supabase/` are **not** created yet (by design — created when Phase 2 starts).
- Flutter 3.44 / Dart 3.12, package id `com.kairon.kairon`, Android + iOS targets.
- Packages: `flutter_riverpod` (state + DI — **the chosen state-management library**), `go_router`, `dio`, `supabase_flutter`, `flutter_secure_storage`, `intl`, `material_symbols_icons`, `flutter_svg`, `freezed`/`json_serializable` (not used yet), `mocktail`.
- Hanken Grotesk bundled in `mobile/assets/fonts` (OFL) — no runtime font fetching.
- Android build fix: `kotlin.incremental=false` in `mobile/android/gradle.properties` (pub cache on C:, project on D: breaks Kotlin incremental caches on Windows).
- Claude Code project plugins enabled in `.claude/settings.json`: ponytail, impeccable, ui-ux-pro-max.

### 2.2 Flutter architecture in place

```text
mobile/lib/
├── app/            app.dart (MaterialApp.router), workspace_shell.dart (top bar + 5-tab bar)
├── core/
│   ├── routing/    app_router.dart — every route + AppRoutes constants
│   ├── theme/      colors, typography, spacing, radii, elevation, motion, app_theme (DESIGN.md §13)
│   └── utilities/  date_time_utils.dart
├── shared/widgets/ kairon_wordmark, or_divider, not_yet_available
└── features/
    ├── auth/          S01–S03 (presentation only)
    ├── onboarding/    domain models + Riverpod controller + S04–S11
    ├── plan/          plan domain models, PlanRepository (+ fixture), ScheduleBlockCard, DayStrip, S13 Plan
    ├── today/         S12 Today
    ├── goals/         goal/roadmap domain models, GoalsRepository (+ fixture), S14–S16
    ├── tasks/         task detail models, TaskRepository (+ fixture), S17
    └── focus_session/ timestamp FocusSessionTimer, controller, S18 Focus Mode (dark)
```

Rules already followed (keep following them): no hex colours outside `app_colors.dart`; one icon family (Material Symbols); widgets move to `shared/` only when a second feature needs them; every unfinished action is a `shortcut:` comment, never a silent dead button.

### 2.3 Screens — Wave 1 (Stitch)

| # | Screen | Route | Status | Real behaviour | Placeholder / pending |
|---|---|---|---|---|---|
| S01 | Splash | `/splash` | ✅ | Animated loader → Welcome | Should route by session once auth exists |
| S02 | Welcome | `/welcome` | ✅ | → Auth | 4-dot pager is static (one intro page) |
| S03 | Authentication | `/auth` | ✅ UI | → Onboarding | **Google / email sign-in not wired** (Supabase, Phase 2); Terms/Privacy not linked |
| S04 | Onboarding 1 — Domains | `/onboarding/domains` | ✅ | Multi-select, Continue disabled until ≥ 1 | — |
| S05 | Onboarding 2 — Timetable | `/onboarding/timetable` | ✅ | Live recurring/one-off schedule CRUD, manual entry sheet, AND PDF/image timetable import + extraction review (`showTimetableImportSheet`) | — |
| S06 | Onboarding 3 — Goals | `/onboarding/goals` | ✅ | Add/remove goals, category, date picker, priority; validated + trimmed | — |
| S07 | Onboarding 4 — Roadmap | `/onboarding/roadmap` | ✅ | Goal selector, description (≤ 400), Voice Draft sheet, AI stage structuring (`AI arranges into stages`), syllabus PDF/image/link import + Proposal Review sheet | Step-by-step builder |
| S08 | Onboarding 5 — Resources | `/onboarding/resources` | ✅ | Add/remove, type chips; only http(s) becomes a link | Bulk link import |
| S09 | Review & Confirm | `/onboarding/review` | ✅ | Built from live draft + live fixed schedule commitments (`CalendarRepository`); Edit reopens steps and returns | Save as draft |
| S10 | Plan Generation | `/onboarding/generating` | ✅ | Submits `POST /onboarding/complete`, polls `GET /jobs/{id}` across the 5 `GenerationStage`s → pushes S11 (`extra: WeekPlan`), back asks confirm | Real job progress & stages |
| S11 | Initial Plan Review | `/onboarding/plan-review` | ✅ | Real generated week stats, day strip, timeline; "Use this plan" refreshes workspace providers → Today; "Adjust plan" rebalances | — |
| S12 | Today | `/today` | ✅ | Live `GET /schedule` + `/schedule/changes` banner, summary, NOW card, timeline, tomorrow, pull-to-refresh, loading/error states | Bell, profile, quick add |
| S13 | Plan (Week/Day) | `/plan` | ✅ | Live `GET /schedule` + `/schedule/changes` banner, Week/Day toggle, Today jump, week pager, block lock/unlock & Wave 2 reschedule/complete/partial/miss sheet | Quick add, Plan settings (`shortcut:`) |
| S14 | Goals hub | `/goals` | ✅ | Active/Planned/Completed filters, pacing banner, goal cards, tap-to-activate planned goal, local New goal sheet | **Data is the fixture**; goal archive view |
| S15 | Goal detail / Roadmap | `/goals/:goalId` | ✅ | Header card, adaptive banner, progress bar, step progression (completed/current/upcoming/milestone), toggle step complete, resources, upcoming work | **Data is the fixture**; Edit/Archive goal, Add step, Add link |
| S16 | Roadmap step detail | `/goals/:goalId/steps/:stepId` | ✅ | Step header & live progress, step tasks loaded & added/completed via API, continuity, Mark Step Complete, edit/skip/delete, "Reschedule all" rebalance sheet | — |
| S17 | Task detail | `/tasks/:taskId` | ✅ | Live task detail, checklist CRUD + toggle, Start session/focus mode → S18, editable scratchpad note, live "Reschedule window" action | — |
| S18 | Focus Mode (dark) | `/focus/:sessionId` | ✅ | Full-screen `AppTheme.focusDark`, server-backed session + wall-clock timer, API Pause/Resume/Finish → S19, session note & checklist sync | Keep-awake / chimes (`shortcut:`) |
| S19 | Session summary | `/sessions/:sessionId/summary` | ✅ | Reads finished session + task checklist recap, stats, editable session note, live adaptive "Plan updated" card (`GET /schedule/changes`) | GitHub chip (`shortcut:`) |
| S20 | Today — "What changed?" state | `/today?changed=1` | ✅ | Live `GET /schedule/changes` adaptive update card, expandable adjustment list, rescheduled block badges, Adapted Today, Continuing Tomorrow → S21 | — |
| S21 | Plan — Upcoming | `/plan?horizon=upcoming` | ✅ | Unified `PlanScreen` (`Today \| Week \| Upcoming`), live changes banner, "This week summary" + real primary goal link, Move/Adjust/miss/partial/complete sheet | Plan settings (`shortcut:`) |

### 2.4 Tests
- `test/widget_test.dart` — full first-run flow S01 → S12 (incl. disabled states, validation, Edit-returns-to-review, no back into setup).
- `test/core/date_time_utils_test.dart`, `test/features/onboarding/onboarding_controller_test.dart` (URL scheme safety, input limits).
- `flutter analyze`: 0 issues. All tests green. Verified manually on a Pixel 8 emulator.

---

## 3. What is intentionally fake (read before touching data)

| Thing | Where | Why | Replaced by |
|---|---|---|---|
| `FixturePlanRepository` | `features/plan/data/plan_repository.dart` | No scheduler backend yet; S10–S12 need a plan | `ApiPlanRepository` calling FastAPI `/api/v1/schedule/*` (PLANNING.md Phase 9). Swap **one provider** (`planRepositoryProvider`); no screen changes |
| Fixture week content | same file | Mirrors the Stitch sample (Python/ML, University, Gym) | Real scheduler output. It does **not** use the user's entered goals |
| Onboarding draft in memory only | `onboarding_controller.dart` | No API yet | Domains are saved to the profile (S04); the rest is submitted in Phase 8 — lost on app restart today |
| `onboarding_completed` set by the client at S11 | `plan_review_screen.dart` | No onboarding submit yet | `POST /onboarding/complete` (Phase 8) |
| No "set new password" screen | `supabase_auth_repository.dart` | Wave 2 UI | Reset link opens the app; the screen is still to build |
| "… isn't available yet." snackbars | `shared/widgets/not_yet_available.dart` | Unbuilt destinations | Delete each call as the screen/feature lands. `grep -rn "shortcut:" mobile/lib` lists every one |

---

## 4. What is pending

### 4.1 Frontend — current focus (in this order)

1. **Design Wave 2 in Stitch, then build:** email sign-in form, timetable extraction review, roadmap AI proposal review, voice input sheet, Resources tab, Settings/Profile, Notifications, Integrations, quick-add / reschedule bottom sheets, empty/error/offline variants (DESIGN.md §15).
2. **Frontend quality gate (DESIGN.md §18):** 360 dp + 412 dp devices, text scale 1.3×, TalkBack, reduced motion, golden tests for shared widgets, Focus-Mode dark theme.
3. Native polish: app icon + native splash from the Kairon emblem; back-arrow stroke weight (still slightly thinner than Stitch).

**Frontend "done" =** all Wave 1 + Wave 2 screens navigable, every action either works locally or is an explicit `shortcut:`, quality gate passed, fixtures behind repository interfaces.

### 4.2 Backend & platform — after the frontend (PLANNING.md phases)

| Phase | Work | Status |
|---|---|---|
| 1 (new; = old 1 rest + 2) | Backend foundation, Supabase Auth (Google + email), JWT verification, profile/account APIs, RLS, Flutter wiring | ✅ Migrations applied to Supabase; live integration + RLS tests pass. Pending: emulator run (needs a filled `mobile/env/dev.json`), Google console setup |
| 2 (new) | Fixed schedule, recurrence, availability, conflicts; S05 manual entry sheet, S09 real commitments | ✅ `feature/fixed-schedule` — unit + live integration tests pass |
| 3 (new) | Goals: CRUD, lifecycle, archive; Goals tab, S06, S15 pause/resume/archive read real data | ✅ `feature/goals` |
| 4 (new) | Roadmaps + items: order, nesting, prerequisites, derived progress; S07 saves, S15 add step/toggle, S16 edit/skip/delete | ✅ `feature/roadmaps` |
| 5 (new) | Resources + links: http(s)-only URLs, goal/step links, filters; S08 saves, add-link sheet, links open in the browser | ✅ `feature/resources` |
| 6 (new) | Weekly targets: Monday weeks in the user timezone, computed progress; S15 pacing line + target sheet, S21 weekly targets | ✅ `feature/weekly-targets` |
| 7 (new) | Tasks, dependencies, checklists, focus sessions, progress & activity records, weekly target `minutes`/`sessions` math; S16–S19 wired | ✅ `feature/tasks-focus` — unit, live integration & RLS tests pass |
| 8 (new) | **Scheduler V1**, onboarding submit (`POST /onboarding/complete`), generation job, `schedule_blocks`, S10–S13/S21 plan wiring | ✅ `feature/scheduler-v1` — 92 backend & 19 Flutter tests pass; Chrome run verified |
| 9 (new) | **Dynamic rescheduling & change explanations**: `POST /schedule/reschedule`, `GET /schedule/changes`, `PATCH /schedule/blocks/{id}`, `complete`/`miss`/`partial`, stale `planning_version`, auto-triggers, S11–S13/S16–S17/S19–S21 wiring | ✅ `feature/dynamic-rescheduling` — 96 backend & 20 Flutter tests pass; web build verified |
| 10 (new) | **Minimum viable day & planning preferences**: `PlanningPreferences` (`minimum`/`normal`/`deep_work`, preferred session length, breaks, cutoff, sleep), conflict validation, soft scoring + `DAY_OVERLOAD`, Settings editor | ✅ `feature/planning-preferences` — 100 backend & 21 Flutter tests pass; web build verified |
| 11 (new) | **Offline cache + sync queue**: `profiles.version`, `idempotency_records`, `updated_since` cursors, `If-Match`/`Idempotency-Key`, completion conflict merge, Flutter `OfflineStore` + `SyncController` + `OfflineSyncBanner` | ✅ `feature/offline-sync` — 103 backend & 26 Flutter tests pass; web build verified |
| 12 (new) | **Voice input**: `GroqProvider` (Whisper STT + LLM) & `GeminiProvider` fallback, `ModelRouter`, daily budgets, prompt injection guard, `/ai/voice/{transcribe,parse}` & proposals, S07 Voice Draft sheet | ✅ `feature/voice-input` — 109 backend & 28 Flutter tests pass; web build verified |
| 13 (new) | **Timetable image/PDF import**: `files` & `timetable_imports` tables, private storage signed URLs, PNG/PDF security checks, SHA-256 dedupe, `GeminiProvider.analyze_document` (`timetable.extract` job), conflict review, atomic confirm/reject, S05 Import sheet | ✅ `feature/timetable-import` — 111 backend & 29 Flutter tests pass; web build verified |
| 14 (new) | **AI roadmap extraction & assistant**: `POST /files`, `POST /ai/extract-roadmap` (`roadmap.extract` job, cycle/duplicate/URL guards, atomic confirm), `POST /ai/assistant`, S07 Proposal Review sheet | ✅ `feature/roadmap-ai` — 115 backend & 30 Flutter tests pass; web build verified |
| 15 (new) | **Google Calendar integration**: `integrations`, `integration_tokens` (Fernet), `calendar_export_mappings`, PKCE/signed `state`, cursor sync + 1-time refresh, idempotent export, Settings UI | 🟡 `feature/google-calendar` — DB migration/RLS + 89 unit + 31 Flutter + web build pass (`test_google_calendar_api.py` pending `*.supabase.co:443` connectivity) |
| 16 (new) | **GitHub**: `read:user` OAuth, repo links per goal, `github.sync` job → deduped `github_commit` activity records, Settings → GitHub sheet, S19 activity chip | ✅ `feature/github` — 97 unit + live `test_github_api.py` + 32 Flutter tests pass |
| 17 (new) | **n8n automation**: `POST /internal/triggers/{github-sync,calendar-sync,weekly-review}` behind `INTERNAL_API_TOKEN`, idempotent per run slot, workflows in `workflows/n8n/` | ✅ `feature/n8n` — 107 unit + live `test_internal_triggers_api.py` pass |
| 18 (new) | **Notion**: OAuth, shared item listing, `notion.import` job (pages → resources, database rows → tasks) deduped via `integration_imports`, Settings → Notion sheet | ✅ `feature/notion` — 117 unit + live `test_notion_api.py` + 33 Flutter tests pass |
| 19 (new) | **YouTube**: server-key search + metadata with shared cache, SSRF-safe URL parsing, create-or-get video/playlist resources, enrichment, search sheet (Settings + goal detail) | ✅ `feature/youtube` — 142 unit + live `test_youtube_api.py` + 34 Flutter tests pass |
| 20 | **Notifications**: outbox with dedupe/daily cap/quiet hours, feed + read/dismiss + preferences, replan and reconnect notices, Realtime, local reminders, bell + sheets | ✅ `feature/notifications` — 152 unit + live `test_notifications_api.py` + 36 Flutter tests pass |
| 21 | **Personalization**: `personalization_profiles` + `personalization_proposals`, bounded signals, `+18` soft scheduler bias, Settings → Adaptive personalization | ✅ `feature/personalization` — `163` unit + live `test_personalization_api.py` + `49` Flutter tests pass |
| 22 | **Analytics & Dashboard**: `daily_analytics_snapshots`, `analytics.aggregate` job, `/dashboard` + `/analytics/overview`, Settings → Progress & analytics | ✅ `feature/analytics` — `164` unit + live `test_analytics_api.py` + `50` Flutter tests pass |
| 23 | **Caching & Performance**: 4 composite/partial indexes, `UserScopedCache`, batched onboarding starter tasks, bulk `GET /roadmaps/items` | ✅ `feature/performance` — `166` unit + live `test_performance_api.py` + `50` Flutter tests pass |
| 24 | **Security Hardening**: atomic `oauth_consumed_states`, IP rate-limited callbacks, Storage cleanup on delete, Flutter 401 refresh lock & `SheetTextControllerScope`, `pip-audit` clean | ✅ `feature/security-hardening` — `181` unit+security + live OAuth/delete + `52` Flutter tests pass |
| 25 | **Observability**: `request_id`/`job_id` log correlation & redaction, `/internal/metrics`, optional `SENTRY_DSN`, `8s` `/ready` cold-connect timeout | ✅ `feature/observability` — `184` unit+security + `6` live `test_profile_api.py` + `53` Flutter tests pass |
| 26 | **Background Job Scaling**: job `pool` routing, lease/heartbeat stale recovery, provider concurrency caps, backpressure, dead-letter review/requeue | ✅ `feature/job-scaling` — `190` unit+security + `3` live integration (`internal_triggers` + `scheduler`) tests pass |
| 27 | **Full Integration on `test`**: GitHub Actions CI, OpenAPI/auth contract suite, critical E2E + 500-task scale benchmark, live cross-phase regression, `test` → `dev` | ✅ `feature/integration-gate` — `194` unit/security/contract/E2E + `4` live cross-phase integration + `pip-audit` clean |
| 28 | **UI Polish & Validation on `dev`**: Wave 2 Retry recovery, `360dp`/`412dp @ 1.3x` responsiveness, reduced motion & semantics gate, token compliance | ✅ `feature/dev-validation` — `flutter analyze` clean + `55` Flutter tests pass (live phone sign-in checklist documented for founding users) |
| 29 | **Production Release**: smoke suite (`scripts/smoke_check.py`), deployment/build checks, release docs & `v0.1.0` tag on `main` | ✅ `feature/release-v0.1.0` — `196` backend + live smoke + `55` Flutter + release web build pass (Android APK awaits local NDK `28.2.13676358`) |

### 4.3 Process gaps vs PLANNING.md
- PLANNING.md flow is `feature/* → test → dev → main`. **`test` and `dev` don't exist yet**; feature branches are currently merged straight into `main` (team decision for the frontend phase). Create `test`/`dev` before backend work starts.
- `repeated bugs.md` not created yet (create on the first recurring bug).
- No CI yet — run `flutter analyze && flutter test` locally before every merge.

---

## 5. Environment variables & API keys — where they go

**Right now the app needs no keys.** Everything runs on local state and the fixture. Don't add any until the phase that needs them.

### 5.1 Golden rule (CODE_GUIDELINES §25, IDEA.md §29–30)
**Never put a secret in Flutter.** Anything in the app package can be extracted. These live **only on the backend**:
`SUPABASE_SERVICE_ROLE_KEY`, database password/URL, LLM/AI provider keys, speech-to-text keys, Google/GitHub/Notion OAuth **client secrets**, n8n credentials, signing secrets.
AI calls always go **Flutter → FastAPI → provider**, never Flutter → provider.

### 5.2 Flutter (`mobile/`) — public config only
Only non-secret values: API base URL, Supabase project URL, Supabase **anon** key (safe *only* because RLS protects the data).

When Phase 2 starts, use compile-time defines — not a bundled `.env` asset (that ships inside the APK):

```text
mobile/env/dev.json        ← git-ignored, real values
mobile/env/example.json    ← committed, empty values, documents the keys
```

```json
{ "API_BASE_URL": "http://10.0.2.2:8000/api/v1", "SUPABASE_URL": "", "SUPABASE_ANON_KEY": "" }
```

Run with `flutter run --dart-define-from-file=env/dev.json`; read with `const String.fromEnvironment('API_BASE_URL')` inside `core/config/app_config.dart` (the folder already exists). Add `mobile/env/*.json` + `!mobile/env/example.json` to `.gitignore` when this is created.

### 5.3 Backend (`backend/`, when created) — all secrets

```text
backend/.env            ← git-ignored (root .gitignore already ignores .env and .env.*)
backend/.env.example    ← committed, names only, no values
```

Separate values per environment (development / staging / production — never reuse production keys locally). In deployment (Railway/Render), set them in the platform's secret settings, not in files. CI secrets go in GitHub Actions secrets.

### 5.4 If a key is ever committed
Treat it as leaked: rotate it at the provider immediately, then remove it from history. Deleting the file is not enough.

---

## 6. How to run it

```powershell
cd mobile
flutter pub get
flutter run -d emulator-5554     # or any device from `flutter devices`
flutter analyze; flutter test     # must be clean before merging
```

---

## 7. Conventions in force
- Commit small and focused: `feat(scope): …`, `fix(…)`, `test(…)`, `docs(…)`, `chore(…)`, `build(…)`, `refactor(…)`. Authored by the developer only.
- One feature branch per piece of work (`feature/<name>`); update `context.md` before merging.
- Design changes go through DESIGN.md first (§19 change control).
- Keep this file updated at the end of every feature branch.
