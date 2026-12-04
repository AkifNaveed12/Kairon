# HANDOFF.md — Kairon Engineering Handoff

**Written:** 2026-12-03 · **Repo:** `D:\Kairon` · **GitHub:** `AkifNaveed12/Kairon` · **`main` at:** `bac9b65` (Merge `feature/settings-auth-ui`)
**Purpose:** everything a new engineer or a new AI session needs to continue Kairon without the previous chat history. Read this first, then the documents in §2.

---

## 1. What Kairon is (in one minute)

Kairon is an **adaptive personal planning app**. A user gives it their fixed commitments (classes, work, gym), goals, roadmaps and learning resources; a **deterministic Python scheduler** turns that into a realistic daily/weekly plan, and when reality changes (a missed session, partial completion, a new deadline) it **re-plans only the affected future and explains what changed**.

Core loop: **Plan → Execute → Observe → Reschedule → Explain.**

Non-negotiable product rules (from `idea.md`):

- The **scheduler owns the schedule**. AI never makes scheduling decisions.
- **AI output is a proposal** → validated → shown to the user → saved only after confirmation.
- **PostgreSQL (Supabase) is the source of truth.** Google Calendar, GitHub, Notion and YouTube are optional integrations.
- **Generic by design**: never hard-code one user type, timetable or roadmap.
- Built by 3 roommates; they are test users, not product assumptions.

| Layer | Technology |
|---|---|
| Mobile app | Flutter 3.44 / Dart 3.12 (`mobile/`) |
| Backend | Python 3.12 + FastAPI, modular monolith (`backend/`) |
| Database / Auth / Storage | Supabase (PostgreSQL, Auth, Storage) |
| AI | Gemini (structured extraction, vision) + Groq (fast LLM, Whisper speech-to-text) |
| Automation | n8n (triggers jobs only; no business logic) |
| Notifications | **Supabase only — no Firebase** (in-app + local device reminders) |
| Distribution | Private Android APK → Google Play later |

---

## 2. Documents — what to read and when

All under `Kairon_Documentation/`.

| Document | Read when | Notes |
|---|---|---|
| `Developement_Documentation/HANDOFF.md` | **First** | This file |
| `../context.md` (repo root) | **First** | Chronological change log; newest entries at the bottom |
| `Developement_Documentation/PROGRESS.md` | **First** | What is built, what is fake, % progress |
| `Developement_Documentation/planning.md` | **Before any backend work** | Backend-only roadmap. §8 status, §9 decisions B1–B12, §10 folder structure, §11 env/secrets, §12 auth & session design, §13 API/schema gaps, §14 per-phase rules, §15 phase list, §16–§44 phases, §46–§53 git/commit/PR/clean-code rules |
| `Developement_Documentation/idea.md` | Product questions | Product + architecture baseline; everything else is subordinate to it |
| `Developement_Documentation/DESIGN.md` | Any UI work | Design system v2 (tokens, components, every screen spec, Wave 2 list) |
| `Developement_Documentation/architecture.md` | Backend design | Layers, auth, scheduler, AI, jobs, security, scaling |
| `Developement_Documentation/database_schema.md` | Writing migrations | Tables, indexes, RLS, invariants |
| `Developement_Documentation/API_SPECIFICATION.md` | Writing endpoints | Envelope, errors, pagination, every endpoint; §118 summary |
| `Developement_Documentation/CODE_GUIDELINES.md` | Writing code | Conventions, security, testing |
| `Diagrams_and_Architecture/` docs 01–19 | Deep detail per area | 03 low-level backend, 05/06 module boundaries, 07 data flows, 08 jobs, 09 deployment, 10–12 data model & workflows, 13 AI, 14 security, 15 integrations, 16 notifications, 17 analytics, 18 offline sync, 19 testing |
| `Stitch_Ui_Screens/design_reference/stitch/screenshots/screen_01..21.png` | UI fidelity checks | Approved visual reference |
| `Project_Structure/PROJECT_FOLDER_STRUCTURE.md` | Adding folders | Grow structure only when a phase needs it |

