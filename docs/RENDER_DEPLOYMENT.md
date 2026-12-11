# Kairon API — Render Deployment (Phase 4)

> Status: **LIVE since 2026-12-08** at `https://kairon-api-9inz.onrender.com` (service `kairon-api`, `srv-dcbpb5utlv9c738740h0`).
> Decisions approved 2026-12-08: Starter plan, Singapore region, current Supabase project (`cnvghdlcwsqxcdmfgyep`),
> deploy from `main`. Results and open follow-ups: §5 and §6.

## 1. Service definition

| Setting | Value | Why |
|---|---|---|
| Workspace | "My Workspace" (`tea-dau654navr4c73frfl8g`) | only workspace on the account |
| Name | `kairon-api` → expected URL `https://kairon-api.onrender.com` (Render adds a suffix if taken) | |
| Type / runtime | Web service, **Docker** | `backend/Dockerfile` already exists (uv, Python 3.12, non-root user) |
| Repo / branch | `https://github.com/AkifNaveed12/Kairon`, `main`, auto-deploy on | team decision |
| Docker context / file | `./backend`, `./backend/Dockerfile` | monorepo |
| Start command | Dockerfile `CMD` → `uvicorn app.main:app --host 0.0.0.0 --port $PORT --proxy-headers` | Phase 3 change |
| Region | **singapore** | Supabase DB is `ap-southeast-1`; Phase 2 measured 1–6 s per request from far away |
| Plan | **starter** (0.5 CPU, 512 MB, always on, ≈ US $7/month) | free plan sleeps; a cold start is longer than the app's 15 s timeout |
| Instances | 1 | in-memory rate limiter; user-triggered jobs run in-process |
| Health check path | `/health` (set in dashboard → Settings → Health Check) | `/ready` also checks the DB |
| Worker | none for v1 | periodic sync/notifications are optional (`docs/SERVICE_DEPENDENCY_MAP.md`) |

## 2. Environment variables

**Non-secret** (set by Claude at creation):

| Key | Value |
|---|---|
| `APP_ENV` | `production` (also disables `/docs` and `/openapi.json`) |
| `SUPABASE_URL` | `https://cnvghdlcwsqxcdmfgyep.supabase.co` |
| `LOG_LEVEL` | `INFO` |
| `WEB_CONCURRENCY` | `1` |

**Secrets** (entered by the team in Render → kairon-api → Environment; **never** in chat or Git):

