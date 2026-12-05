# Adaptive Personal Planning System — PLANNING.md

**Derived From:** `IDEA.md`  
**Purpose:** Step-by-step implementation plan derived strictly from the product and architecture defined in `IDEA.md`.  
**Scope:** Implementation, testing, security, integration, quality gates, Git workflow, and production readiness.  
**Primary Client:** Flutter + Dart  
**Backend:** Python + FastAPI  
**Database/Auth/Storage:** Supabase PostgreSQL + Supabase Auth + Supabase Storage  
**Core Scheduling:** Python deterministic scheduler → OR-Tools when justified  
**Automation:** n8n  
**AI:** LLM + Vision + Speech-to-Text  
**Initial Distribution:** Private Android APK → Google Play later
**Status (2026-12-03):** Documentation, repository setup and the complete Flutter UI (S01–S21) are done — see §8. **This plan now covers backend work only, starting at Phase 1 (Supabase + authentication).**
**Notifications:** Supabase only — no Firebase (decision B7, §9).

---

# 1. Purpose of This Document

`PLANNING.md` is **not a second product-definition document**.

`IDEA.md` defines:

- what the product is,
- what modules exist,
- what technologies are used,
- how the system is conceptually structured,
- and what the long-term product should become.

`PLANNING.md` defines:

- exactly how we will build it,
- in what order,
- how each module will be divided into small implementation units,
- what must be completed before moving forward,
- how every feature will be tested,
- how security will be verified,
- how integration will be performed,
- how code quality will be maintained,
- how context will be preserved for future agents,
- and how code moves through Git branches toward production.

**No implementation step in this document is allowed to silently introduce a different product architecture from `IDEA.md`.**

If a new requirement appears during development, it must first be classified as:

1. already covered by `IDEA.md`,
2. an implementation detail,
3. a necessary security/quality improvement,
4. or a genuine product/architecture change.

A genuine product or architecture change must be documented before implementation.

---

# 2. Non-Negotiable Engineering Rules

These rules apply to the entire repository.

## 2.1 No direct commits to `main`

`main` represents production.

Developers must never directly commit to `main`.

All production changes must pass through the defined workflow.

---

## 2.2 Feature branches are mandatory

Every feature or isolated fix gets its own branch.

Examples:

```text
feature/flutter-foundation
feature/auth
feature/fixed-schedule
feature/goals
feature/roadmaps
feature/resources
feature/tasks
feature/scheduler-v1
feature/dynamic-rescheduling
feature/voice-input
feature/timetable-ai
feature/google-calendar
feature/github
feature/notion
feature/youtube
feature/notifications
fix/calendar-sync-duplicate-events
fix/task-progress-calculation
```

A feature branch must contain only work belonging to that feature.

---

## 2.3 Three controlled environments/branches

The repository will use:

```text
feature/*
    ↓
test
    ↓
dev
    ↓
main
```

### `feature/*`

Development of one feature or isolated fix.

### `test`

Integration environment.

All completed feature branches are merged here after their feature-level quality gate.

The purpose of `test` is to verify that independently developed components work together.

### `dev`

Staging/manual verification environment.

The team manually tests the integrated application here, including:

- UI consistency,
- real workflows,
- mobile behavior,
- navigation,
- user experience,
- external integrations,
- and regression behavior.

### `main`

Production.

Only code that has successfully passed the `test` and `dev` gates may reach `main`.

> **Phase 1 status:** `test` and `dev` were created locally from `main` on 2026-12-03; push them and add GitHub protection. Original note: the `test` and `dev` branches did not exist yet (frontend work was merged straight to `main`). Create both from `main`, protect `main` and `dev` on GitHub, and from then on follow this flow strictly.

---

# 3. Standard Feature Lifecycle

Every feature must follow this lifecycle.

```text
1. Understand requirement
        ↓
2. Inspect IDEA.md
        ↓
3. Inspect ARCHITECTURE.md / existing code
        ↓
4. Create feature branch
        ↓
5. Implement smallest correct solution
        ↓
6. Write tests while implementing
        ↓
7. Run feature-level test/security/optimization gate
        ↓
8. Review entire feature for consistency and exposure
        ↓
9. Update context.md
        ↓
10. Merge feature branch → test
        ↓
11. Run integration/component/system tests on test
        ↓
12. Resolve integration regressions
        ↓
13. Merge test → dev
        ↓
14. Manual end-to-end/UI/staging validation
        ↓
15. Approve release candidate
        ↓
16. Merge dev → main
        ↓
17. Deploy / tag release
```

The final three gates of **every feature/module implementation** are mandatory:

### Third-last step — Quality Gate

Detailed testing, integration verification, security/vulnerability checks, performance checks, and optimization.

### Second-last step — Consistency Review

Re-read the feature and affected system as a whole. Verify:

- no exposed keys,
- no duplicated logic,
- no unnecessary code,
- no broken existing behavior,
- no architectural inconsistency,
- no accidental API changes,
- no untracked migration,
- no incomplete TODOs,
- no debug code,
- no temporary files,
- no security regression.

### Last step — Context + Git Gate

Before merging to `test`:

- update `context.md`,
- update `repeated bugs.md` when applicable,
- commit the feature,
- push the feature branch,
- create/merge the PR into `test`,
- preserve test evidence.

---

# 4. Code Quality Rules

The repository must remain clean.

## 4.1 Prefer simple logic

If a correct implementation requires 5–10 clear lines, do not create 100 lines of unnecessary abstraction.

However, "shorter" does not mean "clever."

The preferred code is:

> minimal, readable, testable, maintainable, and correct.

---

## 4.2 No duplicate logic

Before adding a function:

1. Search the repository.
2. Determine whether the behavior already exists.
3. Reuse or refactor the existing implementation if appropriate.
4. Do not create duplicate utilities.

---

## 4.3 No dead code

Do not leave:

- unused imports,
- unused functions,
- unused classes,
- abandoned experiments,
- commented-out old implementations,
- temporary debugging code.

---

## 4.4 No premature abstraction

Do not create an abstraction simply because it might be useful later.

Create abstractions when:

- duplication exists,
- a boundary is architecturally meaningful,
- testing requires isolation,
- or a future replacement is explicitly part of the architecture.

---

## 4.5 No hard-coded personal logic

Never hard-code:

```text
Akif
Hamza
Pandas
DSA
University
COMSATS
specific timetable
specific roadmap
```

into the core product.

The three founders are test users, not product assumptions.

---

# 5. Centralized Agent Context System

The repository will contain:

```text
context.md
repeated bugs.md
```

These files are part of the engineering workflow.

---

# 6. `context.md`

`context.md` is the centralized short-term engineering memory.

It should contain concise, high-value context.

Whenever a feature is ready to move from its feature branch into `test`, update `context.md`.

Each entry should normally be 3–4 lines.

Recommended format:

```text
## [DATE] — [FEATURE]

Changed:
[What was implemented.]

Issue / Root Cause:
[What problem was found and why it happened.]

Resolution:
[What was changed and why this logic was selected.]

Affected:
[Files/modules/API/schema affected.]
```

Example:

```text
## 2026-09-25 — Calendar Sync

Changed:
Added Google Calendar event synchronization.

Issue / Root Cause:
Duplicate events were created because the sync process did not persist the
provider event ID before retrying.

Resolution:
Added provider_event_id uniqueness and idempotent synchronization.

Affected:
calendar service, calendar_events table, Google integration.
```