The docs are long. Navigate by headings (`grep -n "^# " file.md`) and read the sections a task needs.

---

## 3. Current status

### 3.1 Done

| Area | Status |
|---|---|
| Product and architecture documentation | ✅ Complete |
| Design system (DESIGN.md v2, derived from 21 Stitch screens) | ✅ Complete and implemented as Flutter tokens |
| Flutter app: all 21 Stitch screens (S01–S21) | ✅ Built, working end to end on fixture data |
| Wave 2 screens: email sign-in/sign-up, Settings tab, Resources tab | ✅ Built |
| Backend + Supabase folder skeleton | ✅ Created (folders only, **no code**) |
| Env templates | ✅ `backend/.env.example`, `mobile/env/example.json` |
| Backend roadmap | ✅ `planning.md` rewritten as backend-only, Phase 1 → 29 |

### 3.2 Not done

- **All backend code** (FastAPI, migrations, scheduler, AI, integrations).
- **Remaining Wave 2 UI**: manual commitment entry sheet, timetable extraction review, roadmap AI proposal review, voice input sheet, notifications center, add/edit sheets (step, resource link, quick add, reschedule). planning.md flags each with **[needs Wave 2 UI]** in the phase that needs it.
- `test` and `dev` branches and CI.

### 3.3 Verification state

- `flutter analyze`: no issues.
- `flutter test`: 13 tests passing, including a full first-run flow test: splash → email sign-up → onboarding → plan generation → Today → Resources → Settings → delete-account dialog → sign out.

---

## 4. Flutter app (`mobile/`) — how it is built

### 4.1 Stack

`flutter_riverpod` (state + dependency injection, **the chosen state library**), `go_router` (`StatefulShellRoute` for the 5 tabs), `dio`, `supabase_flutter`, `flutter_secure_storage`, `intl`, `material_symbols_icons`, `flutter_svg`, `freezed`/`json_serializable` (installed, not yet used), `mocktail`. Hanken Grotesk is bundled in `assets/fonts` (no runtime font fetching).

### 4.2 Structure

```text
mobile/lib/
├── main.dart
├── app/              app.dart · workspace_shell.dart (top bars + 5-tab bar) · session.dart (endSession: sign out/delete + clear user data)
├── core/
│   ├── routing/      app_router.dart — all routes + AppRoutes constants
│   ├── theme/        app_colors · app_typography · app_spacing · app_radii · app_elevation · app_motion · app_theme
│   └── utilities/    date_time_utils.dart
├── shared/widgets/   kairon_wordmark · or_divider · adaptive_banner · checklist_item_card · resource_item_tile · not_yet_available
└── features/
    ├── auth/         domain (AuthUser, validators) · data (AuthRepository + fixture, AuthController) · S01 splash, S02 welcome, S03 auth, /auth/email
    ├── onboarding/   draft models + controller · S04–S11
    ├── plan/         plan models · PlanRepository + fixture · ScheduleBlockCard · DayStrip · S13/S21 PlanScreen
    ├── today/        S12/S20 TodayScreen
    ├── goals/        goal/roadmap models · GoalsRepository + fixture · S14–S16
    ├── tasks/        task models · TaskRepository + fixture · S17
    ├── focus_session/ wall-clock FocusSessionTimer · S18 Focus Mode (dark) · S19 summary
    ├── resources/    Resources tab
    └── settings/     Settings tab
```

### 4.3 Routes

