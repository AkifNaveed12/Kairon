# HANDOFF.md — Kairon Engineering Handoff

**Written:** 2026-12-05 · **Repo:** `D:\Kairon` · **GitHub:** `AkifNaveed12/Kairon` · **`main` at:** `384157f` (Phase 14) · **`test`:** Phases 1–15 (`v0.15.0`)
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
| Product and architecture documentation | ✅ Complete + versioned through `v0.13.0` (`Versions_Documentation/`) |
| Design system (DESIGN.md v2, derived from 21 Stitch screens) | ✅ Complete and implemented as Flutter tokens |
| Flutter app: all 21 Stitch screens (S01–S21) | ✅ Built and wired to live FastAPI/Supabase APIs with offline cache & sync |
| Wave 2 screens & sheets built | ✅ Email sign-in/up, Settings (Planning preferences & Google Calendar), Resources tab, manual fixed-schedule entry, S05 Timetable import review, S07 Voice Draft capture/review, S07 AI roadmap proposal/import review, roadmap steps & link sheets, rescheduling sheet |
| Backend + Supabase (Phases 1–15) | ✅ FastAPI modular monolith (`backend/app/modules/`) + migrations (`20261203000001`–`20261205000005`) applied on dev Supabase |
| Env templates | ✅ `backend/.env.example`, `mobile/env/example.json` |
| Backend roadmap | ✅ `planning.md` Phases 1–15 built (`v0.15.0`); Phases 16–29 remaining |

### 3.2 Not done

- **Remaining Backend + UI phases (`planning.md` §31–§44):** Phase 16 (GitHub) next, followed by Phases 17–19 (n8n, Notion, YouTube), Phases 20–26 (notifications, personalization, analytics, performance, security hardening, observability, job scaling), and Phases 27–29 (integration, validation, release).
- **Remaining Wave 2 UI:** notifications center (Phase 20), GitHub/Notion/YouTube integrations (Phases 16/18/19), quick add / Plan settings / S19 GitHub chip marked with `// shortcut:` (`grep -rn "shortcut:" mobile/lib`).
- `dev` branch, GitHub Actions CI, and GitHub branch protection rules.

### 3.3 Verification state

- **Backend (Phase 15):** `uv run ruff format --check app tests` (`168` files), `uv run ruff check app tests`, `uv run mypy app` (`131` source files, `0` issues), `uv run pytest -q tests/unit` (`89 passed`), and live DB migration/RLS verified (`PG_RLS_VERIFIED_OK`). Live HTTPS integration suite (`test_google_calendar_api.py`) hit `WinError 10054` TLS reset on `*.supabase.co:443` and awaits network recovery to confirm live Auth flow end-to-end.
- **Mobile & Web (Phase 15):** `flutter analyze` (`0` issues), `flutter test` (`31` tests passing, including Google Calendar connect/sync/disconnect at `360dp @ 1.3x`), `flutter build web --dart-define-from-file=env/dev.json` (`Built build\web`).

---

## 4. Flutter app (`mobile/`) — how it is built

### 4.1 Stack

`flutter_riverpod` (state + DI), `go_router` (`StatefulShellRoute` for 5 tabs), `dio` (bearer + 401 refresh + `If-Match`/`Idempotency-Key`), `supabase_flutter`, `google_sign_in`, `flutter_secure_storage`, `sqflite`, `shared_preferences`, `record`, `file_picker`, `url_launcher`, `intl`, `material_symbols_icons`, `flutter_svg`, `mocktail`. Hanken Grotesk is bundled in `assets/fonts`.

### 4.2 Structure