The purpose is not to create a diary.

The purpose is to allow a new agent/model/developer to understand:

- what was recently changed,
- why it was changed,
- what problem was encountered,
- and where the change lives.

---

# 7. `repeated bugs.md`

This file records recurring architectural or implementation failures.

It should not contain every ordinary bug.

It should contain bugs that indicate a pattern.

Example:

```text
# Repeated Bugs

## Calendar State Regression

Problem:
Changing calendar rendering repeatedly breaks task-block positioning.

Why it keeps happening:
Calendar UI and scheduling state are coupled inside the same widget.

Recurring Fix:
Separate calendar presentation from schedule state and consume a stable
calendar view model.

Permanent Action:
Refactor the calendar boundary before adding more rendering features.
```

Before testing a new feature:

1. Read `repeated bugs.md`.
2. Identify relevant recurring failure patterns.
3. Add regression tests where applicable.
4. Confirm the current change does not reproduce them.

After V1, perform a dedicated repeated-bug review.

---

# 8. Current Status — What Is Already Done

Everything below is **complete** and is **not** part of the remaining plan. Do not redo it.

| Area | Status | Where it lives |
|---|---|---|
| Product + architecture documentation (old Phase 0) | ✅ Done | `idea.md`, `architecture.md`, `database_schema.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`, `DESIGN.md`, `Diagrams_and_Architecture/01–19` |
| Repository + Flutter project setup (old Phase 1, client half) | ✅ Done | `mobile/` — Flutter 3.44, Riverpod, go_router, dio, `supabase_flutter`, `flutter_secure_storage`, bundled fonts, tests |
| Flutter UI — all 21 Stitch screens (S01–S21) | ✅ Done | `mobile/lib/features/*` — working end to end on **fixture data** |
| Backend + database folder skeleton | ✅ Done | `backend/` (§10), `supabase/` |
| Env files | ✅ Done | `backend/.env` (git-ignored, **you fill the values**), `backend/.env.example`, `mobile/env/dev.json` (git-ignored), `mobile/env/example.json` |

**From here on, the plan is backend work only.** Each phase builds one backend capability and then replaces the matching Flutter fixture with the real API (a small, mechanical "wire the client" step — no UI design work).

## 8.1 Fixture seams the backend replaces

The Flutter app already reads all data through repository interfaces. Each phase swaps one provider; screens do not change.

| Flutter provider (fixture today) | Replaced in |
|---|---|
| ~~Auth buttons → skip to onboarding~~ — replaced by `SupabaseAuthRepository` + router redirect (`feature/auth-foundation`) | Phase 1 ✅ |
| `onboardingControllerProvider` (in-memory draft) | Phases 1–5 (persisted per entity), submitted in Phase 8 |
| ~~`goalsRepositoryProvider` → `FixtureGoalsRepository`~~ — replaced by `ApiGoalsRepository` (fixture now lives in `mobile/test/support`) | Phase 3 ✅ (steps/resources Phases 4–5) |
| ~~`taskRepositoryProvider` → `FixtureTaskRepository`~~ — replaced by `ApiTaskRepository` + `ApiFocusRepository` (fixture now lives in `mobile/test/support`) | Phase 7 ✅ |
| ~~`planRepositoryProvider` → `FixturePlanRepository` (S10–S13, S20–S21)~~ — replaced by `ApiPlanRepository` (`/onboarding/complete`, `/jobs/{id}`, `/schedule*`; fixture now lives in `mobile/test/support`) | Phase 8 ✅ |
| ~~Focus timer local state (S18) → session records (S19)~~ — backed by `focusSessionProvider` + `/api/v1/focus-sessions` | Phase 7 ✅ |
| Every remaining `shortcut:` comment (`grep -rn "shortcut:" mobile/lib`) | The phase named in that comment, **translated with §8.3** |

## 8.3 Old → new phase numbers

Code comments, `context.md` and `PROGRESS.md` written before 2026-12-03 use the **old** numbering. Translate with this table (old Phase 0–1 are done; old Phase 24 moved to post-V1):

| Old | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 31 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **New** | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | post-V1 | 23 | 24 | 25 | 26 | 27 | 28 | 29 |

Example: `// shortcut: … (PLANNING.md Phase 9)` on the scheduler means **new Phase 8**. Update a comment's number when you touch that code.

## 8.2 Screens that do not exist yet (Wave 2)

Some backend phases need a screen that was never designed in Stitch. These are flagged **[needs Wave 2 UI]** in the phase where they are first required; design them with `DESIGN.md` before that phase's client wiring:

```text
Email sign-in / sign-up form          → built (/auth/email)
Settings / Profile (account, sign-out, delete account) → built (Settings tab)
Manual fixed-commitment entry sheet   → built (S05 "Add manually", Phase 2)
Resources tab (library)               → built (Resources tab; add/edit sheets in Phase 5)
Planning preferences editors (Settings rows exist) → Phase 10
Voice input sheet                     → Phase 12
Timetable extraction review           → Phase 13
Roadmap AI proposal review            → Phase 14
Integrations connect flows (Settings rows exist) → Phases 15–19
Notifications center (Settings row exists) → Phase 20
```

---

# 9. Backend Decisions (resolving the documents)

The documents agree on the architecture but differ in a few concrete choices. These are the decisions in force; change one only through §1's classification rule.

| # | Topic | Decision | Source / reason |
|---|---|---|---|
| B1 | Code layout | **Modular monolith, one package per module**: `app/modules/<module>/{router,schemas,service,domain,repository,models}.py` — create a file only when needed | Doc 05 §7–8, doc 06 §16–17, §40–44 (supersedes the layered tree in `architecture.md` §7 / API spec §119) |
| B2 | Migrations | **Supabase CLI SQL migrations** in `supabase/migrations/` are the single source of schema, RLS policies and triggers. SQLAlchemy models mirror them; no Alembic | One migration system; RLS is SQL anyway (`database_schema.md` §62–66) |
| B3 | DB access | SQLAlchemy 2.x async + asyncpg through the Supabase **pooler** (`DATABASE_URL`, port 6543, disable prepared-statement cache); migrations run through the Supabase CLI | `database_schema.md` §58, §77–78 |
| B4 | Background jobs | **Postgres-backed job table** (`jobs`) claimed with `SELECT … FOR UPDATE SKIP LOCKED` by a separate worker process (same codebase, `app/workers/`). No Redis/Celery | `architecture.md` §4, doc 08 §15–16 (PostgreSQL authoritative) |
| B5 | Auth verification | FastAPI verifies the Supabase access token (JWT) itself: signature via the project **JWKS** (cached, refetched on unknown `kid`), `exp`, `aud=authenticated`, `iss`. `user_id = sub`. HS256 secret only if the project still uses legacy keys | Security doc 14 §11–13, API spec §7–10 |
| B6 | AI providers | **Gemini** (structured extraction, vision) and **Groq** (fast/cheap text, Whisper speech-to-text) behind one `AIProvider` interface; model ids from env | Doc 13 §8–11 |
| B7 | Notifications | **No Firebase.** Supabase only. Notifications are created server-side (in-app notification center, fetched via API / Supabase Realtime while the app is open) plus **local** device reminders scheduled by the app. Remote push while the app is closed is **out of scope** (on Android it requires FCM) | Team decision; replaces FCM in docs 15–16 |
| B8 | Rate limiting | In-process limiter per route category (reads / writes / AI / uploads / schedule generation / OAuth); per-user key from JWT `sub`. Redis only when running >1 API instance makes it necessary | API spec §135 |
| B9 | Python tooling | Python 3.12, `uv`, `pyproject.toml`, `ruff` (lint+format), `mypy`, `pytest` + `pytest-asyncio`, `httpx` | CODE_GUIDELINES |
| B10 | Time | All instants `timestamptz` in UTC; user timezone (IANA) on `profiles`; recurrence and "today" computed in the user's timezone in one shared module | `architecture.md` §14 |
| B11 | Supabase keep-alive | An external scheduler calls read-only `GET /ready`; never a write endpoint or fake rows | API spec §29, §178 |
| B12 | Hosting | API and worker as two containers from one image (Railway/Render); Supabase managed | `architecture.md` §73, doc 09 |

