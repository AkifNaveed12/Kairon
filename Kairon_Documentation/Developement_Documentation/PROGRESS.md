# PROGRESS.md — Kairon Build Status

**As of:** 2026-12-02 · **Branch:** `main` (last merge `d9886fe`)
**Current strategy:** **Frontend first.** Every UI screen is built and working against local state / a dev fixture before backend work starts. Backend (FastAPI + Supabase + scheduler) follows, replacing fixtures behind the seams already in the code.
**Source of truth for order:** `planning.md` (phases), `DESIGN.md` (screens + tokens), `idea.md` (product rules).

> Read this first if you are joining. It says what exists, what is fake on purpose, what is next, and where secrets will go.

---

## 1. Snapshot

| Area | Status | Notes |
|---|---|---|
| Phase 0 — Documentation | ✅ Done | idea, architecture, database_schema, API_SPECIFICATION, CODE_GUIDELINES, security (14), architecture docs 01–19 |
| Design system (DESIGN.md v2) | ✅ Done | Derived from the 21 Stitch screens; tokens implemented in Flutter |
| Flutter foundation | ✅ Done | Theme, routing, state management, fonts, tests |
| **Wave 1 UI screens (21)** | 🟡 **12 / 21 built** | S01–S12 working end to end on device |
| Wave 2 UI screens (~10) | ⬜ Not started | Not yet designed in Stitch (DESIGN.md §15) |
| Backend (FastAPI, Supabase, scheduler, AI, integrations) | ⬜ Not started | Intentionally after frontend |
| CI/CD, environments, `test`/`dev` branches | ⬜ Not started | Only `main` + `feature/*` exist today |

**Rough overall progress toward V1 (IDEA.md §74): ~15 %.**
How that number is derived: frontend UI ≈ 35 % of V1 effort and is ~45 % done (12/21 Wave 1 screens + foundation, Wave 2 untouched) → ~16 %; documentation is done but small in effort; backend, scheduler, AI, integrations, offline sync and hardening (≈ 65 %) are at 0 %. Treat it as an order of magnitude, not a metric.

**Frontend-only progress (the current target): ~40 %** (12 of ~31 screens incl. Wave 2, foundation done).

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
    ├── auth/        S01–S03 (presentation only)
    ├── onboarding/  domain models + Riverpod controller + S04–S11
    ├── plan/        plan domain models, PlanRepository (+ fixture), ScheduleBlockCard, DayStrip
    └── today/       S12