```text
mobile/lib/
├── main.dart
├── app/              app.dart · workspace_shell.dart (top bars + 5-tab bar) · session.dart (endSession: sign out/delete + clear user data)
├── core/
| `core/` | `config/app_config.dart` · `networking/api_client.dart` · `routing/app_router.dart` · `storage/offline_store*` · `sync/sync_controller.dart` · `theme/` · `utilities/` |
| `shared/widgets/` | `kairon_wordmark` · `or_divider` · `adaptive_banner` · `checklist_item_card` · `resource_item_tile` · `offline_sync_banner` · `not_yet_available` |
| `features/` | `auth` (Supabase Google/email S01–S03) · `profile` (`ProfileRepository` + planning preferences) · `onboarding` (S04–S11 + API submit/job poll) · `schedule` (manual & S05 timetable PDF/image import) · `plan` (S13/S21 `ApiPlanRepository` + offline cache/outbox + reschedule sheet) · `today` (S12/S20 live changes) · `goals` (S14–S16 goals, roadmaps, weekly targets) · `tasks` (S17 + checklist + offline sync) · `focus_session` (S18–S19 server-backed sessions) · `voice` (S07 Whisper draft capture/preview) · `roadmaps` (S07 AI extraction & proposal review) · `resources` (Resources tab) · `settings` (Settings + planning preferences sheet) |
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

### 4.4 Live repositories (fixture transition complete for Phases 1–13)

All shipped Phase 1–15 flows now run against real FastAPI/Supabase implementations behind provider interfaces (`authRepositoryProvider`, `profileRepositoryProvider`, `calendarRepositoryProvider`, `timetableImportRepositoryProvider`, `goalsRepositoryProvider`, `taskRepositoryProvider`, `planRepositoryProvider`, `focusSessionRepositoryProvider`, `voiceRepositoryProvider`, `roadmapAiRepositoryProvider`, `integrationsRepositoryProvider`), backed by `OfflineStore` + `SyncController` for tasks, schedule, and profile.

Remaining unbuilt actions still use `// shortcut:` comments that show `"… isn't available yet."` (`Select-String -Path mobile/lib/**/*.dart -Pattern "shortcut:"` or `grep -rn "shortcut:" mobile/lib`). Remove each `shortcut:` as its phase (16+) ships.

### 4.5 Design rules to keep

- Hex colours only in `core/theme/app_colors.dart`.
- One icon family: Material Symbols, weight 400.
- Accent `#C97B4A` is scarce; green `#7A9E7E` means done.
- No gradients, glass or blur.
- Widgets move to `shared/` only when a second feature needs them.
- Check new screens against the Stitch PNGs and DESIGN.md.

---

## 5. Backend (`backend/`) — implemented architecture

### 5.1 Active modules (Phases 1–15 implemented; remaining folders ready for Phases 16+)