---

# 10. Backend Folder Structure (created)

```text
backend/
├── .env                 ← git-ignored, real values (you fill it)
├── .env.example         ← committed, names + comments only
├── app/
│   ├── core/            config (pydantic-settings), auth (JWT/JWKS), database, errors, logging, request context, rate limit
│   ├── shared/          shared kernel only: ids, time, pagination, typed errors (doc 06 §40–43) — no business logic
│   ├── api/v1/          router aggregation, /health, /ready
│   ├── workers/         worker entrypoint (job claim loop)
│   └── modules/
│       ├── profile/            ├── onboarding/        ├── goals/
│       ├── roadmaps/           ├── resources/         ├── tasks/
│       ├── availability/       ├── calendar/          ├── weekly_targets/
│       ├── progress/           ├── focus_sessions/    ├── notifications/
│       ├── scheduling/engine/  ├── rescheduling/      ├── dashboard/
│       ├── ai/{providers,prompts,schemas}/            ├── timetable_import/
│       ├── files/              ├── audit/             ├── jobs/
│       └── integrations/providers/{google_calendar,github,notion,youtube}/
├── tests/{unit,integration,contract,security,e2e,fixtures}/
└── scripts/
supabase/
├── migrations/          ← all schema, RLS, triggers (B2)
├── seed/                ← dev seed data only
└── tests/               ← RLS tests (pgTAP)
mobile/env/
├── dev.json             ← git-ignored public client config
└── example.json
```

Module dependency rule (doc 06 §8–11): routers → services → domain/repository. A module calls another module **only through its service interface**. The scheduler and AI never query the database directly; they receive a `PlanningContext` / AI context built by services.

---

# 11. Environment and Secrets

## 11.1 Files

| File | Holds | Committed? |
|---|---|---|
| `backend/.env` | All backend secrets and config for local development | **No** (git-ignored) |
| `backend/.env.example` | Variable names + comments | Yes |
| `mobile/env/dev.json` | **Public** client config only: `API_BASE_URL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `GOOGLE_WEB_CLIENT_ID`, `GOOGLE_IOS_CLIENT_ID` | **No** (git-ignored) |
| `mobile/env/example.json` | Same keys, empty | Yes |

Run Flutter with `flutter run --dart-define-from-file=env/dev.json`. Staging/production values live in the hosting platform's secret manager and in GitHub Actions secrets — never in files.

## 11.2 Never in Flutter

`SUPABASE_SERVICE_ROLE_KEY`, `DATABASE_URL`, `GEMINI_API_KEY`, `GROQ_API_KEY`, any OAuth **client secret**, `TOKEN_ENCRYPTION_KEY`, `OAUTH_STATE_SIGNING_KEY`, `INTERNAL_API_TOKEN`, `YOUTUBE_API_KEY`. AI calls always go Flutter → FastAPI → provider.

## 11.3 Per-environment rule

One Supabase project per environment (development, staging, production; `test` may use the development project or a local Supabase). Never reuse production keys locally. Rotate a key immediately if it is ever committed (create → configure → deploy → verify → revoke).

---

# 12. Authentication and Session Design (Phase 1 reference)

## 12.1 Google sign-in — one-time setup

1. **Google Cloud Console** → create OAuth clients:
   - **Web application** client → its Client ID + Secret go into **Supabase → Authentication → Providers → Google**. The same Web Client ID is the Flutter `GOOGLE_WEB_CLIENT_ID` (`serverClientId`).
   - **Android** client → package `com.kairon.kairon` + SHA-1 of the debug keystore (and later the release/Play signing key).
   - **iOS** client → bundle id; its id is `GOOGLE_IOS_CLIENT_ID`.
2. **Supabase → Google provider**: enable; add the Android and iOS client IDs to the authorized client IDs list (needed for ID-token sign-in).
3. **Supabase → URL configuration**: add the app deep link `com.kairon.kairon://login-callback` (password-reset links / OAuth redirects).

## 12.2 Flow

```text
Flutter: google_sign_in (native) → Google ID token (+ access token)
   ↓
supabase.auth.signInWithIdToken(provider: google, idToken, accessToken)
   ↓
Supabase session (access JWT ~1h + rotating refresh token)
   ↓
Every API call: Authorization: Bearer <access JWT>   (dio interceptor)
   ↓
FastAPI: verify JWT via JWKS (B5) → user_id = sub → ownership checks
```

- **Email**: Supabase email + password (`signUp` with email confirmation, `signInWithPassword`, `resetPasswordForEmail`) from the email sign-in / sign-up form (built — `/auth/email`).
- **Session storage**: `supabase_flutter` persists the session; configure its storage with `flutter_secure_storage` so refresh tokens are not in plain shared preferences.
- **Refresh**: `supabase_flutter` auto-refreshes. The dio interceptor also handles a `401`: refresh once → retry once → if refresh fails, sign out and route to `/auth` (doc 12 §8).
- **Routing**: `go_router` `redirect` listens to `onAuthStateChange`: no session → `/welcome`; session but `profile.onboarding_completed = false` → onboarding; else `/today`. This replaces the Splash `shortcut:`.
- **Sign-out**: `supabase.auth.signOut()` (revokes the refresh token) + clear local caches.
- **Profile creation**: a `security definer` trigger on `auth.users` insert creates the `profiles` row (idempotent). `GET /api/v1/profile` also upserts defensively.
- **Account deletion**: `DELETE /api/v1/account` deletes app data in one transaction, then deletes the auth user with the service-role admin API.
- **Calendar is separate**: "Continue with Google" grants identity only. Google Calendar access (Phase 15) uses its **own** server-side OAuth flow and stored, encrypted refresh token. Never reuse the sign-in provider token for Calendar.

---

# 13. API and Schema Additions Required by the Built Screens

The finished UI needs capabilities missing from `API_SPECIFICATION.md` §118 and `database_schema.md`. Add each to those documents **in the phase that builds it, before coding** (§1 rule — these are implementation details already covered by IDEA.md):