| Key | Value source | Note |
|---|---|---|
| `SUPABASE_SERVICE_ROLE_KEY` | Supabase → Settings → API keys → secret key | |
| `DATABASE_URL` | Supabase → Connect → **Transaction pooler** (port 6543) | same as dev today |
| `TOKEN_ENCRYPTION_KEY` | **must be the same value as `backend/.env`** | shared database: integration tokens already stored were encrypted with it. A new key makes them unreadable. |
| `OAUTH_STATE_SIGNING_KEY` | new random value (`python -c "import secrets;print(secrets.token_urlsafe(32))"`) | |
| `GEMINI_API_KEY`, `GROQ_API_KEY` | team-owned keys | voice, timetable vision, AI roadmap |
| `YOUTUBE_API_KEY` | team-owned key | YouTube search |
| `GOOGLE_OAUTH_CLIENT_ID` / `GOOGLE_OAUTH_CLIENT_SECRET` | Web OAuth client (teammate's GCP) | Google Calendar |
| `GOOGLE_OAUTH_REDIRECT_URI` | `https://<service-url>/api/v1/integrations/google-calendar/callback` | the teammate must add the same URI in GCP (Phase 6) |
| `NOTION_OAUTH_*`, `GITHUB_OAUTH_*` | only if those integrations ship (Phase 7) | unset → connect returns 503 |
| `INTERNAL_API_TOKEN` | only if n8n is used | unset → `/internal/*` = 404 |
| `SENTRY_DSN` | optional | |

Do **not** copy the unused personal variables listed in `docs/ENVIRONMENT_VARIABLES.md`.
Without the required secrets the service fails at startup with `Missing or invalid environment variables: <names>`, by design.

## 3. Prerequisites

1. `chore/production-config` merged into `main` (contains the `$PORT` Dockerfile fix).
2. Render's GitHub app can read `AkifNaveed12/Kairon`. The repo owner may need to grant access: Render → Account → GitHub → Configure.

## 4. Verification plan (do not mark done on "build succeeded")

1. `GET /health` → 200 and `GET /ready` → 200 over HTTPS.
2. Latency: `/ready` and authenticated `GET /api/v1/profile`, compared with the 1–6 s measured from the laptop.
3. Authenticated smoke: `backend/scripts/smoke_check.py --base-url https://<url>`.
4. App: profile build of the emulator pointed at the Render URL (`env/prod.json`). Verify sign-in, Today, Plan, Goals, Settings, voice, timetable import, AI roadmap.
5. Error paths: invalid token → 401 envelope; unknown route → 404 envelope.
6. Logs: no secrets, no tracebacks. Restart the service and verify it recovers.

## 5. Results (2026-12-08)

### 5.1 Service as created

| Setting | Value |
|---|---|
| Service | `kairon-api`, id `srv-dcbpb5utlv9c738740h0`, workspace "My Workspace" (`tea-d7mdto1j2pic73cahkqg`; the id in §1 was wrong, same workspace) |
| Dashboard | https://dashboard.render.com/web/srv-dcbpb5utlv9c738740h0 |
| Public URL | `https://kairon-api-9inz.onrender.com` |
| API base URL (mobile `API_BASE_URL`) | `https://kairon-api-9inz.onrender.com/api/v1` |
| Health / readiness | `https://kairon-api-9inz.onrender.com/health`, `https://kairon-api-9inz.onrender.com/ready` |
| Runtime | Docker, root directory `backend` (uses `backend/Dockerfile`), branch `main`, auto-deploy on commit |
| Region / plan / instances | singapore / starter (≈ US $7/month) / 1 |
| Health check path | `/health` |

### 5.2 Environment variables set on Render

Values copied from `backend/.env` by script (never printed or committed). To view or change: Render → kairon-api → **Environment**.

| Render key | Source | Note |
|---|---|---|
| `APP_ENV` | `production` | `/docs` and `/openapi.json` are off |
| `SUPABASE_URL` | `https://cnvghdlcwsqxcdmfgyep.supabase.co` | |
| `LOG_LEVEL`, `WEB_CONCURRENCY` | `INFO`, `1` | |
| `SUPABASE_SERVICE_ROLE_KEY` | `.env` `SUPABASE_SECRET_KEY` | |
| `DATABASE_URL` | `.env` `DATABASE_URL` | transaction pooler, port 6543 |
| `TOKEN_ENCRYPTION_KEY` | `.env` `TOKEN_ENCRYPTION_KEY` | **same as dev on purpose** (shared database). Never rotate without re-encrypting `integration_tokens`. |
| `OAUTH_STATE_SIGNING_KEY` | newly generated | production-only value |
| `GEMINI_API_KEY` | `.env` `GEMINI` | tested: 200 from Gemini |
| `GROQ_API_KEY` | `.env` `GROQ` | tested: 200 from Groq |
| `YOUTUBE_API_KEY` | `.env` `YOUTUBE_DATA_API_V3` | tested: 200 from YouTube Data API |
| `GOOGLE_OAUTH_CLIENT_ID` / `GOOGLE_OAUTH_CLIENT_SECRET` | `.env` `CLIENT_ID` / `CLIENT_SECRET` | Google Web OAuth client |
| `GOOGLE_OAUTH_REDIRECT_URI` | `https://kairon-api-9inz.onrender.com/api/v1/integrations/google-calendar/callback` | must also be registered in GCP (§6) |
| `SENTRY_DSN` | `.env` `SENTRY_DSN` | inactive: `sentry_sdk` is not installed (§6) |

| `NOTION_API_TOKEN` | Notion internal integration of the demo workspace | added 2026-12-11; "Use the Kairon demo workspace" in the app (16 vars in total) |

Not set (feature returns 503/404 until added): `GITHUB_OAUTH_*`, `NOTION_OAUTH_*`, `INTERNAL_API_TOKEN`. The app no longer needs the OAuth ones: users paste a GitHub token / Notion token instead.
Note: the local `.env` names `GEMINI`, `GROQ`, `YOUTUBE_DATA_API_V3`, `CLIENT_ID`, `CLIENT_SECRET` are **not read by the code**; locally, rename them to the keys above if those features should work on a laptop backend.

### 5.3 Verification (§4)

| Check | Result |
|---|---|
| `GET /health`, `GET /ready` over HTTPS | 200 / 200 (~0.3 s) |
| `/docs`, `/openapi.json` | 404 (disabled in production) |
| No token → `/api/v1/profile` | 401 `AUTH_REQUIRED` envelope |
| Invalid token | 401 `AUTH_INVALID` envelope |
| Unknown route | 404 `NOT_FOUND` envelope |
| Authenticated (temporary user, deleted after) | profile, tasks, goals, schedule, integrations, notifications → 200; YouTube search → 200 with 10 results |
| Latency | `GET /api/v1/profile` ≈ 0.2 s (laptop → Singapore DB was 1–6 s) |
| Logs | no tracebacks; no DB URLs or API keys in logs |
| Restart | `render restart` → `/ready` 200 on first check |
| App on device (§4 step 4) | **done 2026-12-08** on the emulator, release APK built with `env/prod.json` (sha256 `f7d471bd…`): config guard passes; email session restored; Today, Plan, Goals, Resources and Settings load from Render (each under 4 s, no errors in logcat); offline sync "Synced · just now"; Google sign-in works (new Google user + profile); Calendar connect gets an auth URL from Render, and Google accepts the Render redirect but blocks untested users (`access_denied`, see handoff §3.3). Not yet run on this build: voice, timetable import, AI roadmap (Phase 8) |

Deployment issue hit: the first deploy timed out because Git Bash rewrote `--health-check-path /health` to `/Program Files/Git/health`. Fixed with `MSYS_NO_PATHCONV=1 render services update … --health-check-path /health`. Use `MSYS_NO_PATHCONV=1` for any Render CLI flag that starts with `/` on Windows.

## 6. Follow-ups for the team (where to add what)

| # | What | Where | Value |
|---|---|---|---|
| 1 | Google Calendar OAuth redirect | Google Cloud Console → APIs & Services → Credentials → the **Web** OAuth client whose id is `GOOGLE_OAUTH_CLIENT_ID` → **Authorized redirect URIs** | `https://kairon-api-9inz.onrender.com/api/v1/integrations/google-calendar/callback` |
| 2 | Mobile production API URL | `mobile/env/prod.json` (git-ignored; copy from `env/production.example.json`) → `API_BASE_URL` | `https://kairon-api-9inz.onrender.com/api/v1` |
| 3 | GitHub integration (optional) | GitHub → Settings → Developer settings → OAuth Apps → **Authorization callback URL**; then Render → Environment: `GITHUB_OAUTH_CLIENT_ID`, `GITHUB_OAUTH_CLIENT_SECRET`, `GITHUB_OAUTH_REDIRECT_URI` | `https://kairon-api-9inz.onrender.com/api/v1/integrations/github/callback` |
| 4 | Notion integration (optional) | Notion → My integrations → public integration → **Redirect URIs**; then Render → Environment: `NOTION_OAUTH_CLIENT_ID`, `NOTION_OAUTH_CLIENT_SECRET`, `NOTION_OAUTH_REDIRECT_URI` | `https://kairon-api-9inz.onrender.com/api/v1/integrations/notion/callback` |
| 5 | n8n triggers (optional) | Render → Environment: `INTERNAL_API_TOKEN` (new random); same token in n8n's Bearer header | n8n calls `https://kairon-api-9inz.onrender.com/api/v1/internal/triggers/{github-sync,calendar-sync,weekly-review}` |
| 6 | Team-owned API keys (Phase 7) | Render → Environment: replace `GEMINI_API_KEY`, `GROQ_API_KEY`, `YOUTUBE_API_KEY`, `GOOGLE_OAUTH_*` (currently personal keys) | — |
| 7 | Crash reporting | add `sentry-sdk` to `backend/pyproject.toml`; `SENTRY_DSN` is already set | — |
| 8 | Smoke script bug | `backend/scripts/smoke_check.py`: `GET /api/v1/schedule` is called without the required `start`/`end` query params → 422 | — |
| 9 | Device verification (§4 step 4) | profile/release build with `env/prod.json`: sign-in, Today, Plan, Goals, Settings, voice, timetable import, AI roadmap | — |

After any change in Render → Environment, click **Save, rebuild, and deploy** (or `render deploys create srv-dcbpb5utlv9c738740h0`).