```

Rules already followed (keep following them): no hex colours outside `app_colors.dart`; one icon family (Material Symbols); widgets move to `shared/` only when a second feature needs them; every unfinished action is a `shortcut:` comment, never a silent dead button.

### 2.3 Screens — Wave 1 (Stitch)

| # | Screen | Route | Status | Real behaviour | Placeholder / pending |
|---|---|---|---|---|---|
| S01 | Splash | `/splash` | ✅ | Animated loader → Welcome | Should route by session once auth exists |
| S02 | Welcome | `/welcome` | ✅ | → Auth | 4-dot pager is static (one intro page) |
| S03 | Authentication | `/auth` | ✅ UI | → Onboarding | **Google / email sign-in not wired** (Supabase, Phase 2); Terms/Privacy not linked |
| S04 | Onboarding 1 — Domains | `/onboarding/domains` | ✅ | Multi-select, Continue disabled until ≥ 1 | — |
| S05 | Onboarding 2 — Timetable | `/onboarding/timetable` | ✅ UI | Skip works | **Import + Add manually** not built (Phase 3 / 14) |
| S06 | Onboarding 3 — Goals | `/onboarding/goals` | ✅ | Add/remove goals, category, date picker, priority; validated + trimmed | — |
| S07 | Onboarding 4 — Roadmap | `/onboarding/roadmap` | ✅ | Goal selector, description (≤ 400), saves to draft | Voice draft, import, step-by-step builder |
| S08 | Onboarding 5 — Resources | `/onboarding/resources` | ✅ | Add/remove, type chips; only http(s) becomes a link | Bulk link import |
| S09 | Review & Confirm | `/onboarding/review` | ✅ | Built from the real draft; Edit reopens a step and returns | Fixed schedule always empty (no timetable yet); Save as draft |
| S10 | Plan Generation | `/onboarding/generating` | ✅ | Stage pipeline from repository stream; cancel dialog; retry on error | **Stages come from the fixture**, not a real job |
| S11 | Initial Plan Review | `/onboarding/plan-review` | ✅ | Week stats, day strip, timeline; "Use this plan" → Today (clears setup stack) | Adjust plan |
| S12 | Today | `/today` | ✅ | Summary, change banner (dismissible), NOW card, timeline, tomorrow, pull-to-refresh, loading/error states | **Data is the fixture**; Start session, bell, profile, quick add, other tabs |
| S13 | Plan (Week/Day) | — | ⬜ | | |
| S14 | Goals hub | — | ⬜ | | |
| S15 | Goal detail / Roadmap | — | ⬜ | | |
| S16 | Roadmap step detail | — | ⬜ | | |
| S17 | Task detail | — | ⬜ | | |
| S18 | Focus Mode (dark) | — | ⬜ | | |
| S19 | Session summary | — | ⬜ | | |
| S20 | Today — "What changed?" state | — | ⬜ | | Same route as S12, expanded change state |
| S21 | Plan — Upcoming | — | ⬜ | | Same `PlanScreen` as S13 with a horizon parameter |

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
| Onboarding draft in memory only | `onboarding_controller.dart` | No API yet | Persist via onboarding/profile API (Phase 2) — lost on app restart today |
| Auth buttons skip to onboarding | `auth_screen.dart` | Supabase not set up | Supabase Auth (Phase 2) + router redirect by session |
| "… isn't available yet." snackbars | `shared/widgets/not_yet_available.dart` | Unbuilt destinations | Delete each call as the screen/feature lands. `grep -rn "shortcut:" mobile/lib` lists every one |

---

## 4. What is pending

### 4.1 Frontend — current focus (in this order)

1. **Workspace navigation:** move `WorkspaceShell` to go_router `StatefulShellRoute` (one stack per tab) — needed before S13/S14.
2. **S13 + S21 Plan** (one `PlanScreen`, Week/Day/Upcoming), reusing `DayStrip` + `ScheduleBlockCard`.
3. **S14 → S15 → S16 Goals / Roadmap / Step detail** (goal + roadmap-step models in the domain layer, fixture data via a repository like plan).
4. **S17 Task detail → S18 Focus Mode (dark theme, timer that survives backgrounding) → S19 Session summary → S20 Today "What changed?"** — the adaptive loop.
5. **Design Wave 2 in Stitch, then build:** email sign-in form, timetable extraction review, roadmap AI proposal review, voice input sheet, Resources tab, Settings/Profile, Notifications, Integrations, quick-add / reschedule bottom sheets, empty/error/offline variants (DESIGN.md §15).
6. **Frontend quality gate (DESIGN.md §18):** 360 dp + 412 dp devices, text scale 1.3×, TalkBack, reduced motion, golden tests for shared widgets, Focus-Mode dark theme.
7. Native polish: app icon + native splash from the Kairon emblem; back-arrow stroke weight (still slightly thinner than Stitch).

**Frontend "done" =** all Wave 1 + Wave 2 screens navigable, every action either works locally or is an explicit `shortcut:`, quality gate passed, fixtures behind repository interfaces.

### 4.2 Backend & platform — after the frontend (PLANNING.md phases)

| Phase | Work | Status |
|---|---|---|
| 1 (rest) | `backend/` FastAPI skeleton, Supabase projects (dev/staging/prod), CI (Flutter + Python), `test` & `dev` branches + protection | ⬜ |
| 2 | Supabase Auth, profile, FastAPI JWT verification, RLS | ⬜ |
| 3 | Fixed schedule, recurrence, availability, conflicts | ⬜ |
| 4–8 | Goals, roadmaps, resources, weekly targets, tasks (+ APIs) | ⬜ |
| 9 | **Scheduler V1** (deterministic Python) → replaces the fixture | ⬜ |
| 10–11 | Dynamic rescheduling, workload preferences | ⬜ |
| 12 | Offline cache + sync queue in Flutter | ⬜ |
| 13–15 | Voice, timetable AI, roadmap AI (proposal → validation → user confirmation) | ⬜ |
| 16–20 | Google Calendar, GitHub, n8n, Notion, YouTube | ⬜ |
| 21–28 | Notifications, personalization, analytics, performance, security hardening, observability, jobs | ⬜ |
| 29–31 | Full integration on `test`, manual validation on `dev`, release | ⬜ |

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