| Need (screen) | Endpoint(s) | Table(s) | Phase |
|---|---|---|---|
| Onboarding status + domains (S01, S04) | `GET/PATCH /profile` (`onboarding_completed`, `domains[]`, `timezone`) | `profiles` columns | 1 |
| Account deletion / data export (Settings) | `DELETE /account`, `GET /account/export` | — | 1 |
| Generic job status (S10, imports, AI) | `GET /jobs/{id}` | `jobs` | 1 (table), 8 (first use) |
| Task checklist (S16–S18) | `GET/POST/PATCH/DELETE /tasks/{id}/checklist[/{item_id}]` | `task_checklist_items` | 7 |
| Focus sessions (S18–S19) | `POST /focus-sessions`, `POST /focus-sessions/{id}/pause|resume|finish`, `PATCH /focus-sessions/{id}` (note) | `focus_sessions` | 7 |
| Onboarding submit (S09 → S10) | `POST /onboarding/complete` (idempotent, transactional) → starts generation job | — | 8 |
| Schedule runs + explanations (S10, S12 banner, S19–S21 "What changed?") | `GET /schedule/runs/{id}`, `GET /schedule/changes?since=` | `schedule_runs`, `schedule_changes` | 8–9 |
| Files (S05, S07 imports) | `POST /files` (signed upload), `GET /files/{id}` | `files` | 13 |
| AI proposals (voice, timetable, roadmap) | `GET /ai/proposals/{id}`, `POST …/confirm|reject` | `ai_proposals` | 12–14 |
| Notification preferences | `GET/PATCH /settings/notifications` | `notification_preferences` | 20 |

---

# 14. Rules Applied in Every Backend Phase

## 14.1 Definition of done (per phase)

```text
Migration (supabase/migrations) with constraints + indexes + RLS policies
SQLAlchemy models mirroring the migration
Pydantic create/update/response schemas (strict, size-limited)
Service with business rules + repository with owned queries
Router under /api/v1 using the standard envelope + error codes
OpenAPI updated; API_SPECIFICATION.md / database_schema.md updated if the contract changed
Tests: unit (domain/service), integration (real Postgres), contract, security (IDOR/RLS)
Flutter: fixture provider replaced by an API repository; loading / error / empty states verified on the emulator
context.md entry; PROGRESS.md updated; repeated bugs.md if a pattern appeared
```

## 14.2 Security checklist (every endpoint)

```text
Authenticated? (JWT verified per B5)          Owner check on every id (IDOR/BOLA)
Never trust user_id from the client             RLS policy on every user-owned table
Input size + type limits (Pydantic)             Parameterized queries only (no string SQL)
Rate-limit category assigned (B8)               Error envelope — no stack traces, SQL or provider errors
No secrets/tokens/PII in logs                   Audit log for sensitive actions
External URLs: http(s) only + SSRF guard        Service-role key used only in workers/admin paths
```

## 14.3 Scalability checklist

```text
Stateless API (no local files, no in-memory user state)    Paginate every list (cursor)
Indexes for user_id + every filter/sort column             No N+1 (batch loads)
Short transactions; never hold one across an external call  Slow work → jobs table (B4)
Idempotency keys on POSTs that create or trigger work       Timeouts + bounded retries on every provider call
Optimistic concurrency (version column) on mutable state    Query only the needed window (e.g., one week of blocks)
```

## 14.4 Git checklist

```text
Branch: feature/<phase-slug> from test (fix/<name> for fixes)
Small conventional commits: feat(scope) / fix / test / docs / chore / refactor
Run locally: ruff, mypy, pytest, flutter analyze, flutter test
Update context.md (+ PROGRESS.md) before merge
Merge feature → test (PR with §49 template); test → dev for manual validation; dev → main only after approval
Never commit backend/.env or mobile/env/dev.json
```

---

# 15. Backend Phase Roadmap

```text
Phase 1  Backend foundation + Supabase + Authentication + Profile
Phase 2  Fixed schedule + availability
Phase 3  Goals
Phase 4  Roadmaps + roadmap items
Phase 5  Resources
Phase 6  Weekly targets
Phase 7  Tasks + checklist + focus sessions + progress
Phase 8  Scheduler V1 + onboarding submit + generation job
Phase 9  Dynamic rescheduling + change explanations
Phase 10 Minimum viable day + planning preferences
Phase 11 Offline cache + sync queue
Phase 12 Voice input (Groq speech-to-text + structured extraction)
Phase 13 Timetable image/PDF import (Gemini vision)
Phase 14 AI roadmap extraction + planning assistant
Phase 15 Google Calendar
Phase 16 GitHub
Phase 17 n8n automation
Phase 18 Notion
Phase 19 YouTube
Phase 20 Notifications (in-app + local, no Firebase)
Phase 21 Personalization
Phase 22 Analytics + dashboard
Phase 23 Caching + performance
Phase 24 Production security hardening
Phase 25 Observability
Phase 26 Background job scaling
Phase 27 Full integration on test
Phase 28 Manual validation on dev
Phase 29 Production release
Post-V1  Shared workspaces, repeated-bug analysis
```

The order follows the original dependency rule (§52 below): no scheduler before tasks and availability, no AI extraction before the structured models exist, no calendar sync before the internal calendar model, no personalization before execution data.

---

# 16. Phase 1 — Backend Foundation, Supabase, Authentication and Profile

**Goal:** a running FastAPI service connected to Supabase, real Google/email sign-in in the app, and an authenticated `profile`.
**Branch:** `feature/auth-foundation` (create `test` and `dev` from `main` first, and protect `main`/`dev` on GitHub).
**Docs to read:** security 14 §11–20, doc 12 §7–9, doc 03 §5–7 and §52–54, API spec §7–16, §26–31, §133–136, §172–176, §12 of this plan.

## Step 1.1 — Supabase projects
- Create the **development** Supabase project (staging/production later, Phase 27–29). Fill `backend/.env` (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `DATABASE_URL`, `TOKEN_ENCRYPTION_KEY`, `OAUTH_STATE_SIGNING_KEY`) and `mobile/env/dev.json`. Migrations use the Supabase CLI link, not an env var.
- Install the Supabase CLI; `supabase init` (generates `supabase/config.toml`), `supabase link`.
- Create the private storage bucket `user-uploads` (no public access).

## Step 1.2 — FastAPI skeleton
- `pyproject.toml` (B9), `app/main.py`, `core/config.py` (pydantic-settings reading `.env`; app refuses to start if a required secret is missing).
- `core/database.py`: async engine through the pooler (B3), session-per-request dependency.
- Standard response envelope + error codes (API spec §13–16), request-ID middleware (§12), structured JSON logging without tokens/PII.
- `GET /health` (process up) and `GET /ready` (DB reachable) — read-only (B11).
- CORS: explicit allow-list from env; security headers (API spec §170).
- In-process rate limiter wired with categories (B8).
- `Dockerfile` (single image: `api` and `worker` commands).

## Step 1.3 — Authentication verification
- `core/auth.py`: JWKS fetch + cache, verify signature/`exp`/`aud`/`iss`, expose `current_user` dependency (`user_id = sub`). Reject missing/invalid/expired tokens with `401 AUTH_REQUIRED` / `AUTH_INVALID`.
- Every protected router depends on `current_user`; no endpoint accepts `user_id` in a body or query.

## Step 1.4 — Database baseline (migration `0001_profiles`)
- `profiles` (id = `auth.users.id`, display_name, timezone, domains, onboarding_completed, preferences jsonb, created_at, updated_at).
- Trigger: create profile on `auth.users` insert.
- RLS enabled; policy `user_id = auth.uid()` for select/update.
- `audit_logs` and `jobs` tables (used from Phase 8 onward; created now so foundations are stable).

## Step 1.5 — Profile + account APIs
- `GET /api/v1/profile` (upsert-safe), `PATCH /api/v1/profile` (timezone validated as IANA; domains from the fixed `LifeDomain` set).
- `DELETE /api/v1/account` and `GET /api/v1/account/export` (§13).