```text
backend/
├── .env            ← user's real secrets (git-ignored). NEVER read, print or commit.
├── .env.example    ← required keys only (committed)
├── app/
│   ├── main.py, core/{config,database,auth,errors,logging,rate_limit,middleware}.py
│   ├── shared/sync.py (versioning, If-Match, Idempotency-Key), api/v1/router.py, workers/runner.py
│   └── modules/
│       ├── Implemented: profile · onboarding · goals · roadmaps · resources · tasks · availability ·
│       │                calendar · weekly_targets · progress · focus_sessions · scheduling (/engine) ·
│       │                rescheduling · ai/{providers,prompts,schemas,roadmap_service} · files ·
│       │                timetable_import · integrations (google_calendar) · audit · jobs
│       └── Pending:     notifications · integrations/providers/{github,notion,youtube} · dashboard
├── tests/{unit,integration,contract,security,e2e,fixtures}
└── scripts/
supabase/migrations/20261203000001..20261205000005.sql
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

## 6. Current State & Next Step (Phase 20 — Notifications, `planning.md` §35)

> **Status 2026-12-05 (Phase 16):** Phases 1–16 are built and merged into `test` (`v0.16.0`); migrations `20261203000001`–`20261205000006` applied on dev Supabase. Phase 16 verification: `ruff`, `mypy app` (136 files), `pytest tests/unit` (**97 passed**), live `test_github_api.py` + `test_google_calendar_api.py` pass, `flutter analyze` clean, `flutter test` (**32 passed**). The Phase 15 live test was fixed (wrong routes, not the network) and passes.
>
> **Recent milestones:** Phase 16 (`feature/github`) — `read:user` GitHub OAuth, repo links per goal, `github.sync` job writing deduped `github_commit` activity records, Settings → GitHub sheet, live S19 chip. Releases: `Versions_Documentation/v0.1.0`..`v0.16.0`.

> **Phase 17 (`v0.17.0`):** `/internal/triggers/{github-sync,calendar-sync,weekly-review}` behind `INTERNAL_API_TOKEN`; workflows in `workflows/n8n/` (see its README). Jobs need the worker running: `uv run python -m app.workers.runner`.

> **Phase 18 (`v0.18.0`):** Notion OAuth + `notion.import` job (pages → resources, database rows → tasks) deduped via `integration_imports`; Settings → Notion sheet. Needs a Notion public integration (`NOTION_OAUTH_*`).

> **Phase 19 (`v0.19.0`):** YouTube search/metadata with the server key and a shared `youtube_cache`, create-or-get video/playlist resources, enrichment of existing links; search sheet from Settings and goal detail. Needs `YOUTUBE_API_KEY`.

> **Phase 20 (`v0.20.0`):** in-app notifications (`notify()` outbox with dedupe, 5/category/day, quiet hours in the profile timezone), `/notifications` feed + preferences, notices for weekly-review/calendar-sync replans and integrations needing reconnection, bell + feed sheet + Settings → Reminders & updates, Realtime while open, local session reminders (`flutter_local_notifications` ^21). Migrations through `20261205000009` applied on dev Supabase.

**Next step — Phase 21 (`planning.md`):** personalization. Unwired notification producers (`missed_session`, `deadline_warning`) can ride on later phases.

Still open externally: GitHub and Google OAuth apps (`GITHUB_OAUTH_*`, `GOOGLE_OAUTH_*`), live `GEMINI_API_KEY`/`GROQ_API_KEY` smoke test, GitHub branch protection.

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
| Fixture plan data & onboarding draft | Resolved in Phases 1–8 (live APIs + Postgres persistence + offline cache in Phase 11) |
| AI voice & timetable HTTP calls in CI | Covered by unit/integration mocks (`test_ai_voice*`, `test_timetable_import*`); live API smoke test requires keys + `user-uploads` bucket in `.env` |
| Teammate's agent files `.agent/`, `.agents/` and `skills-lock.json` are committed at the repo root | Tooling from the teammate; leave as is |

---

## 9. History (how we got here)

1. Stitch screens exported. DESIGN.md v2 written from them, with a decision record for every point where the screens and the v1 spec disagreed. The HTML exports were removed.
2. Flutter project scaffolded in `mobile/` with the Riverpod / go_router stack.
3. S01–S06, then S07–S12, built by Akif's sessions; S13–S21 built by teammate Hamza.
4. Android Kotlin incremental-cache bug fixed; app verified on the Pixel 8 emulator.
5. planning.md rewritten as backend Phases 1–29; Firebase & Google Sheets removed; Wave 2 email/Settings/Resources built.
6. **Phases 1–10** implemented & merged to `main` (`be967a6`) with `ponytail` + `impeccable` polish pass: Supabase Auth/RLS, fixed schedule, goals, roadmaps, resources, weekly targets, tasks/focus, deterministic scheduler V1, dynamic rescheduling, and planning preferences (`100` backend tests, `21` Flutter tests).
7. **Phase 11 (`86862d6`) & Phase 12 (`5ad2cfc`)** merged to `main`: offline cache/outbox + `If-Match`/`Idempotency-Key` sync, and Groq Whisper STT + Gemini fallback Voice Draft (`109` backend tests, `28` Flutter tests).
8. **Phase 13 (`a8727cc` on `main`):** private `files` & `timetable_imports` migration, decompression-bomb/PDF security checks, SHA-256 deduplication, Gemini Vision `timetable.extract` job, conflict detection, and S05 Timetable Import review sheet (`111` backend tests, `29` Flutter tests).
9. **Phase 14 (`384157f` on `main`):** `ai_proposals` constraint extension, `POST /files`, `POST /ai/extract-roadmap` (`roadmap.extract` job, cycle/duplicate/URL sanitization, atomic confirm), `POST /ai/assistant`, and S07 AI Roadmap Proposal & Import sheet (`115` backend tests, `30` Flutter tests).
10. **Phase 15 (`feature/google-calendar` → `test`):** `integrations` + Fernet `integration_tokens` + `calendar_export_mappings` migration, PKCE/signed `state`, `GoogleCalendarPort` cursor sync/outage/revocation isolation, idempotent export, and Settings Google Calendar UI (`89` unit + `31` Flutter tests + web build; live Auth HTTPS test awaits `*.supabase.co:443` network connectivity).

Details of each step: `context.md`.