| Route | Screen |
|---|---|
| `/splash` | S01 Splash |
| `/welcome` | S02 Welcome |
| `/auth` | S03 sign-in method (Google / email) |
| `/auth/email` (`?mode=signup`) | Email sign-in / sign-up / forgot password |
| `/onboarding/domains` · `/timetable` · `/goals` · `/roadmap` · `/resources` | S04–S08 (append `?edit=1` to return to Review after Continue) |
| `/onboarding/review` · `/generating` · `/plan-review` | S09–S11 |
| `/today` (`?changed=1` = S20) | Tab 1 |
| `/plan` (`?horizon=upcoming` = S21) | Tab 2 |
| `/goals` · `/goals/:goalId` · `/goals/:goalId/steps/:stepId` | Tab 3, S14–S16 |
| `/resources` | Tab 4 |
| `/settings` | Tab 5 |
| `<tab>/tasks/:taskId` | S17 inside Today/Plan/Goals |
| `/focus/:sessionId` · `/sessions/:sessionId/summary` | S18, S19 (full screen) |

### 4.4 The fixture pattern (important)

Every data source is an **interface + `Fixture…` implementation + Riverpod provider**. The backend replaces one provider per phase; screens do not change.

| Provider | Fixture today | Replaced in backend phase |
|---|---|---|
| `authRepositoryProvider` | `FixtureAuthRepository` (accepts any well-formed input) | 1 |
| `onboardingControllerProvider` | in-memory draft | 1–5, submitted in 8 |
| `goalsRepositoryProvider` | `FixtureGoalsRepository` | 3–4 |
| `taskRepositoryProvider` | `FixtureTaskRepository` | 7 |
| `planRepositoryProvider` | `FixturePlanRepository` | 8–9 |

Every unfinished action is a `// shortcut:` comment that shows "… isn't available yet." (`grep -rn "shortcut:" mobile/lib`, currently 38). **Old phase numbers** in those comments translate via **planning.md §8.3** (old N ≈ new N−1 up to old 23; old 25–31 → new 23–29).

### 4.5 Design rules to keep

- Hex colours only in `core/theme/app_colors.dart`.
- One icon family: Material Symbols, weight 400.
- Accent `#C97B4A` is scarce; green `#7A9E7E` means done.
- No gradients, glass or blur.
- Widgets move to `shared/` only when a second feature needs them.
- Check new screens against the Stitch PNGs and DESIGN.md.

---

## 5. Backend (`backend/`) — what exists and what is decided

### 5.1 Skeleton (folders only)

```text
backend/
├── .env            ← user's real secrets (git-ignored). NEVER read, print or commit.
├── .env.example    ← required keys only (committed)
├── app/
│   ├── core/  shared/  api/v1/  workers/
│   └── modules/  profile · onboarding · goals · roadmaps · resources · tasks · availability · calendar ·
│                 weekly_targets · progress · focus_sessions · notifications · scheduling/engine · rescheduling ·
│                 ai/{providers,prompts,schemas} · timetable_import · files · integrations/providers/{google_calendar,github,notion,youtube} ·
│                 dashboard · audit · jobs
├── tests/{unit,integration,contract,security,e2e,fixtures}
└── scripts/
supabase/{migrations,seed,tests}
```

### 5.2 Decisions (planning.md §9)

| # | Decision |
|---|---|
| B1 | Modular monolith, one package per module (`router/schemas/service/domain/repository/models.py`, created only when needed) |
| B2 | Supabase CLI SQL migrations are the only schema source (tables, RLS, triggers); SQLAlchemy models mirror them; no Alembic |
| B3 | SQLAlchemy 2 async + asyncpg via the Supabase **pooler** (`DATABASE_URL`, port 6543, prepared-statement cache off) |
| B4 | Background jobs = Postgres `jobs` table claimed with `FOR UPDATE SKIP LOCKED` by a separate worker process; no Redis/Celery |
| B5 | FastAPI verifies the Supabase access token itself (JWKS from `SUPABASE_URL`, `exp`, `aud=authenticated`, `iss`); `user_id = sub`; never trust a client-sent user id |
| B6 | AI providers: Gemini + Groq behind one `AIProvider` interface; model ids are config |
| B7 | No Firebase: in-app notifications + local reminders; no remote push while the app is closed |
| B8 | In-process rate limiting by route category; Redis only with multiple API instances |
| B9 | Tooling: Python 3.12, `uv`, `pyproject.toml`, `ruff`, `mypy`, `pytest` + `pytest-asyncio`, `httpx` |
| B10 | Times stored as UTC `timestamptz`; user IANA timezone on `profiles` |
| B11 | Supabase keep-alive = external scheduler calling read-only `GET /ready` |
| B12 | Hosting: one image, two containers (API + worker) on Railway/Render |