## Step 1.6 — Wire the client
- Configure Google sign-in per §12.1; `supabase_flutter` init from `env/dev.json` with secure-storage session persistence.
- S03 "Continue with Google" → `signInWithIdToken`; "Continue with email" / "Create an account" → the built email form calls `signInWithPassword` / `signUp`; "Forgot password?" → `resetPasswordForEmail`.
- `core/networking/api_client.dart` (dio): base URL, bearer token, request id, timeouts, 401 refresh-and-retry-once, error-envelope mapping.
- Router redirect by session + `onboarding_completed` (replaces Splash/Auth `shortcut:`s). S04 domains saved via `PATCH /profile`.
- Settings → Sign out and Delete account (built) call `signOut()` and `DELETE /account`; replace `FixtureAuthRepository` with a Supabase implementation.

### Quality gate
Test: Google sign-in on emulator, email sign-in, sign-out, session restore after app restart, expired access token refresh, revoked refresh token → sign-in screen, unauthenticated API call → 401, forged/expired/wrong-audience JWT → 401, cross-user profile access impossible (API and RLS), rate limit on auth-adjacent endpoints, `/ready` with DB down.
Security: no tokens in logs, refresh token in secure storage, service-role key absent from the client build (`grep` the APK), CORS allow-list.

### Consistency review
Flutter auth state, FastAPI auth dependency, RLS policies, profile trigger and env configuration agree; no endpoint trusts a client-supplied owner id.

### Git gate
`context.md`, `PROGRESS.md`, merge `feature/auth-foundation` → `test`.

---

# 17. Phase 2 — Fixed Schedule and Availability

**Goal:** the user's fixed commitments and available windows exist server-side and the scheduler can read free time.
**Docs:** `database_schema.md` §21–24, doc 10 §35–41, doc 11 §29–33, `architecture.md` §24–25.

1. Migration: `availability_rules` (weekday, start/end local time, kind: available/blocked/sleep, effective dates), `calendar_events` (title, start/end, recurrence rule, is_fixed, source=manual|import|google, external_id unique per user+source). Check constraints (end > start), indexes `(user_id, start_at)`, RLS.
2. Recurrence stored as rules, expanded on read for a requested window only (never thousands of rows).
3. Availability calculation in `availability/domain.py`: fixed events + rules → free windows for a date range in the user's timezone (B10), deterministic.
4. Conflict detection: overlapping fixed events, invalid ranges, impossible recurrence → `SCHEDULE_CONFLICT` with details.
5. APIs: `/availability` CRUD, `/calendar/events` CRUD + `GET /calendar/events?from&to`.
6. **Wire the client:** S05 "Add manually" → commitment entry **[needs Wave 2 UI: manual entry sheet]**; S09 "Fixed Schedule" card reads real commitments; S12/S13 fixed blocks come from the API in Phase 8.

**Quality gate:** recurrence, overlaps, timezone + DST boundaries, midnight crossings, weekly recurrence, availability generation, conflict detection, ownership, constraints; malformed recurrence, oversized input; performance of a one-week query with large event sets.
**Consistency:** fixed events stay fixed; timezone handling lives in one module; no scheduling logic outside the scheduler.
**Git:** `feature/fixed-schedule` → `test`, context + progress updated.

---

# 18. Phase 3 — Goals

**Goal:** goals persisted and owned; S06, S14, S15 header read/write real data.
**Docs:** `database_schema.md` §12, doc 11 §11–13, API spec §32–36.

1. Migration `goals` (title, description, category from generic domains, target_date, priority low/normal/high, status active/planned/completed/paused/archived, timestamps). Indexes `(user_id, status)`, RLS.
2. Goal state machine in `goals/domain.py` (doc 11 §13); archive = soft delete.
3. APIs: `/goals` CRUD + filters `status`, cursor pagination.
4. **Wire the client:** replace `FixtureGoalsRepository` (goal list/header/status), S06 add/remove goals, S14 filters, S15 Edit/Pause/Archive (Archive replaces its `shortcut:`).

**Quality gate:** CRUD, validation (dates, priority, category), deletion/archive, IDOR, malformed requests, empty states. **Consistency:** categories stay generic, no hard-coded personal roadmap (§4.5). **Git:** `feature/goals`.

---

# 19. Phase 4 — Roadmaps and Roadmap Items

**Goal:** goal → roadmap → ordered items with prerequisites; S07 description stored; S15 steps and S16 step detail real.
**Docs:** `database_schema.md` §13–14, doc 11 §14–17, API spec §37–45.

1. Migrations `roadmaps` (goal_id, title, description ≤ 400 chars from S07) and `roadmap_items` (roadmap_id, parent_id nullable, position, title, estimate_minutes, status, target_date), `roadmap_item_prerequisites`. Unique `(roadmap_id, position)`; RLS via owner.
2. Reorder endpoint with gap-free positions; cycle prevention on prerequisites (graph check in domain).
3. Step completion updates roadmap progress (derived, not stored twice).
4. APIs per API spec §37–45.
5. **Wire the client:** S07 "Add roadmap" persists; S15 step toggle/Add step **[needs Wave 2 UI: add/edit step dialog]**; S16 Edit/Skip/Delete step (Delete needs confirm dialog).

**Quality gate:** CRUD, ordering, cycle prevention, deep/malicious nesting payloads, large roadmaps, progress updates, IDOR. **Consistency:** roadmap stays separate from the schedule. **Git:** `feature/roadmaps`.

---

# 20. Phase 5 — Resources

**Goal:** resources linked to goals/roadmap items/tasks; S08, S15, S16, S17, S18 resource rows real; external links open safely.
**Docs:** `database_schema.md` §15, §114, API spec §46–50, §128–129.

1. Migration `resources` (title, url, type course|book|docs|video|website|article, provider, progress_percent, metadata jsonb small) + link tables to goals/roadmap items/tasks; RLS.
2. URL validation: http(s) only, length limit, normalized host; no server-side fetching yet (SSRF guard ready for Phase 19).
3. APIs: `/resources` CRUD + filter by goal/type.
4. **Wire the client:** S08 add/remove persists; "Add link" sheets **[needs Wave 2 UI]**; open external URLs with `url_launcher` (http/https only); Resources tab (built) reads the API.

**Quality gate:** URL validation, `javascript:`/`file:`/`intent:` rejection, oversized metadata, script content in titles rendered as text, IDOR. **Git:** `feature/resources`.

---

# 21. Phase 6 — Weekly Targets

**Goal:** measurable weekly targets per goal whose progress is computed from real completed work.
**Docs:** `database_schema.md` §28, doc 17 §14, API spec §84–86.

1. Migration `weekly_targets` (goal_id, week_start in user timezone, metric minutes|sessions|items, target_value); unique `(user_id, goal_id, week_start, metric)`.
2. Progress computed from progress records (Phase 7) — never a manually maintained counter.
3. APIs per API spec §84–86.
4. **Wire the client:** S21 "This week" summary and S15 pacing line read targets.

**Quality gate:** week boundaries per timezone, partial completion, duplicate prevention, authorization. **Consistency:** targets summarize work, never duplicate tasks. **Git:** `feature/weekly-targets`.

---

# 22. Phase 7 — Tasks, Checklist, Focus Sessions and Progress

**Goal:** the execution layer: tasks with effort model, checklists, real focus sessions, and progress records. S16, S17, S18, S19 become real.
**Docs:** `database_schema.md` §16–20, §29–30, doc 11 §20–28, doc 17 §8–16, API spec §51–63, §87–90, §13 of this plan.

