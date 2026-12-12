# HANDOFF.md — Kairon Engineering Handoff

**Written:** 2026-12-05 · **Updated:** 2026-12-12 (release `v0.3.3`: Timetable chart fix; Hamza's `v0.3.1` and `v0.3.2`; marketing website live at https://getkairon.vercel.app) · **Repo:** `D:\Kairon` · **GitHub:** `AkifNaveed12/Kairon` · **Phases:** backend 1–29 complete; release-readiness checklist 1–10 done, physical-device sign-off pending · **Latest release:** `v0.3.3` (build 7) · **Website:** https://getkairon.vercel.app (`website/`)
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
| Distribution | Signed Android APK on GitHub Releases → Google Play later |
| Marketing website | Next.js 16 static export + GSAP/Framer Motion/Lenis (`website/`), hosted on Vercel at https://getkairon.vercel.app |

---

## 2. Documents — what to read and when

All under `Kairon_Documentation/`.

| Document | Read when | Notes |
|---|---|---|
| `Developement_Documentation/HANDOFF.md` | **First** | This file |
| `../context.md` (repo root) | **First** | Chronological change log; newest entries at the bottom |
| `Developement_Documentation/PROGRESS.md` | **First** | What is built, what is fake, % progress |
| `Developement_Documentation/planning.md` | **Before any backend work** | Backend-only roadmap. §8 status, §9 decisions B1–B12, §10 folder structure, §11 env/secrets, §12 auth & session design, §13 API/schema gaps, §14 per-phase rules, §15 phase list, §16–§44 phases, §46–§53 git/commit/PR/clean-code rules |
| `../PRODUCT.md` (repo root) | Website / design-tool work | Product truth for marketing and design tools: users, positioning, capabilities, allowed claims, principles |
| `../website/README.md` + `../.impeccable/surfaces/website.md` | Any website change | How to run/build/deploy the site; the page brief and its direction contract |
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
| Product and architecture documentation | ✅ Complete + versioned through `v0.29.0` (`Versions_Documentation/`) |
| Design system (DESIGN.md v2, derived from 21 Stitch screens) | ✅ Complete and implemented as Flutter tokens |
| Flutter app: all 21 Stitch screens (S01–S21) | ✅ Built and wired to live FastAPI/Supabase APIs with offline cache & sync |
| Wave 2 screens & sheets built | ✅ Email sign-in/up, Settings (Planning preferences & Google Calendar), Resources tab, manual fixed-schedule entry, S05 Timetable import review, S07 Voice Draft capture/review, S07 AI roadmap proposal/import review, roadmap steps & link sheets, rescheduling sheet |
| Backend + Supabase (Phases 1–29) | ✅ FastAPI modular monolith (`backend/app/modules/`) + migrations (`20261203000001`–`20261205000014`) applied on dev Supabase |
| Env templates & CI | ✅ `backend/.env.example`, `mobile/env/example.json`, `.github/workflows/ci.yml` |
| Backend & Release roadmap | ✅ `planning.md` Phases 1–29 complete (`v0.29.0` / tag `v0.1.0`) |
| Release-readiness checklist (Phases 1–10) | ✅ Render live, Supabase verified, OAuth handoff, integrations audit, user-journey test (Phase 8), permanent release signing (Phase 9), GitHub release `v0.2.0` (Phase 10). Open: physical-device sign-off, release Android OAuth client |
| User-feedback fixes, `v0.3.1` (2026-12-11, Hamza) | ✅ Timetable scan 3–4 min → ~20–35 s (no retry on a timed-out vision model, 60 s per model, 150 s total budget, faster fallbacks `gemini-3.6-flash` / `gemini-3.1-flash-lite`); "Add roadmap" never silently disabled and re-saving updates instead of re-creating; roadmap import waits up to 4 min; failed AI jobs fail fast instead of being requeued to the undeployed worker; **Import links or bookmarks** works (`POST /resources/import`, job `resources.import`, `backend/app/modules/resources/importer.py`); public `/` and `/privacy` pages on the API for the Google OAuth consent screen (`backend/app/api/public_pages.py`) |
| Update my plan + goals fix, `v0.3.2` (2026-12-12, Hamza) | ✅ Goals list no longer crashes on a roadmap with 0 steps; goal detail: Create/Replace roadmap with AI + Import links; **Settings → Update my plan** (timetable re-upload replaces old imported classes in one transaction, routines & sleep, goals, Rebuild my plan); imported timetable classes editable (`PATCH /calendar/events/{id}`), Google events stay read-only; every schedule change refreshes Today/Plan/Goals |
| Timetable chart fix, `v0.3.3` (2026-12-12) | ✅ The Gantt chart (Plan → Timetable) hides missed sessions the scheduler already replanned, so changes show at their new time and totals match the Plan tab (`timetable_chart_screen.dart` `_visible`). App-only; tested on the emulator against Render |
| Marketing website (2026-12-11) | ✅ `website/` live at https://getkairon.vercel.app — full details in §3.4 |
| Weekly compensation & integrations (2026-12-11) | ✅ Hours/week per goal with same-week compensation (weekend-heavy, optional ≤ 1 h past bedtime), onboarding step "Your daily rhythm", Gantt Timetable (`/plan/timetable`), paste-a-key Notion/GitHub/YouTube + shared Notion demo workspace, read-only Google Calendar via secret iCal link, faster splash and tab switches |
| Post-Phase-8 features (2026-12-08) | ✅ Quick add, Plan Month calendar, Edit profile (photo/name/email), Privacy/Terms/Export, Edit goal + archive, manual roadmap builder, missed-session auto catch-up (`POST /schedule/catch-up`), avatar API (`/profile/avatar`) |

### 3.2 Remaining manual / external release steps

- **Release-readiness track (2026-12-08):** follow `Kairon_Documentation/Developement_Documentation/Kairon_Deployment_Readiness_Checklist.md`. Its evidence lives in `docs/`:
  - `ARCHITECTURE_AUDIT.md`, `SERVICE_DEPENDENCY_MAP.md`, `ENVIRONMENT_VARIABLES.md`
  - `BUG_AND_FUNCTIONALITY_AUDIT.md`, `RENDER_DEPLOYMENT.md`
  - All 10 phases are done. Extra evidence: `USER_JOURNEY_TEST_REPORT.md` (Phase 8 + §6 follow-up fixes), `RELEASE.md` (signing, fingerprints, build, checksums), `release-notes/v0.2.0.md`.
- **Release `v0.3.3` (2026-12-12):** https://github.com/AkifNaveed12/Kairon/releases/tag/v0.3.3 — `kairon-v0.3.3.apk`, 66.0 MB, SHA-256 `0c16def2b5fcdc30332c14631b31e83073584fbfc7aceb79562e013a08d116b2`, version `0.3.3+7`, same release key (checked with `apksigner`), updates v0.3.2 in place. Notes: `docs/release-notes/v0.3.3.md`. Fix: the Timetable chart drew a missed session's old slot next to its replanned copy. Tested on the Pixel 8 emulator against Render with the demo account (routine change → chart updates; Week/Month totals match Plan); the APK downloaded back from GitHub matched the checksum. No backend change. `gh` CLI is not installed on this PC: the release was created through the GitHub REST API using the git credential-manager token.
- **Release `v0.3.2` (2026-12-12, by Hamza):** https://github.com/AkifNaveed12/Kairon/releases/tag/v0.3.2 — `kairon-v0.3.2.apk`, 63.6 MB, SHA-256 `b417c502fd004e860b3c43d3ad1ea3ec097b1b867392a49f623adf1d375f8e83`, version `0.3.2+6`, same release key, updates v0.3.1 in place. Notes: `docs/release-notes/v0.3.2.md`. **Not run on a device/emulator** (emulator was offline); automated only: 252 backend tests, timetable + calendar integration tests, 95 Flutter tests. New API flags (opt-in, sign-up unchanged): `POST /timetable/import?replace=true`, `POST /timetable/imports/{id}/confirm` body `replace_previous: true`. Known limits: re-uploading the identical file reuses the earlier result; replacing a roadmap drops the old steps and their progress.
- **Release `v0.3.1` (2026-12-11, by Hamza):** https://github.com/AkifNaveed12/Kairon/releases/tag/v0.3.1 — `kairon-v0.3.1.apk`, 63.5 MB, SHA-256 `e6b9061ee9bda3986975a1ada6f6c06f41142e82320f0225595a540cc9564d4e`, version `0.3.1+5`. Notes: `docs/release-notes/v0.3.1.md`. Not run on a device; automated: 252 backend, 89 Flutter tests. New settings `AI_VISION_TIMEOUT_SECONDS` (default 60) and `AI_VISION_BUDGET_SECONDS` (150) — set them on Render to override. Known limits: curriculum links are saved, not fetched; first request after Render idles takes 30–50 s; Google Calendar sync needs the Calendar API enabled in the team's GCP project.
- **Website follows releases:** Hamza bumps `website/src/lib/site.ts` `RELEASE` and `website/public/llms.txt` per release (commits `ccdbcc7`, `698d136`); pushes to `main` redeploy getkairon.vercel.app automatically (§3.4). The "What's new" list in `website/src/components/Install.tsx` was updated for 0.3.3 (it lists the 0.3.x changes).
- **Release `v0.3.0` (2026-12-11, by Akif):** https://github.com/AkifNaveed12/Kairon/releases/tag/v0.3.0 — asset `kairon-v0.3.0.apk`, SHA-256 `15c2b89794a33ca96a331a25be112ac9cbc9b54d497d8e512016458321f70ee0`, version `0.3.0+4`, signed with the same release key (SHA-1 `BD:4D:…:99:0D`, verified with `apksigner`), built from `env/prod.json` (Render). Tested on the emulator: install, email sign-in, Today, Timetable against Render. Notes: `docs/release-notes/v0.3.0.md`. CI was red since 2026-12-08 because `subosito/flutter-action` took the newest stable (3.47 deprecates `package:flutter/material.dart` → 95 analyzer infos); CI now pins Flutter `3.44.1`. Upgrading Flutter means migrating to `material_ui` first.
- **Release `v0.2.0` (2026-12-08):** https://github.com/AkifNaveed12/Kairon/releases/tag/v0.2.0 — asset `kairon-v0.2.0.apk`, SHA-256 `f3dffc14e2effb7037acbbb6212a2cd7d9229e10f2cfb95ac30651cd47fbfd08` (re-downloaded and verified). Built from `env/prod.json` (production, Render HTTPS). Tested on the emulator; published before physical-device testing at the user's request. Users of `v0.1.x` must uninstall first (old builds were debug-signed).
- **Still open (owner):**
  1. **Teammate (Google Cloud):** add a second Android OAuth client `Kairon Android (release)` — package `com.kairon.kairon`, SHA-1 `BD:4D:7C:5A:8F:55:80:C9:F1:9D:0F:7D:15:D3:E7:46:C6:ED:99:0D`. Keep the debug client (`CF:F3:28:6B:…:6A:EC`). Until then Google sign-in fails on `v0.2.0`; email sign-in works.
  2. **User:** physical-device test of `v0.2.0` (Google sign-in, voice, Month view, edit profile, catch-up). Bugs → fix and ship `v0.2.1`; never replace the `v0.2.0` asset.
  3. **User:** back up `%USERPROFILE%\.kairon\kairon-release.jks` + password from `mobile/android/key.properties` (team password manager, two places). Losing it means installed apps can never be updated.
  4. **Team:** confirm Supabase "Secure email change" + redirect allow-list (S5/S6) so email change in Edit profile works.
  5. **Team:** decide whether to delete the 2 leftover test accounts in the shared Supabase project (live integration suite was killed for low memory).
  6. Still stubbed in the app: Focus options, resource Link import, review "Save as draft".
- **Google Sign-In (K-07), root cause verified:** Google Play services returns `UNREGISTERED_ON_API_CONSOLE`. The Google Cloud project that owns `GOOGLE_WEB_CLIENT_ID` has no **Android** OAuth client for `com.kairon.kairon` + the signing SHA-1 of the build. Each dev machine's debug key and the release key must be registered. This is fixed in Google Cloud Console by the teammate who owns it, not in code.
- **Backend URL (live):** `https://kairon-api-9inz.onrender.com` → mobile `API_BASE_URL` = `https://kairon-api-9inz.onrender.com/api/v1`. Render service `kairon-api` (`srv-dcbpb5utlv9c738740h0`), Docker, Singapore, Starter, auto-deploys from `main`, health check `/health`. Env vars set 2026-12-08: `APP_ENV=production`, `SUPABASE_URL`, `LOG_LEVEL`, `WEB_CONCURRENCY`, `SUPABASE_SERVICE_ROLE_KEY`, `DATABASE_URL` (transaction pooler), `TOKEN_ENCRYPTION_KEY` (same as dev), `OAUTH_STATE_SIGNING_KEY` (new), `GEMINI_API_KEY`, `GROQ_API_KEY`, `YOUTUBE_API_KEY`, `GOOGLE_OAUTH_CLIENT_ID`/`_SECRET`, `GOOGLE_OAUTH_REDIRECT_URI` = `https://kairon-api-9inz.onrender.com/api/v1/integrations/google-calendar/callback` (must also be added to the GCP Web client), `SENTRY_DSN`. Not set: `GITHUB_OAUTH_*`, `NOTION_OAUTH_*`, `INTERNAL_API_TOKEN` (those features return 503/404 until added). Verified: `/health` + `/ready` 200, `/docs` off, 401/404 error envelopes, authenticated profile/tasks/goals/schedule/integrations/notifications 200, YouTube search 200, profile ~0.2 s, no tracebacks or secrets in logs, recovers after restart.
- **Render follow-ups for the teammate** (full table with steps: `docs/RENDER_DEPLOYMENT.md` §6):
  1. Google Cloud Console → Credentials → Web OAuth client (`GOOGLE_OAUTH_CLIENT_ID`) → Authorized redirect URIs → add `https://kairon-api-9inz.onrender.com/api/v1/integrations/google-calendar/callback`.
  2. `mobile/env/prod.json` → `API_BASE_URL` = `https://kairon-api-9inz.onrender.com/api/v1`, then verify the app on a device (doc §4 step 4).
  3. Optional: GitHub OAuth app callback `https://kairon-api-9inz.onrender.com/api/v1/integrations/github/callback` and Notion redirect URI `https://kairon-api-9inz.onrender.com/api/v1/integrations/notion/callback`; add the matching `GITHUB_OAUTH_*` / `NOTION_OAUTH_*` keys in Render → kairon-api → Environment.
  4. Optional: `INTERNAL_API_TOKEN` in Render (and in n8n) to enable `https://kairon-api-9inz.onrender.com/api/v1/internal/triggers/*`.
  5. Replace the personal Gemini/Groq/YouTube/Google keys on Render with team-owned ones; add `sentry-sdk` so `SENTRY_DSN` takes effect; fix `backend/scripts/smoke_check.py` (schedule call lacks `start`/`end`).
  6. Local `.env` keys `GEMINI`, `GROQ`, `YOUTUBE_DATA_API_V3`, `CLIENT_ID`, `CLIENT_SECRET` are not read by the code; Render uses `GEMINI_API_KEY`, `GROQ_API_KEY`, `YOUTUBE_API_KEY`, `GOOGLE_OAUTH_CLIENT_ID`, `GOOGLE_OAUTH_CLIENT_SECRET`.
- **Hosting decision:** Render web service `kairon-api`, Docker, **Singapore** (same region as Supabase `ap-southeast-1`), Starter plan, deploys from `main`. Production uses the current Supabase project, so `TOKEN_ENCRYPTION_KEY` on Render must equal the dev value.

- **External / Device items (`planning.md` §43–§44):** release keystore ✅ (2026-12-08, `docs/RELEASE.md`; Play SHA-1 only if publishing to Play), provision staging/production Supabase & hosting secrets (`GOOGLE_OAUTH_*`, `GITHUB_OAUTH_*`, `NOTION_OAUTH_*`, `GEMINI_API_KEY`, `GROQ_API_KEY`, `YOUTUBE_API_KEY`, `SENTRY_DSN`), and execute founding-user device testing on real phones.

### 3.3 Verification state

- **v0.3.3 (2026-12-12):** `flutter analyze` clean, `96` Flutter tests (new case in `test/features/plan/timetable_chart_test.dart`, fails on the old code). Emulator, production API, demo account: chart showed 18 sessions / 16 h vs Plan 11 / 10 h before the fix and 11 / 10 h after. Editing routine "Personal time" updated the chart at once. Month view OK. Website build clean, live site serves the v0.3.3 APK link.
- **v0.3.1 / v0.3.2 (2026-12-11/12, Hamza):** `252` backend unit/security/contract/E2E tests (new `tests/unit/test_user_feedback_fixes.py`), timetable import + calendar integration tests against the real DB (`tests/integration/test_timetable_import_api.py`, +104 lines for replace), `95` Flutter tests (new `test/features/user_feedback_fixes_test.dart`, `test/features/update_plan_test.dart`); ruff, mypy, `flutter analyze` clean. Neither APK was tested on a device or emulator — `docs/RELEASE.md` marks device checks "pending".
- **Marketing website (2026-12-11):** `npm run build` clean (TypeScript strict); impeccable detector: only intentional notes left (cream canvas = DESIGN.md, FAQ ruled list); captures at 1440×900 and 390×844 (full page) reviewed; headless Edge over CDP: chapters 1/4/6 activate and swap to `plan`/`replan`/`integrations`, video plays when scrolled into view (100.3 s) and stays paused under reduced motion; hero phone fully visible when scrolled. Live: `/`, `/robots.txt`, `/sitemap.xml`, `/llms.txt`, `/og.png`, `/icon.png`, video and screens return 200; canonical and `og:image` correct; the APK link returns `200`, `Content-Length: 65941973`, `attachment; filename=kairon-v0.3.0.apk`.
- **Weekly compensation & integrations (2026-12-11, `feat/weekly-compensation`):** `225` backend unit/security/contract/E2E tests, ruff + mypy (`167` files) clean; live suites pass: weekly compensation, integration tokens, Google iCal (public PK holidays feed), catch-up, goals, rescheduling, scheduler, GitHub/Google/Notion/YouTube, weekly targets, student week (made date-independent: it assumed a Monday run). `flutter analyze` clean, `75` Flutter tests. Emulator against a local API with a seeded BSE-5B account (`kairon-demo-bse5b@example.com`, classes + dinner/parents/personal routines, sleep 01:00–07:30, bedtime extension 1 h, FastAPI 10 h/week): Fri–Sun absorb the 600 min, next week ~70 min/day after classes; Timetable week/month, bar detail sheet, filters; Notion demo workspace connect + sync; session reminders scheduled (`dumpsys alarm`). Fixed on device: 30-min bars overflowed (labels now hidden under 40 px).

- **Post-Phase-8 features + release (2026-12-08, `feat/phase6-7-oauth-integrations` → `main` `1be7b2b`, tag `v0.2.0`):** `flutter analyze` clean, `72` Flutter tests (6 new in `test/features/workspace/new_features_test.dart`), `192` backend unit tests, ruff + mypy clean; `test_profile_avatar_api.py` and `test_catch_up_api.py` pass against real Supabase. Emulator: Today/Week/Month/Settings/Edit profile against a local API; found and fixed missed sessions showing as NOW (client now maps `missed`). Render redeployed from `main`; `/schedule/catch-up` and `/profile/avatar` live (401 unauthenticated). Release APK signed with the release key (`keytool -printcert` → `CN=Kairon, O=Kairon`), installs and launches on the emulator.

- **Release-readiness audit (2026-12-08, `chore/production-config`):**
  - One FastAPI service is the only thing to host. Dart ships in the APK, and Flutter talks to Supabase only for Auth and the Realtime notifications feed.
  - `APP_ENV` is now enforced: release builds refuse `development`, and staging/production need public `https://` URLs. Unit-tested, and checked on the emulator: a release APK built with `dev.json` shows "Kairon is not configured".
  - Release network config is HTTPS-only. LAN cleartext now lives in `src/debug` and `src/profile` (verified with `aapt2` in the built APKs), so local-API phone testing uses `flutter build apk --profile`.
  - The Dockerfile binds `$PORT`. Production settings reject http/localhost OAuth redirect URIs.
  - On the emulator: email session, all tabs and sign-out pass. Plan takes ~15 s because each API call takes 1.2–6.2 s from this PC (DB in Singapore).
  - Tests: `210` backend tests and `63` Flutter tests pass; ruff, mypy and `flutter analyze` are clean.

- **QA pass 2 (2026-12-08, `fix/qa-timetable-formats-scheduler`):** timetable import now takes **Excel/CSV** (cells read exactly, Groq text model, ~6 s, 12/12 classes) as well as images/PDFs (Gemini vision with model fallback on 503, 120 s timeout; 11–12/12 classes, sometimes one slot off → review stays essential). Repeating commitments > 16 h are rejected (AM/PM slips such as 11:00→04:30 starved the planner; the founding user's account still has 8 such entries to remove by hand). Founding-user week verified live (`tests/integration/test_student_week_scenario_api.py`): 2 h/day evening blocks toward 600 min, nothing in sleep/university/gym/family, missed session replanned inside the same week. Chrome E2E on the user's account: login, Today/Plan/Goals/Resources/Settings, analytics, preferences, weekly target, timetable image + xlsx review, voice (mic → Whisper → draft and typed path). Fixed a voice-sheet crash (ref read after unmount). Load: `/health` stays 200 at 100+ req/s; `/ready` cached (1 DB hit / 5 s) after a probe flood failed 89 % of checks; per-user limits split across `WEB_CONCURRENCY` workers (verified 120 reads → then 429). Authenticated endpoints average 0.8–1.5 s from this PC because the DB is in ap-southeast-1 (~350 ms per round trip) — host the API in the same region for real throughput. NDK 28.2.13676358 installed; release APK built; `MANUAL_TESTING.md` added. `205` backend unit/security/contract/E2E tests, `56` Flutter tests.

- **QA pass (2026-12-07, `fix/qa-ai-models-and-env`):** all five "not configured" screenshots traced to `backend/.env` using names the backend does not read (`GROQ`, `GEMINI`, `YOUTUBE_ANALYTICS_API`, `CLIENT_ID`, `CLIENT_SECRET`) — correctly named copies appended (originals kept, backup `backend/.env.bak-qa`). Live calls then exposed a real code bug: both default AI models were retired upstream (Groq `llama-3.3-70b-versatile` → `openai/gpt-oss-120b`; Gemini `gemini-2.5-flash` → `gemini-3.5-flash`), so voice parsing and timetable vision failed even with keys. Upstream 4xx bodies are now logged. Verified live: Groq Whisper STT, Groq/Gemini voice parse, Gemini vision, Google OAuth client valid; Supabase RLS on every `public` table, `handle_new_user` pinned `search_path` + no `anon`/`authenticated` execute. `ruff`/`mypy` clean, `196` backend unit/security/contract/E2E tests (incl. 8 Phase 7–15 audit tests), `24` live integration suites, `flutter analyze` clean, `55` Flutter tests.

- **Backend (Phase 29, `v0.29.0`):** `uv run ruff check app scripts tests` clean, `uv run ruff format --check app scripts tests` (`225` files) clean, `uv run mypy app scripts/smoke_check.py` (`165` files, `0` issues), `uv run pytest -q tests/unit tests/security tests/contract tests/e2e` (`196 passed`), `uvx pip-audit` (`0` vulnerabilities), live `scripts/smoke_check.py` against `uvicorn` + Supabase (`health`, `ready`, `auth_guard`), and live Supabase cross-phase suites (`analytics`, `personalization`, `performance`, `rescheduling`, `internal_triggers`, `scheduler`, `profile`).
- **Mobile & Web (Phase 29):** `flutter analyze` (`0` issues), `flutter test` (`55` tests passing including Phase 28 `360dp`/`412dp @ 1.3x`, reduced motion, semantics, and Retry recovery), `flutter build web --release --dart-define-from-file=env/example.json` (`Built build\web`). Android APK release build stopped at missing local `NDK 28.2.13676358` in `D:\Android\Sdk`.

### 3.4 Marketing website (`website/`)

**Live:** https://getkairon.vercel.app (also `kairon-psi.vercel.app`). `kairon.vercel.app` and `kairon-app.vercel.app` belong to other Vercel accounts, so `getkairon` (the user's third choice) is the public domain. Vercel project `kairon` in team `akifnaveed12s-projects` (CLI logged in as `akifnaveed12`). The site never calls the API and shares no code with `mobile/` or `backend/`; it only copies fonts and logos from `mobile/assets`.

**Stack:** Next.js 16.5 App Router + TypeScript, `output: "export"` (plain static files in `out/`), `images.unoptimized`. Motion: GSAP 3 + ScrollTrigger, `@gsap/react`, Framer Motion 12, Lenis (driven by the GSAP ticker so smooth scroll and ScrollTrigger share one clock). React Bits components (SplitText, ScrollReveal, Magnet) were copied verbatim from `https://reactbits.dev/r/<Name>-TS-CSS.json` into `src/components/reactbits/` — edit them like our own code. Node 22 (`engines`). Note `website/AGENTS.md`: this Next.js version differs from older training data; read `node_modules/next/dist/docs/` before changing framework APIs.

**Run / build / deploy** (from `website/`):

| Task | Command |
|---|---|
| Install | `npm install` |
| Dev server | `npm run dev` → http://localhost:3000 |
| Static build | `npm run build` → `out/` (`npx serve out` to preview the real export) |
| Deploy production | `vercel deploy --prod --yes` (uploads `website/` only; Vercel builds it) |

**Deploys happen on every push to `main`** through the Vercel GitHub integration (project settings: Root Directory = `website`, Node.js 22.x, framework Next.js). Pushes that don't touch `website/` still trigger a build of the same site, which is harmless. Manual deploy: `vercel deploy --prod --yes` from `website/`. If builds fail with `NO_VERSION` ("No Next.js version detected"), the Root Directory was reset to `.`: fix it with `MSYS_NO_PATHCONV=1 vercel api /v9/projects/kairon -X PATCH -F rootDirectory=website -F nodeVersion=22.x`. `.vercel/` and `.env.local` (Vercel OIDC token) are gitignored.

**Page structure** (`src/app/page.tsx` → `src/components/`):

| Section | Component | Notes |
|---|---|---|
| Header | `Nav.tsx` | Anchor links, "Get the APK"; becomes solid `--canvas` + shadow after 8 px of scroll |
| Hero | `Hero.tsx` | h1 = two SplitText lines; Magnet on the primary button; Framer `useScroll` straightens the tilted phone; two decorative facts (`aria-hidden`) |
| Problem | `Story.tsx` | ScrollReveal h2 (words un-blur on scroll) + three scraps from the real BSE-5B week |
| How it works | `Chapters.tsx` | **Signature interaction.** CSS `position: sticky` phone + six chapters; an IntersectionObserver picks the active chapter (`-48%` band desktop, `-62%/-30%` mobile); `AnimatePresence` swaps the screenshot with a clip-path wipe; progress rail via `useScroll` + spring. Edit the `chapters` array to change copy/screens |
| Loop | `Loop.tsx` | Dark band; ScrollTrigger scrubs the line and lights steps; vertical on mobile |
| Features | `Features.tsx` | Ruled list (not cards) — 8 items, each claim checked against the app |
| Demo | `Demo.tsx` | `preload="none"`, plays only while ≥35 % visible, never autoplays with reduced motion, explicit Play/Pause button |
| Install | `Install.tsx` | Values from `src/lib/site.ts` `RELEASE`; SHA-256 copy button with fallback |
| FAQ | `Faq.tsx` | `faqs` array also feeds the `FAQPage` JSON-LD in `page.tsx` |
| Closing + footer | `Closing.tsx` | CTA, links, "Free to use, source public on GitHub. Android only for now." |

Shared: `Phone.tsx` (device frame, `--w` sets width, 9:19.5), `Icons.tsx` (hand-drawn 24 px outline icons, 1.75 stroke), `SmoothScroll.tsx`, `src/lib/site.ts` (`SITE_URL`, `REPO_URL`, `RELEASE`).

**Design:** inherits DESIGN.md tokens (canvas `#FAF8F4`, surface `#FFFEFC`, espresso `#171513`, terracotta, sage only for done, dark Focus band `#171513`), Hanken Grotesk 400–700, radii 12/16, no gradients/glass/glow. Deliberate deviation: button fills and small accent text use `#A85F33` (`--accent-strong`) for AA contrast with white; `#C97B4A` stays for dots, rails and large marks. Motion grammar: one ease `cubic-bezier(0.16,1,0.3,1)`, 600–900 ms; everything respects `prefers-reduced-motion` (Lenis off, reveals render final state, video doesn't autoplay). Browser surfaces are themed (selection, focus ring, scrollbar, caret). Direction contract: `.impeccable/surfaces/website.md`.

**Assets and how to recapture them:**
- `public/screens/*.webp` (720 px): `plan`, `timetable-week`, `today`, `replan`, `timetable-month`, `integrations`. Source PNGs live in `website/assets-src/` (gitignored). Recipe: install the release APK on `emulator-5554`, sign in as the demo account, enable status-bar demo mode (`settings put global sysui_demo_allowed 1`, `am broadcast -a com.android.systemui.demo -e command clock -e hhmm 0941`), `adb exec-out screencap -p`, convert with sharp (`resize(720).webp({quality: 82})`), then exit demo mode.
- `public/media/kairon-demo.mp4`: 100 s, 720×1600, 5.8 MB, one take with `adb shell screenrecord --size 720x1600 --bit-rate 3000000`. Before recording: `pm clear com.kairon.kairon` (signs out locally only), `pm grant com.kairon.kairon android.permission.POST_NOTIFICATIONS`, set `settings put secure autofill_service null` (restore the saved value after — default `com.google.android.gms/.autofill.service.AutofillService`), launch with `monkey -p com.kairon.kairon 1`, and **assert `dumpsys activity activities | grep topResumedActivity` shows `com.kairon.kairon`**. Always review frames before shipping (no ffmpeg on this PC; render a contact sheet by seeking the video in headless Edge).
- `public/og.png`: 1200×630 capture of the hero. `public/kairon-emblem.svg`, `src/app/icon.png`, `src/app/apple-icon.png` come from `mobile/assets`.

**SEO:** title "Kairon: adaptive study planner for Android", description, keywords, canonical `/`, OG/Twitter (`/og.png`), `SoftwareApplication` + `FAQPage` JSON-LD, `public/robots.txt` (allow all + sitemap), `public/sitemap.xml` (single URL), `public/llms.txt` (product summary, APK + checksum, feature list). All use `https://getkairon.vercel.app`; if the domain changes, update `src/lib/site.ts` and those three files.

**Claims policy:** only "free", "Android 7.0+ / Android only for now", "source public on GitHub", and features the app really has. Never "open source" (the repo has no LICENSE), no user counts, ratings, testimonials, press, or team credits (not confirmed by the user).

**On a new app release:** update `RELEASE` in `src/lib/site.ts` (version, date, APK URL, notes URL, size, SHA-256), the "What's new" list in `Install.tsx`, the download block in `public/llms.txt`, `lastmod` in `public/sitemap.xml`, `softwareVersion` comes from `RELEASE`; re-capture screens/video if the UI changed; `npm run build && vercel deploy --prod --yes`.

**Open / nice-to-have:** onboarding and timetable-import screens aren't captured (described in text only); the video's Timetable segment opens Planning preferences instead of a bar's detail sheet (coordinate tap); the demo email `kairon-demo-bse5b@example.com` is visible in the video (password masked); no custom domain; no analytics (deliberately none).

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
| `features/` | `auth` (Supabase Google/email S01–S03) · `profile` (`ProfileRepository` + planning preferences) · `onboarding` (S04–S11 + API submit/job poll) · `schedule` (manual & S05 timetable PDF/image import) · `plan` (S13/S21 `ApiPlanRepository` + offline cache/outbox + reschedule sheet) · `today` (S12/S20 live changes) · `goals` (S14–S16 goals, roadmaps, weekly targets) · `tasks` (S17 + checklist + offline sync) · `focus_session` (S18–S19 server-backed sessions) · `voice` (S07 Whisper draft capture/preview) · `roadmaps` (S07 AI extraction & proposal review) · `resources` (Resources tab + YouTube search) · `notifications` (bell feed + preferences + local reminders + Realtime) · `personalization` (adaptive personalization sheet) · `analytics` (progress & analytics sheet) · `settings` (Settings + Google/GitHub/Notion/YouTube integrations) |
```

### 4.3 Routes

| Route | Screen |
|---|---|
| `/splash` | S01 Splash |
| `/welcome` | S02 Welcome |
| `/auth` | S03 sign-in method (Google / email) |
| `/auth/email` (`?mode=signup`) | Email sign-in / sign-up / forgot password |
| `/onboarding/domains` · `/timetable` · `/routine` · `/goals` · `/roadmap` · `/resources` | Onboarding steps 1–6 (append `?edit=1` to return to Review after Continue) |
| `/onboarding/review` · `/generating` · `/plan-review` | S09–S11 |
| `/today` (`?changed=1` = S20) | Tab 1 |
| `/plan` (`?horizon=week\|month\|upcoming`; upcoming = S21) | Tab 2 |
| `/plan/timetable` | Gantt chart of the week/month (layers: sessions, fixed, done, sleep) |
| `/goals` · `/goals/:goalId` · `/goals/:goalId/steps/:stepId` | Tab 3, S14–S16 |
| `/resources` | Tab 4 |
| `/settings` | Tab 5 |
| `/settings/profile` · `/settings/privacy` · `/settings/terms` | Edit profile, Privacy policy, Terms |
| `<tab>/tasks/:taskId` | S17 inside Today/Plan/Goals |
| `/focus/:sessionId` · `/sessions/:sessionId/summary` | S18, S19 (full screen) |

### 4.4 Live repositories (fixture transition complete)

All shipped Phase 1–25 flows now run against real FastAPI/Supabase implementations behind provider interfaces (`authRepositoryProvider`, `profileRepositoryProvider`, `calendarRepositoryProvider`, `timetableImportRepositoryProvider`, `goalsRepositoryProvider`, `taskRepositoryProvider`, `planRepositoryProvider`, `focusSessionRepositoryProvider`, `voiceRepositoryProvider`, `roadmapAiRepositoryProvider`, `integrationsRepositoryProvider`, `notificationsRepositoryProvider`, `personalizationRepositoryProvider`, `analyticsRepositoryProvider`), backed by `OfflineStore` + `SyncController` for tasks, schedule, and profile.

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

### 5.1 Active modules (Phases 1–29 complete)

```text
.github/workflows/ci.yml
backend/
├── .env            ← user's real secrets (git-ignored). NEVER read, print or commit.
├── .env.example    ← required keys only (committed)
├── app/
│   ├── main.py, core/{config,context,database,auth,cache,errors,logging,rate_limit,middleware,telemetry}.py
│   ├── shared/{ownership,pagination,sync,time}.py, api/v1/{health,router}.py, workers/runner.py
│   └── modules/
│       └── Implemented: profile · onboarding · goals · roadmaps · resources · tasks · availability ·
│                        calendar · weekly_targets · progress · focus_sessions · scheduling (/engine) ·
│                        rescheduling · ai/{providers,prompts,schemas,roadmap_service} · files ·
│                        timetable_import · integrations/{google_calendar,github,notion,youtube} ·
│                        automation · notifications · personalization · analytics · audit · jobs
├── tests/{unit,integration,contract,security,e2e,fixtures}
└── scripts/smoke_check.py
supabase/migrations/20261203000001..20261205000014.sql
workflows/n8n/{calendar-sync,github-sync,weekly-review}.json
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
| `NOTION_API_TOKEN` (shared demo workspace, internal-integration token) | 2026-12-11 |
| `SENTRY_DSN` | Phase 25 |

Everything else (log level, pool sizes, upload limits, AI budgets, model ids) is a default in `app/core/config.py` (to be written).

`mobile/env/dev.json` (git-ignored, public values only): `API_BASE_URL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `GOOGLE_WEB_CLIENT_ID`, `GOOGLE_IOS_CLIENT_ID`. Run with `flutter run --dart-define-from-file=env/dev.json`.

**Never in Flutter:** service-role key, DB URL, AI keys, OAuth client secrets, encryption/signing keys.

---

## 6. Current State & Release Summary (Phases 26–29 Complete, `v0.1.0`)

> **Phase 26 (`v0.26.0`):** `20261205000014_job_scaling.sql` (`pool`, `lease_expires_at`, `heartbeat_at`), dedicated worker pools (`ai`, `imports`, `sync`, `notifications`, `default`), per-provider semaphores, queue backpressure, lease heartbeats + stale recovery, and `/internal/jobs/{stats,dead,{id}/requeue}`.
>
> **Phase 27 (`v0.27.0`):** `.github/workflows/ci.yml`, `tests/contract/test_openapi_contract.py`, `tests/e2e/test_critical_flow.py` (critical loop + 500-task benchmark), `mobile/env/example.json` (`SENTRY_DSN`), `uvx pip-audit` clean, and live integration suites on `test` → `dev`.
>
> **Phase 28 (`v0.28.0`):** Retry recovery + responsive `1.3x` text-scale / `IntrinsicHeight` / `ConstrainedBox` fixes in Analytics & Personalization sheets + `phase28_validation_test.dart` (`360dp`/`412dp @ 1.3x`, reduced motion, semantics).
>
> **Phase 29 (`v0.29.0` / tag `v0.1.0`):** `backend/scripts/smoke_check.py` live-verified against `uvicorn` + Supabase DB, release web bundle verified (`flutter build web --release`), and full `test` → `dev` → `main` release merge + `v0.1.0` tag. Note: `planning.md` finishes at Phase 29 (there is no Phase 30).

Still open externally before public store launch: install Android NDK `28.2.13676358` + create release signing keystore & Play SHA-1, provision production Supabase & hosting secrets (`GOOGLE_OAUTH_*`, `GITHUB_OAUTH_*`, `NOTION_OAUTH_*`, `GEMINI_API_KEY`, `GROQ_API_KEY`, `YOUTUBE_API_KEY`, `SENTRY_DSN`), GitHub branch protection, and founding-user manual device testing.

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
| Integrations still "not configured" after the QA pass (needs the user, not code) | **YouTube:** both Google API keys return `403 PERMISSION_DENIED` — enable *YouTube Data API v3* for the key's Cloud project (or lift the key's API restriction). **Notion:** `NOTION_API` is an *internal* integration token (`ntn_…`); OAuth needs the *public* integration's client secret → set `NOTION_OAUTH_CLIENT_ID/SECRET` and `NOTION_OAUTH_REDIRECT_URI=http://localhost:8000/api/v1/integrations/notion/callback`. **GitHub:** no OAuth app yet → set `GITHUB_OAUTH_*` (callback `…/integrations/github/callback`). **Google Calendar:** add `http://localhost:8000/api/v1/integrations/google-calendar/callback` as an authorised redirect URI on the OAuth client. Restart `uvicorn` after any `.env` change (settings are cached). |
| Founding user's account has 8 manual commitments with AM/PM mistakes (e.g. Tue 11:00→04:30) | They block whole days, so 0 sessions get planned and timetable imports show overlaps. Remove them in the app (MANUAL_TESTING §2); new ones over 16 h are now rejected |
| APKs built from `env/phone.json` point at the dev PC's LAN IP (`192.168.0.103`) | Only debug/profile builds may use it (`android/app/src/{debug,profile}/res/xml/network_security_config.xml`); release builds use `env/prod.json` (Render HTTPS). `v0.1.1` used the LAN IP; superseded by `v0.2.0` |
| Windows Firewall has no inbound rule for TCP 8000 | Physical phones on the LAN can't reach the dev API until it is added (`MANUAL_TESTING.md` §0.2) |
| Google Sign-In fails with `UNREGISTERED_ON_API_CONSOLE` | Register package `com.kairon.kairon` + every signing SHA-1 as Android OAuth clients in the same GCP project as the Web client ID (teammate; Phase 6 handoff) |
| Release signing | Fixed in Phase 9: `android/app/build.gradle.kts` signs release with `android/key.properties` (gitignored) → keystore outside the repo; never falls back to debug (no `key.properties` → unsigned APK that won't install). Other machines need the keystore + `key.properties` to build releases (`docs/RELEASE.md`) |
| Skipped/missed sessions | The app calls `POST /schedule/catch-up` on open/resume (throttled 10 min): planned sessions that ended in the last 14 days → `missed`, one replan into free slots under the daily target (soft cap + warning). `remaining_minutes` is unchanged by a miss |
| Profile photo storage | `profiles.avatar_url` holds a provider URL or `storage:<file id>` in private bucket `user-uploads`; served as 1 h signed URLs via `GET /profile/avatar` (no schema change) |
| Commits in this session carried a `Co-Authored-By: Claude` trailer (`3b8979b`, `d779594`, merge `1be7b2b`, already on `main`) | Breaks §7. Rewriting pushed `main` needs a force push — only with the user's approval |
| AI model ids get retired upstream | Defaults live in `app/core/config.py` (`ai_fast_model`, `ai_gemini_model`); override with `AI_FAST_MODEL` / `AI_GEMINI_MODEL` in `.env`. A rejected model shows as `AI provider rejected request: 404 …` in the API log. |
| `backend/.env` lines 22–31 do not parse (python-dotenv warning) | Probably a pasted multi-line `GEMINI_CURL` command; harmless but the user should delete it |
| Teammate's agent files `.agent/`, `.agents/` and `skills-lock.json` are committed at the repo root | Tooling from the teammate; leave as is |
| Vercel build fails with `NO_VERSION` / "No Next.js version detected" | Project Root Directory is `.` instead of `website`; patch it (command in §3.4). Happened 2026-12-11 after the Git integration was reconnected |
| Git Bash mangles API paths (`/v9/...` → `C:/Program Files/Git/v9/...`) | Prefix with `MSYS_NO_PATHCONV=1` (also needed for `adb` device paths) |
| Editing a repeating routine/class drops its earlier days this week | `commitment_sheet.dart` saves `start_at` as the next upcoming day, so past days of the current week lose that routine in the chart and history. Not changed in `v0.3.3`. The demo account's "Personal time" is missing Mon 7 – Fri 11 Dec 2026 because of this |
| `kairon.vercel.app` is not ours | Owned by another Vercel account; the site is `getkairon.vercel.app` |
| Headless Chrome/Edge reports `prefers-reduced-motion: reduce` | Website tests in headless browsers must emulate `no-preference` (CDP `Emulation.setEmulatedMedia`) or the video/animations look "broken" |
| `adb` text taps hit headings ("Sign in" matches "Sign in with email") | Tap by coordinates: Sign in `540,1358`, Allow notifications `540,1314`, Get started `540,1846`, Continue with email `540,1600`; bottom nav y = 2253 (x 108/324/540/756/972) |
| Emulator recordings can capture the wrong app | Assert `topResumedActivity` is `com.kairon.kairon` before `screenrecord`; Google Password Manager / notification prompts appear after `pm clear` (see §3.4) |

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
11. **Release-readiness track (2026-12-08):** checklist Phases 1–10 — Render deploy, Supabase verification, Google OAuth handoff, integrations audit, user-journey test, then the team's bug reports (manual roadmap, Quick add, Month calendar, Edit profile, legal pages, goal edit, missed-session catch-up), permanent release signing, and GitHub release `v0.2.0`.
12. **Release `v0.3.0` + website (2026-12-11):** weekly-target compensation, integration keys, iCal import, routine onboarding, Timetable chart; CI pinned to Flutter 3.44.1; GitHub release `v0.3.0`; marketing website `website/` deployed to https://getkairon.vercel.app (real screens, real recording, APK install section, SEO files).
13. **Hamza's releases `v0.3.1` (2026-12-11) and `v0.3.2` (2026-12-12):** user-feedback fixes (fast timetable scan, roadmap save, link/bookmark import, OAuth consent pages), then Settings → Update my plan and the goals-list crash fix; website download bumped each time.
14. **Release `v0.3.3` (2026-12-12):** Timetable chart no longer shows replanned (missed) sessions at their old time; website download and "What's new" updated.

Details of each step: `context.md`.
