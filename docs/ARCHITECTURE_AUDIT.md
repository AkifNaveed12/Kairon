# Kairon — Architecture Audit (Phase 1)

> Audit date: 2026-12-08 · Branch `main` @ `114cf34` · Read-only audit: no code was changed.
> Every statement below cites the file it was verified from. Items marked **UNVERIFIED** still need a run, a log or a dashboard check.

## 1. Repository layout

| Path | What it is |
|---|---|
| `mobile/` | Flutter app (Android + iOS scaffold). `pubspec.yaml` version `0.1.1+2`, Dart SDK `^3.12.1`. |
| `backend/` | **One** Python 3.12 FastAPI modular monolith (`app/main.py`), managed with `uv` (`pyproject.toml`, `uv.lock`). Same image also runs an optional worker (`app/workers/runner.py`). |
| `supabase/` | `config.jsonc` (CLI local config) + 25 SQL migrations in `supabase/migrations/`. |
| `workflows/n8n/` | 3 optional n8n workflow exports (calendar sync, GitHub sync, weekly review) that call the backend's `/internal/*` routes. |
| `.github/workflows/ci.yml` | CI: backend ruff + mypy + pytest (unit/security/contract/e2e); mobile `flutter analyze` + `flutter test`. No release/deploy workflow. |
| `Kairon_Documentation/` | Design/planning docs (phases v0.1 → v0.29). |
| `error_screenshot/`, `Timetable/` | Git-ignored local QA material. |

No `render.yaml`, `Procfile` or Firebase files exist. No `google-services.json` is present (Firebase is **not** used).

## 2. Verified architecture

```mermaid
flowchart LR
  subgraph Phone["Android device (APK)"]
    APP["Flutter app\nRiverpod + go_router + Dio\nsqflite offline queue"]
  end
  GSI["Google Identity\n(Credential Manager via google_sign_in 7)"]
  subgraph SB["Supabase Cloud (project cnvghdlcwsqxcdmfgyep)"]
    AUTH["Supabase Auth\n(email + Google id-token)"]
    RT["Realtime\n(notifications table)"]
    PG[("Postgres\n25 migrations, RLS")]
    ST["Storage bucket\nuser-uploads"]
  end
  subgraph API["Kairon API — FastAPI (not yet hosted)"]
    FA["/api/v1/* routers\n+ /health /ready"]
    WK["Worker (optional)\npython -m app.workers.runner"]
  end
  AI["Groq (Whisper STT, gpt-oss)\nGemini (vision, roadmap)"]
  INT["Google Calendar · GitHub · Notion (per-user OAuth)\nYouTube Data API (app key)"]
  N8N["n8n (optional scheduler)"]

  APP -- "1. native Google sign-in → ID token" --> GSI
  APP -- "2. signInWithIdToken / email auth" --> AUTH
  APP -- "3. HTTPS REST + Bearer JWT\n(API_BASE_URL)" --> FA
  APP -- "Realtime subscribe (RLS)" --> RT
  FA -- "verify JWT via JWKS" --> AUTH
  FA -- "SQLAlchemy/asyncpg\n(DATABASE_URL, pooler)" --> PG
  FA -- "service-role key" --> ST
  FA --> AI
  FA --> INT
  WK --> PG
  WK --> AI
  WK --> INT
  N8N -- "/internal/* + INTERNAL_API_TOKEN" --> FA
  INT -- "OAuth callback (browser) → /api/v1/integrations/*/callback" --> FA
```

### Component table (checklist §1.2)

| Component | Verified value | Source |
|---|---|---|
| Flutter app | Entry `lib/main.dart`; state: `flutter_riverpod 3`; routing: `go_router 18` (`lib/core/routing/app_router.dart`); HTTP: `dio`; offline queue: `sqflite` (`lib/core/storage`, `lib/core/sync`) | pubspec.yaml, main.dart |
| Dart data models | Hand-written `fromJson` classes per feature (`features/*/domain/*_models.dart`) mirroring the API's JSON (snake_case) | e.g. `profile_repository.dart` |
| Python service | One FastAPI app `app.main:app`, 22 routers under `/api/v1`, plus `/health` and `/ready` at root | `app/api/v1/router.py`, `health.py` |
| AI runtime | Hosted APIs only — Groq (`whisper-large-v3-turbo`, `openai/gpt-oss-120b`) and Gemini (`gemini-3.5-flash` + fallbacks). No local model, no GPU, no model downloads. | `app/core/config.py`, `modules/ai/providers/` |
| API transport | REST/JSON over HTTP(S), Bearer Supabase JWT, `X-Request-ID`, 15 s timeouts | `api_client.dart` |
| Database | Supabase Postgres. **Only the Python API talks to tables**; Flutter reads nothing directly except the Realtime `notifications` stream | grep of `mobile/lib` |
| Authentication | Supabase Auth. Email/password via `supabase_flutter`; Google via `google_sign_in 7` native → ID token → `supabase.auth.signInWithIdToken` (no browser redirect) | `supabase_auth_repository.dart` |
| File storage | Supabase Storage bucket `user-uploads`, accessed by the API with signed URLs (60 s) | config.py, `modules/files/storage.py` |
| External integrations | Google Calendar, GitHub, Notion: per-user OAuth, server-side code exchange, tokens Fernet-encrypted at rest. YouTube: one app-owned server API key | `modules/integrations/` |
| Background jobs | Postgres `jobs` table. User-triggered jobs (onboarding schedule, timetable import, roadmap AI, Notion import, GitHub sync) are run **inside the API process** via FastAPI `BackgroundTasks`. Periodic work (calendar sync, analytics, notifications) needs the worker or n8n | `*/router.py` `add_task(process_job_in_background…)` |
| Hosting | **Nothing hosted yet.** Render workspace "My Workspace" has 3 unrelated services, none for Kairon. Dockerfile exists (`backend/Dockerfile`) | Render API, 2026-12-08 |