1. Migrations: `tasks` (goal/roadmap item links, estimate_minutes, remaining_minutes, actual_minutes, priority, deadline, status todo|in_progress|completed|skipped|cancelled, preferred_time, energy, version), `task_dependencies` (no cycles), `task_checklist_items`, `focus_sessions` (task_id, schedule_block_id nullable, started_at, paused_total, finished_at, planned_minutes, note), `progress_records`, `activity_records`.
2. Effort model: original estimate, remaining, actual — kept consistent in the task service (single place).
3. Focus session lifecycle: start → pause/resume (server timestamps; client timer stays wall-clock based) → finish writes a progress record and updates remaining effort in one transaction; idempotent finish.
4. APIs per API spec §51–63 and §13 additions (checklist, focus sessions).
5. **Wire the client:** replace `FixtureTaskRepository`; S17 checklist add/toggle; S18 pause/finish call the API; S19 summary reads the finished session; session note saved.

**Quality gate:** CRUD, complete/partial/skip, remaining effort math, dependency enforcement, concurrent updates (version conflict → 409), double-finish idempotency, IDOR, pagination. **Consistency:** progress is observation, not plan (doc 17 §3). **Git:** `feature/tasks-focus`.

---

# 23. Phase 8 — Scheduler V1, Onboarding Submit and Generation Job

**Goal:** a deterministic Python scheduler produces the real plan; S10 shows real job stages; S11, S12, S13, S21 read real schedule blocks.
**Docs:** `architecture.md` §15–21, doc 05 §30–35, doc 11 §34–56, doc 03 §12–15, doc 08 (jobs), API spec §73–83, §146–148, `database_schema.md` §25–27, §72–73.

1. Migrations: `schedule_runs` (status, reason, horizon, input hash, created_at), `schedule_blocks` (run_id, task_id, start/end, kind fixed|buffer|session, status upcoming|current|completed|missed, locked), `schedule_changes` (run_id, block_id, before/after, reason). Index `(user_id, start_at)`.
2. `POST /onboarding/complete` (idempotency key): validates the draft, creates goals/roadmap/resources/tasks in one transaction, sets `onboarding_completed`, enqueues a `schedule.generate` job → returns `job_id`.
3. Worker (B4): claim loop, heartbeat, retries with backoff, dead-letter state; job stages map 1:1 to S10's five `GenerationStage`s.
4. Scheduler engine (`scheduling/engine/`): `PlanningContext` built by services → free slots → hard-constraint validator → deterministic task scoring (deadline, priority, remaining effort, dependencies, overdue — no LLM) → slot suitability → allocation with splitting → validate again → persist the run atomically.
5. APIs: `POST /schedule/generate`, `GET /schedule/runs/{id}`, `GET /schedule?from&to`, `GET /jobs/{id}`, block lock/unlock.
6. **Wire the client:** replace `FixturePlanRepository`; S09 "Create my plan" → onboarding submit; S10 polls job stages; S11/S12/S13/S21 from `GET /schedule`.

**Quality gate (extensive):** fixed commitments, availability, deadlines, priority, dependencies, splitting, empty availability, overload, impossible deadlines, timezone/midnight, determinism (same input → same output), repeated generation, transaction safety, generation rate limit, latency for large task sets. Property tests for scheduler invariants (doc 19 §33–35).
**Consistency:** no scheduling decision in Flutter or prompts; one responsibility per layer (database → context → availability → constraints → scoring → allocation → validation → persistence → UI).
**Git:** `feature/scheduler-v1`; document algorithm, limits and test results in `context.md`.

---

# 24. Phase 9 — Dynamic Rescheduling and Change Explanations

**Goal:** missed/partial/finished sessions, new tasks and deadline changes re-plan only the affected future, and the app explains what moved (S12 banner, S19 "Plan updated", S20 "What changed?", S21).
**Docs:** `architecture.md` §19, doc 05 §36–38, doc 07 §28–30, §46–47, doc 12 §15–19, API spec §78–83.

1. Block actions: `complete`, `miss`, `partial` (minutes done) → update task effort → enqueue `schedule.reschedule` for the smallest affected horizon.
2. Rescheduler reuses the scheduler engine (no duplicate logic); locked and fixed blocks never move; completed history never changes.
3. Every moved block writes a `schedule_changes` row with a human-readable reason; `GET /schedule/changes?since=` feeds the UI.
4. Stale-schedule protection: block mutations carry the run version; stale → 409 and the client refetches.
5. **Wire the client:** S12/S20 banners and adjustment lists from changes; S13 Move/Adjust/Reschedule window and S17 "Reschedule window" (replace their `shortcut:`s); S11 "Adjust plan".

**Quality gate:** missed, partial, new task, moved deadline, unexpected fixed event, reduced/increased availability, overload, impossible deadline, repeated rescheduling, idempotency, concurrent updates/races, recalculation scope. **Git:** `feature/dynamic-rescheduling`.

---

# 25. Phase 10 — Minimum Viable Day and Planning Preferences

1. Profile preferences: minimum/normal/deep-work day minutes, preferred session length, breaks, latest work time, sleep window.
2. Preferences feed soft scoring only; overloaded days report unscheduled work explicitly.
3. **Wire the client:** Settings → Planning preferences rows (built) get their editors.

**Quality gate:** conflicting/impossible settings, defaults, overload reporting, determinism. **Git:** `feature/planning-preferences`.

---

# 26. Phase 11 — Offline Cache and Sync Queue (client + API support)

**Docs:** doc 18 (whole), `architecture.md` §38.

1. API support: `version` columns + conditional updates (`If-Match`/version field), idempotency keys on mutations, `updated_since` pull cursors on today/tasks/schedule.
2. Client: local store (SQLite, e.g. drift) for today's schedule, recent tasks, preferences; pending-mutation queue with ordering and retries; offline indicator ("Offline · Last synced …"); conflict handling per doc 18 §20–24 (server authoritative, completion conflicts merge safely).
3. No secrets in local storage; sign-out clears it.

**Quality gate:** offline launch/read, offline completion, reconnect, duplicate sync, conflicts, partial failure, stale cache. **Git:** `feature/offline-sync`.

---

# 27. Phase 12 — Voice Input

**Docs:** doc 13 (AI), `architecture.md` §29–31, API spec §99–100, §131, doc 08 §44–45.

1. `ai/providers/`: Groq adapter (Whisper STT, fast LLM) and Gemini adapter behind `AIProvider` (B6); model router from env; timeouts, retries, per-user daily budget (config default in `core/config.py`).
2. `POST /ai/voice/transcribe` (size/duration limits, audio not stored unless required) → `POST /ai/voice/parse` → schema-validated **proposal** in `ai_proposals` → confirm/reject endpoints. Nothing is saved before confirmation.
3. Prompt-injection defences: user text as data only, strict output schema, validation layers (doc 13 §20–24).
4. **Wire the client:** S07 "Voice draft"; voice input sheet with Idle → Listening → Processing → Preview → Confirm **[needs Wave 2 UI]**; microphone permission states.

**Quality gate:** noisy/empty/long transcripts, ambiguous times, malicious prompt content, schema violations, provider failure/timeout fallback, cost limits. **Git:** `feature/voice-input`.

---

# 28. Phase 13 — Timetable Image/PDF Import

**Docs:** doc 03 §19, §33, §42, doc 14 §34–40, API spec §101–106, §130, `database_schema.md` §70–71.