Out of scope: **Google Sheets** (removed), **remote push / Firebase**, shared workspaces (post-V1).

### 5.3 Environment variables

`backend/.env` (the user fills it; never read it). Keys required by `backend/.env.example`:

| Key | Needed from |
|---|---|
| `APP_ENV` | Phase 1 |
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `DATABASE_URL` | Phase 1 |
| `TOKEN_ENCRYPTION_KEY`, `OAUTH_STATE_SIGNING_KEY` | Phase 1 |
| `GEMINI_API_KEY`, `GROQ_API_KEY` | Phases 12–14 |
| `GOOGLE_OAUTH_CLIENT_ID/SECRET/REDIRECT_URI` (Calendar) | Phase 15 |
| `GITHUB_OAUTH_CLIENT_ID/SECRET/REDIRECT_URI` | Phase 16 |
| `INTERNAL_API_TOKEN` (n8n) | Phase 17 |
| `NOTION_OAUTH_CLIENT_ID/SECRET/REDIRECT_URI` | Phase 18 |
| `YOUTUBE_API_KEY` | Phase 19 |
| `SENTRY_DSN` | Phase 25 |

Everything else (log level, pool sizes, upload limits, AI budgets, model ids) is a default in `app/core/config.py` (to be written).

`mobile/env/dev.json` (git-ignored, public values only): `API_BASE_URL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `GOOGLE_WEB_CLIENT_ID`, `GOOGLE_IOS_CLIENT_ID`. Run with `flutter run --dart-define-from-file=env/dev.json`.

**Never in Flutter:** service-role key, DB URL, AI keys, OAuth client secrets, encryption/signing keys.

---

## 6. Next step — Backend Phase 1 (planning.md §16, design in §12)

> **Status 2026-12-04 (Phase 9):** Phases 1–9 are merged into `test` and live on the dev Supabase project (migrations `…0000`–`…0008` applied). Phase 9 shipped `rescheduling/` (`domain`, `schemas`, `service`, `router`), selective future replanning (`POST /schedule/reschedule`, `GET /schedule/changes`, `PATCH /schedule/blocks/{id}`, `complete`/`miss`/`partial`), stale `planning_version` fence, automatic mutation triggers (`tasks`, `calendar`, `availability`, `focus_sessions`), worker `schedule.reschedule`, and Flutter S11–S13/S16–S17/S19–S21 wiring with Wave 2 reschedule sheets. Next is **Phase 10 — Minimum viable day & planning preferences** (`feature/planning-preferences`). Still open: Android emulator verification (needs NDK `28.2.13676358` + AVD), Google console setup (§12.1), protect `main`/`dev` on GitHub.
>
> **Status 2026-12-04 (Phase 8):** Phases 1–8 merged into `test` (92 backend tests, 19 Flutter tests).
>
> **Status 2026-12-04 (Phase 7):** Phases 1–7 merged into `test` (85 backend tests, 18 Flutter tests).
>
> **Status 2026-12-04 (Phase 6):** Phases 1–6 merged into `test`...
>
> **Status 2026-12-03:** Phase 1 code is on `feature/auth-foundation` (backend + Flutter wiring, unit tests green, `flutter test` 14/14). `test`/`dev` exist locally only. Still open: `backend/.env` must be `KEY=value` lines (see `.env.example`), `npx supabase link` + `db push`, `KAIRON_TEST_ENV=real uv run pytest tests/integration`, emulator run, Google console setup (§12.1), then merge → `test`. Details: `context.md` (latest entry).

1. **Branches**: create `test` and `dev` from `main`; protect `main` and `dev` on GitHub. Work on `feature/auth-foundation`.
2. **Supabase**: development project created by the user; `supabase init` + `supabase link`; private bucket `user-uploads`.
3. **FastAPI foundation**:
   - `pyproject.toml`; `main.py`; `core/config.py` (pydantic-settings, refuses to start without required keys); `core/database.py` (async engine via the pooler).
   - Standard response envelope and error codes; request-ID middleware; structured logs that never contain tokens.
   - `GET /health` and `GET /ready`; CORS allow-list; security headers; rate limiter; `Dockerfile`.
4. **Auth verification**: `core/auth.py` (JWKS cached, `current_user` dependency). Return `401` on missing, invalid or expired tokens.
5. **Migration 0001**: `profiles` (timezone, domains, `onboarding_completed`, preferences) + a trigger on `auth.users` insert + RLS; `audit_logs` and `jobs` tables.
6. **APIs**: `GET/PATCH /api/v1/profile`, `DELETE /api/v1/account`, `GET /api/v1/account/export`.
7. **Flutter wiring**:
   - Google sign-in: native `google_sign_in` → `supabase.auth.signInWithIdToken`.
   - Email: `signInWithPassword` / `signUp` / `resetPasswordForEmail`, all from the existing `/auth/email` form.
   - Sessions: store them with `flutter_secure_storage`.
   - `core/networking/api_client.dart` (dio, bearer token, 401 → refresh once → retry once → sign out).
   - Router redirect by session + `onboarding_completed`; S04 domains saved via `PATCH /profile`.
   - Settings sign-out/delete call the real APIs; replace `FixtureAuthRepository`.
8. **Quality gate**:
   - Google + email sign-in on the emulator; session restore after restart; refresh of an expired token.
   - Forged, expired and wrong-audience tokens → 401; cross-user access blocked (API and RLS).
   - No tokens in logs; the service-role key is absent from the APK.

**One-time Google sign-in setup (user does it in consoles, planning.md §12.1):**
- **Google Cloud:**
  - **Web** OAuth client: its ID and secret go into the Supabase Google provider; the same ID is `GOOGLE_WEB_CLIENT_ID`.
  - **Android** client: package `com.kairon.kairon` + debug SHA-1 (and the release SHA-1 later).
  - **iOS** client: its ID is `GOOGLE_IOS_CLIENT_ID`.
- **Supabase:** enable Google and add the Android/iOS client IDs as authorized clients; add redirect `com.kairon.kairon://login-callback`.