## 3. Key questions answered

**Does Dart need deployment?** No. All Dart code is compiled into the APK and runs on the phone. There is no Dart server. (Flutter web is only a dev target: `env/web.json`.)

**Which Python services require deployment?** One: the FastAPI API (`uvicorn app.main:app`). The worker (`python -m app.workers.runner`) is optional for launch. User-triggered jobs already run in-process, so it only matters for periodic jobs (calendar re-sync, analytics refresh, notification delivery, reschedule triggers). n8n can trigger those through `/internal/*` instead.

**Independent services or one backend?** One backend codebase, one Docker image, two possible processes (API, worker). Nothing needs a second backend.

**Which features talk directly to Supabase?** Only these:
- sign-in, sign-up, password reset, session refresh and sign-out (Supabase Auth)
- the live notification feed (Realtime on `notifications`, protected by the RLS policy "owner read")

**Which features go through Python?** Everything else: profile, onboarding, goals, roadmaps, resources, weekly targets, tasks, focus sessions, scheduling, rescheduling, calendar, timetable import, voice/AI, integrations, notifications (writes), personalization, analytics, account export and delete.

**Which services need public URLs?**
- **The API needs a public HTTPS URL.** Phones call it, and the Google Calendar, GitHub and Notion OAuth callbacks land on it.
- Supabase is already public.
- The worker needs no URL.

**Which services need persistent hosting?**
- **The API needs always-on hosting.** A sleeping free instance cold-starts in tens of seconds, which is longer than the app's 15 s timeout and produces "Couldn't reach Kairon". In-process background jobs also need the instance to stay alive.
- The worker, if used, must also run continuously.
- No persistent disk is needed: files go to Supabase Storage.

**Which environment variables belong to dev vs prod?** See `ENVIRONMENT_VARIABLES.md`.

## 4. Origin of `http://192.168.0.103:8000/api/v1`

- `mobile/env/phone.json` (git-ignored, local only): `API_BASE_URL=http://192.168.0.103:8000/api/v1`. An APK built with `--dart-define-from-file=env/phone.json` embeds it.
- `mobile/android/app/src/main/res/xml/network_security_config.xml` (**committed, shipped in every build**) allows cleartext HTTP to `10.0.2.2`, `localhost` and `192.168.0.103`.
- Dart code has **no** hardcoded URL. Every API call goes through the single Dio client (`api_client.dart`) with `baseUrl: Env.apiBaseUrl`. No secondary URLs were found in service classes.
- Other local endpoints: `env/dev.json` → `http://10.0.2.2:8000/api/v1` (emulator), `env/web.json` → `http://localhost:8000/api/v1`, `backend/.env` → `GOOGLE_OAUTH_REDIRECT_URI=http://localhost:8000/...`, `supabase/config.jsonc` → `site_url http://127.0.0.1:3000` (CLI local stack only).

## 5. Configuration problems found