1. Migrations `files` (owner, storage_path, mime, size, sha256, status) and `timetable_imports` (file_id, status, extracted events jsonb, errors).
2. Upload via signed URL to the private bucket; validate size (config default, 10 MB), MIME sniffing + extension, safe generated names; no public URLs.
3. Job `timetable.extract`: Gemini vision → structured events → validation + conflict check against Phase 2 data → proposal; dedupe by file hash (don't re-send the same file to the model).
4. Confirm writes `calendar_events` (source=import) in one transaction; reject discards.
5. **Wire the client:** S05 "Import timetable" (replaces its `shortcut:`); extraction review screen **[needs Wave 2 UI]**.

**Quality gate:** valid/invalid/oversized/corrupt files, content-type spoofing, path traversal, ambiguous or overlapping classes, extraction failure, signed URL expiry, unauthorized file access. **Git:** `feature/timetable-import`.

---

# 29. Phase 14 — AI Roadmap Extraction and Planning Assistant

**Docs:** doc 13 §26–35, API spec §94–98, doc 12 §31–32.

1. `POST /ai/extract-roadmap` (text from S07, or a Phase 13 file) → job → validated proposal (stages, items, dependencies, estimates, resources) → user review → transactional create via Phase 4–5 services; dedupe items/resources.
2. `POST /ai/assistant`: answers with structured proposals only; any change goes through services + confirmation; the scheduler stays authoritative.
3. **Wire the client:** S07 "AI arranges into stages" + "Import existing roadmap"; proposal review screen **[needs Wave 2 UI]**.

**Quality gate:** vague/conflicting input, malformed output, prompt injection, oversized input, circular dependencies, duplicate items, cost and latency budget. **Git:** `feature/roadmap-ai`.

---

# 30. Phase 15 — Google Calendar Integration

**Docs:** doc 15 §11–29, doc 12 §24–25, §53, API spec §107–111, §132.

1. Migrations `integrations` (provider, status state machine, sync cursor, last_sync_at, error) and `integration_tokens` (encrypted with `TOKEN_ENCRYPTION_KEY`, never returned to clients).
2. OAuth connect/callback with signed `state` (`OAUTH_STATE_SIGNING_KEY`), PKCE, minimum scopes (separate from sign-in — §12.2), token refresh, revocation, disconnect deletes tokens.
3. Import external events as blocked `calendar_events` (source=google, unique external id) via sync job with cursor; export selected schedule blocks idempotently by provider event id.
4. Google outage never blocks local planning; sync errors surface on the integration record.
5. **Wire the client:** Settings → Integrations rows (built) start the connect flow.

**Quality gate:** OAuth, token expiry/refresh, revocation, reconnect, duplicate sync, changed/deleted external events, rate limits, outage, timezone. **Git:** `feature/google-calendar`.

---

# 31. Phase 16 — GitHub Integration

1. OAuth (minimum scopes), repository selection per goal, incremental activity sync job, normalized `activity_records` deduped by provider id.
2. Activity is evidence, never proof of learning (wording in API/UI).
3. **Wire the client:** S19 "GitHub activity" chip (replaces its `shortcut:`); Settings → Integrations.

**Quality gate:** revoked access, rate limits, duplicate activity, deleted repo, disconnect. **Git:** `feature/github`.

---

# 32. Phase 17 — n8n Automation

1. `/internal/*` endpoints authenticated with `INTERNAL_API_TOKEN`, not reachable from the client, rate-limited, idempotent.
2. First workflow: scheduled trigger → enqueue GitHub sync → activity update. Then calendar sync and weekly-review triggers. n8n only triggers jobs; business logic stays in FastAPI.
3. n8n credentials and execution data protected; workflow definitions versioned in `workflows/n8n/`.

**Quality gate:** webhook auth, duplicate execution harmless, invalid payloads, provider failures. **Git:** `feature/n8n`.

---

# 33. Phase 18 — Notion Integration

OAuth with minimum permissions; import selected pages/databases as resources/tasks via job; dedupe by provider id; sanitize imported content; app fully functional without Notion. **Quality gate:** disconnect, revoked access, duplicate imports, malformed content, outage. **Git:** `feature/notion`.

---

# 34. Phase 19 — YouTube Resource Integration

`GET /integrations/youtube/search` and metadata fetch with `YOUTUBE_API_KEY` server-side; cache stable metadata; enrich video/playlist resources (title, duration, item count); progress stays user-reported. **Quality gate:** invalid/private/deleted videos, quota limits, duplicate imports, cache behaviour. **Git:** `feature/youtube`.

---

# 35. Phase 20 — Notifications (no Firebase)

**Docs:** doc 16 (adapted by decision B7).

1. Migrations `notifications` (category, payload without secrets, deep link, read/dismissed, dedupe key, expires_at) and `notification_preferences` (per category + quiet hours).
2. Notification intents created by services/jobs via an outbox (doc 16 §42) with deduplication, frequency limits, quiet hours and timezone rules.
3. Delivery: in-app notification center (`GET /notifications`, read, dismiss) + Supabase Realtime subscription while the app is open; the app schedules **local** reminders (upcoming session, deadline) from the fetched schedule with `flutter_local_notifications`, re-scheduled after every plan change.
4. **Wire the client:** bell in the top bar, Notifications screen + preferences **[needs Wave 2 UI]**.
5. Known limit (B7): no remote push while the app is closed. Revisit only through §1 if needed.

**Quality gate:** permission states, disabled categories, duplicates, quiet hours, timezone, reschedule cancels stale local reminders, offline behaviour. **Git:** `feature/notifications`.

---

# 36. Phase 21 — Personalization

Derive bounded behavioural signals (actual session length, completion rate, estimate bias, typical work time) from progress data with minimum-evidence and recency rules (doc 17 §31–41); feed soft scoring only; every change is explainable and user-controllable; never overrides hard constraints. **Quality gate:** insufficient/misleading data, abnormal sessions, privacy, determinism. **Git:** `feature/personalization`.

---

# 37. Phase 22 — Analytics and Dashboard

`GET /dashboard` and `GET /progress/summary`: planned vs completed time, completion rate, goal progress, missed/rescheduled sessions, available vs used time — aggregated by jobs into derived tables, not computed on every request (doc 17 §23–30). Only charts that answer a planning question (DESIGN.md). **Quality gate:** date ranges, timezone, correctness, large datasets, cache invalidation, isolation. **Git:** `feature/analytics`.

---

# 38. Phase 23 — Caching and Performance

Measure first (API p95, scheduler latency, query plans with `EXPLAIN`); then indexes, query fixes, pagination and selective loading; cache only stable or expensive data with user-scoped keys; Redis only if multiple API instances require it. **Quality gate:** load tests, scheduler benchmarks, memory; cache keys can never cross users. **Git:** `feature/performance`.

---

# 39. Phase 24 — Production Security Hardening

Full audit before any external user: authentication, authorization on every endpoint (automated cross-user tests), RLS, secrets in source/history/CI logs, dependencies (`pip-audit`, `flutter pub outdated`), input validation, file uploads, AI prompt injection and schema bypass, OAuth (redirects, scopes, storage, revocation), CORS, error leakage, logging leakage, data isolation. Fix every critical/high finding before Phase 27. **Git:** `feature/security-hardening`.

---

# 40. Phase 25 — Observability

Structured logs correlated by request/job id, Sentry (`SENTRY_DSN`) for API, worker and Flutter, metrics for latency, error rate, scheduler duration, job failures and provider failures; health/readiness wired to the platform; failure drills (DB down, provider timeout, worker crash) visible without sensitive data. **Git:** `feature/observability`.

---

# 41. Phase 26 — Background Job Scaling

Separate worker pools per job type when load requires (AI, imports, sync, notifications); provider-specific concurrency limits; backpressure; stuck-job recovery via leases/heartbeats; dead-letter review. **Quality gate:** retry, duplicate execution, worker crash, timeout, poison job, provider outage. **Git:** `feature/job-scaling`.

---

# 42. Phase 27 — Full Integration on `test`

Create staging and production Supabase projects and deployments. On `test`: all unit/integration/contract/component tests, the critical E2E flow (register → onboard → fixed schedule → goal → roadmap → resource → weekly target → tasks → generate → partial completion → reschedule → new deadline → regenerate), regression suite, security suite, performance on realistic and synthetic data. Then the full system consistency review (IDEA, PLANNING, ARCHITECTURE, DATABASE_SCHEMA, API_SPECIFICATION, context, repeated bugs vs actual code). Merge `test` → `dev`.

---

# 43. Phase 28 — Manual Validation on `dev`

Each founding user signs in with Google, onboards with real timetable, goals, resources and deadlines, then deliberately misses a session, completes partially, adds a task, moves a deadline, adds a calendar event and disconnects an integration. Check UI states, accessibility, slow network, offline, restart, background/resume, local reminders. Any inconsistency goes back to its feature branch. Approve → `dev` → `main`.

---

# 44. Phase 29 — Production Release

Verify production Supabase, secrets, OAuth (release SHA-1 / Play signing key registered for Google sign-in), storage, AI keys, n8n; apply reviewed migrations; deploy the exact API/worker image that passed `dev`; build the release APK (internal) / AAB (Play); tag `v0.1.0`; smoke tests (auth, DB, generation, task creation, health, monitoring); record the release in `context.md`.

---

# 45. Out of Scope

## 45.1 Remote push notifications

Excluded by decision B7 (no Firebase). Revisit only through §1.

## 45.2 Shared workspaces

Post-V1 (original Phase 24): workspace model, explicit sharing, role-based access, personal schedules private by default.

---

# 46. Final Git Branch Model

The permanent branch structure is:

```text
                         ┌───────────────┐
                         │     main      │
                         │  PRODUCTION   │
                         └───────▲───────┘
                                 │
                              approved
                                 │
                         ┌───────┴───────┐
                         │      dev      │
                         │   STAGING     │
                         └───────▲───────┘
                                 │
                            integrated
                                 │
                         ┌───────┴───────┐
                         │     test      │
                         │ INTEGRATION   │
                         └───────▲───────┘
                                 │
                         feature completed
                                 │
               ┌─────────────────┼─────────────────┐
               │                 │                 │
               ▼                 ▼                 ▼
       feature/auth      feature/tasks     feature/scheduler
```

Rules:

```text
No direct main commits.
No direct dev commits for feature implementation.
No direct test commits for feature implementation.
Every feature has its own branch.
Every feature passes its feature-level gate.
Every feature is integrated into test.
test passes full automated integration.
test moves to dev.
dev is manually inspected.
dev moves to main.
```

---

# 47. Context Update Protocol

Before a feature branch is merged into `test`:

```text
1. Complete implementation.
2. Run feature tests.
3. Run security checks.
4. Run optimization checks.
5. Review entire feature.
6. Update context.md.
7. Update repeated bugs.md if applicable.
8. Commit context changes with the feature.
9. Push feature branch.
10. Open/merge PR into test.
```

This guarantees that the central context reflects the code that is entering integration.

---

# 48. Commit Convention

Use clear commits.

Examples:

```text
feat(auth): add Supabase session handling
feat(tasks): add task CRUD
feat(scheduler): implement slot allocation
fix(calendar): prevent duplicate event sync
test(scheduler): add deadline conflict cases
refactor(api): extract task service
docs(context): record calendar sync root cause
```

Avoid:

```text
update
changes
final
fix
working
stuff
```

---

# 49. Pull Request Requirements

Every PR must contain:

```text
Purpose
Changes
Files/modules affected
Testing performed
Security checks
Performance considerations
Database migration notes
Known limitations
```

For UI changes:

- screenshots/video where useful.

For API changes:

- request/response examples.

For scheduler changes:

- test scenarios and expected behavior.

---

# 50. Production Readiness Definition

The system is production-ready only when all of the following are true:

```text
[ ] Core features work
[ ] Unit tests pass
[ ] Integration tests pass
[ ] Component tests pass
[ ] E2E tests pass
[ ] Security tests pass
[ ] No critical vulnerabilities remain
[ ] Secrets are protected
[ ] Database migrations are reproducible
[ ] APIs are documented
[ ] Error handling is consistent
[ ] Logging is safe
[ ] Monitoring is active
[ ] Performance is acceptable
[ ] External integrations fail gracefully
[ ] Offline behavior is tested
[ ] Backups/recovery are considered
[ ] CI passes
[ ] dev manual testing passes
[ ] No direct main commits exist
[ ] context.md is updated
[ ] repeated bugs.md is updated
[ ] No junk/dead/debug code remains
[ ] No unexplained TODOs remain in release code
```

---

# 51. Definition of "Clean Code" for This Project

A clean implementation means:

```text
Correct
Readable
Minimal
Tested
Secure
Reusable where appropriate
Not duplicated
Not over-engineered
Observable
Documented
Consistent with architecture
```

We do **not** optimize for the smallest number of characters.

We optimize for:

> **the smallest amount of code that correctly solves the problem while remaining maintainable and production-safe.**

---

# 52. Final Development Philosophy

The project must be built using **divide and conquer**.

Every large module is divided into:

```text
Model
 ↓
API
 ↓
Service
 ↓
UI
 ↓
Integration
 ↓
Tests
 ↓
Security
 ↓
Optimization
```

Then the completed feature is integrated into the larger system.

Never attempt to implement the entire product at once.

The scheduler is not built before tasks and availability exist.

AI extraction is not built before the underlying structured models exist.

Google Calendar integration is not built before the internal calendar model exists.

Personalization is not built before execution data exists.

This dependency order prevents architectural chaos.

---

# 53. Final Rule

`PLANNING.md` must always remain subordinate to `IDEA.md`.

If an implementation decision appears to conflict with `IDEA.md`:

```text
STOP
 ↓
Identify conflict
 ↓
Do not silently change architecture
 ↓
Document proposed change
 ↓
Review impact
 ↓
Update IDEA.md only if product/architecture actually changed
 ↓
Update PLANNING.md
 ↓
Continue implementation
```

The purpose of this planning document is therefore not to create a second product.

It is to provide the development team and coding agents with a **controlled, sequential, test-driven, security-aware implementation path for the exact system defined in `IDEA.md`.**

The final engineering loop is:

```text
PLAN
 ↓
IMPLEMENT
 ↓
TEST
 ↓
SECURITY CHECK
 ↓
OPTIMIZE
 ↓
CONSISTENCY REVIEW
 ↓
DOCUMENT CONTEXT
 ↓
MERGE → TEST
 ↓
INTEGRATE
 ↓
TEST AGAIN
 ↓
MERGE → DEV
 ↓
MANUAL REVIEW
 ↓
MERGE → MAIN
 ↓
PRODUCTION
 ↓
OBSERVE
 ↓
LEARN
 ↓
ITERATE
```