Google **Calendar** (Phase 15) is a separate server-side OAuth flow. Never reuse the sign-in token for Calendar.

After Phase 1 the order is: 2 fixed schedule → 3 goals → 4 roadmaps → 5 resources → 6 weekly targets → 7 tasks/checklist/focus sessions → 8 scheduler V1 + onboarding submit → 9 dynamic rescheduling → 10 preferences → 11 offline sync → 12 voice → 13 timetable import → 14 roadmap AI → 15 Google Calendar → 16 GitHub → 17 n8n → 18 Notion → 19 YouTube → 20 notifications → 21 personalization → 22 analytics → 23 performance → 24 security hardening → 25 observability → 26 job scaling → 27–29 integration, validation, release.

---

## 7. Working rules (agreed with the user)

**Git**
- **Never add Claude as co-author or contributor.** No `Co-Authored-By` lines, no "Generated with" text. Commits are the user's (`AkifNaveed12`).
- One branch per task (`feature/<name>`, `fix/<name>`, `docs/<name>`). **Small, focused conventional commits** (`feat(scope): …`, `fix`, `test`, `docs`, `chore`, `refactor`, `build`). Every commit should build.
- Until `test`/`dev` exist, completed branches have been merged into `main` with `--no-ff` at the user's request. From Phase 1 on, follow the full flow `feature/* → test → dev → main` (planning.md §46).
- Before every merge: update `context.md` (Changed / Issue / Resolution / Affected) and `PROGRESS.md`, and add to `repeated bugs.md` if a pattern appears (the file doesn't exist yet).

**Code quality**
- Use the **ponytail** skill: the smallest change that fully works; no speculative abstractions. Never cut validation, security, error handling or accessibility.
- Use the **impeccable** skill for any UI work, plus DESIGN.md. **ui-ux-pro-max** is also installed.
- Run `flutter analyze` and `flutter test` (later `ruff`, `mypy`, `pytest`) before committing.
- **Don't reformat files you didn't change.** The teammate's code uses the default 80-character width and ours uses 120. Only format your own files, or agree a `formatter: page_width` in `analysis_options.yaml` first.

**Secrets and safety**
- **Never read, print or commit `backend/.env` or `mobile/env/dev.json`.**
- Classify any new requirement through planning.md §1. Product changes go into `idea.md` first. That is why Google Sheets was removed.

**Device**
- Android emulator **Pixel 8, `emulator-5554`**. The user starts it; then `cd mobile && flutter run -d emulator-5554`.
- If it isn't running, verify UI with an offscreen render test, and delete the harness afterwards.

---

## 8. Known issues and gotchas

| Issue | Status / fix |
|---|---|
| Android build failed with "this and base files have different roots" | Fixed: `kotlin.incremental=false` in `mobile/android/gradle.properties` (pub cache on C:, project on D:) |
| `backend/.env` still contains the old extra keys | User should delete: `LOG_LEVEL`, `API_PREFIX`, `CORS_ALLOWED_ORIGINS`, `DOCS_ENABLED`, `SUPABASE_ANON_KEY`, `SUPABASE_JWT_AUDIENCE`, `SUPABASE_JWT_SECRET`, `DATABASE_DIRECT_URL`, `DB_POOL_SIZE`, `DB_MAX_OVERFLOW`, `STORAGE_BUCKET_UPLOADS`, `MAX_UPLOAD_BYTES`, `AI_MODEL_*`, `AI_MAX_TOKENS_PER_REQUEST`, `AI_DAILY_REQUESTS_PER_USER`, `AI_TIMEOUT_SECONDS` |
| `.gitignore` ignores `.claude` (teammate's commit) | Shared plugin settings in `.claude/settings.json` are no longer tracked |
| Formatter width differs (80 vs 120) | Pending team decision (see §7) |
| Back-arrow icon renders slightly thinner than Stitch | Cosmetic, open |
| Fixture plan data shows a fixed sample week (Python/ML), not the user's goals | Expected until backend Phase 8 |
| Onboarding draft is lost on app restart | Expected until backend persistence (Phases 1–8) |
| Teammate's agent files `.agent/`, `.agents/` and `skills-lock.json` are committed at the repo root | Tooling from the teammate; leave as is |

---

## 9. History (how we got here)

1. Stitch screens exported. DESIGN.md v2 written from them, with a decision record for every point where the screens and the v1 spec disagreed. The HTML exports were removed.
2. Flutter project scaffolded in `mobile/` with the Riverpod / go_router stack.
3. S01–S06, then S07–S12, built by Akif's sessions; S13–S21 built by teammate Hamza.
4. Android Kotlin incremental-cache bug fixed; app verified on the Pixel 8 emulator.
5. PROGRESS.md created.
6. planning.md rewritten as a backend-only roadmap. Backend and Supabase skeleton created. Firebase and Google Sheets removed.
7. Wave 2 screens built: email sign-in/up, Settings (sign out, delete account), Resources. Env templates trimmed to the required keys.

Details of each step: `context.md`.