| # | Severity | Problem | Evidence |
|---|---|---|---|
| C1 | Critical | No production API exists. Every built APK points at a laptop (`10.0.2.2` or `192.168.0.103`), which fails off that Wi-Fi or when the laptop is off. | env/*.json, Render service list |
| C2 | Critical | Release builds are signed with the **debug key of whichever machine built them** (`signingConfig = debug`). This machine's debug keystore was **created 2026-12-08**, so its SHA-1 is new. | `android/app/build.gradle.kts`, keytool |
| C3 | High | `APP_ENV` is defined in `env/*.json` but **never read** by Dart (`Env` has no field). Nothing stops a production build from using a local or `http://` URL. | `core/config/env.dart` |
| C4 | High | `network_security_config.xml` permits cleartext to a LAN IP in release builds. | the file |
| C5 | High | Dockerfile hardcodes `--port 8000`. Render injects `$PORT`, so either bind to `$PORT` or set `PORT=8000` on the service. | `backend/Dockerfile` |
| C6 | High | Integration redirect URIs are localhost (`GOOGLE_OAUTH_REDIRECT_URI`). Notion and GitHub OAuth vars are unset, so their connect flows return 503 "not configured". | backend/.env names only |
| C7 | Medium | `backend/.env` holds about 13 **unused, non-standard** variables (e.g. `CLIENT_ID`, `CLIENT_SECRET`, `NOTION_API`, `YOUTUBE_ANALYTICS_API`, `GEMINI_CURL`, `SUPABASE_JWT_SECRET`) that look like personal credentials. The code never reads them, but they must not be copied to Render. | `.env` names vs `config.py` |
| C8 | Medium | Google Sign-In errors are collapsed into one generic message (`_guard`). The real `GoogleSignInException` code is never logged, which makes diagnosis hard. | `supabase_auth_repository.dart` |
| C9 | Low | `applicationId` still has the template "TODO" comment. `com.kairon.kairon` is fine but must be declared permanent before the first public release. | build.gradle.kts |

**Good news, verified:** no secrets in git history (scanned for `.env`, `env/*.json`, keystores, `sb_secret_`, `AIza…`, `gsk_…`, JWTs). `.gitignore` covers `.env`, `mobile/env/*.json` and `.claude`. The Flutter app ships only the Supabase **publishable** key (`sb_publishable_…`), never the secret key. The backend fails fast on missing env vars and logs names only.

### Phase 3 status (2026-12-08)

| # | Status |
|---|---|
| C3 | **Fixed:** `APP_ENV` read and validated (`env.dart`); unit-tested |
| C4 | **Fixed:** release config is HTTPS-only; LAN cleartext moved to `src/debug` + `src/profile`; verified in the built APKs |
| C5 | **Fixed:** Dockerfile binds `${PORT:-8000}` and trusts the platform proxy headers |
| C6 | **Partly fixed:** production startup now rejects http/localhost OAuth redirect URIs; real values come in Phases 4/7 |
| C8 | **Partly fixed:** Google exception code logged with `debugPrint` |
| C1, C2, C7, C9 | Open: deploy (Phase 4), release key (Phase 6/9), credential cleanup (Phase 7) |

## 6. Existing application bugs (initial list — Phase 2 reproduces each)

| ID | Issue | Most likely cause (from code; **UNVERIFIED** until reproduced) |
|---|---|---|
| K-01 | APK won't install on some devices | Each teammate's build is signed with a different debug key, so installing over an existing Kairon fails ("App not installed"/signature conflict). Also check minSdk (`flutter.minSdkVersion`) and ABI on the failing devices. |
| K-02 | "Couldn't reach Kairon…" | Shown for **any** Dio error without a response (`ApiException.fromDio` → `NETWORK_ERROR`). The phone can't reach `192.168.0.103:8000` (different network, laptop IP changed, server bound to 127.0.0.1, Windows firewall). It is the same text for Supabase auth network errors. |
| K-03 | Infinite loading | To reproduce per screen. One confirmed contributor: when the API is unreachable, `SplashScreen` sends a signed-in user to Today **even if onboarding was never completed**, so later screens wait on data that doesn't exist. |
| K-04 | Some pages don't appear | Same splash fallback; plus pages that depend on the API render error/empty states. To reproduce. |
| K-05 | No profile page | Confirmed: there is no profile route. Settings shows a read-only `_ProfileCard`. The backend has `GET/PATCH /profile`, `GET /account/export` and `DELETE /account`, but the UI has no edit-profile screen and "Export my data" is a stub. |
| K-06 | Basic actions don't work | **Confirmed stubs** (`showNotYetAvailable`): Today/Plan "Quick add", Plan settings, Edit goal, Goal archive, Focus options, Save draft, Link import, Step-by-step roadmap builder, Privacy policy, Terms, Data export, set-new-password after a reset link. |
| K-07 | Google Sign-In fails everywhere | Native `google_sign_in` needs an **Android OAuth client** with package `com.kairon.kairon` and the **exact SHA-1 of the key that signed the running APK**, in the same Google Cloud project as the Web client ID. Each laptop's debug key differs, and this machine's key is new today. Supabase must also list the Web client ID as an allowed client. Details in Phase 6. |
| K-08 | Integrations need personal credentials | YouTube = app-owned server key (fine as a model). Calendar, GitHub and Notion = per-user OAuth through the backend, which needs app-owned OAuth clients with production redirect URIs. Error screenshots show "Google Calendar / Notion integration is not configured on this server" and "Voice transcription is not configured" (backend running without those keys). |

## 7. Answers still needed from the team

See the "Information we need" section of the stage summary.
