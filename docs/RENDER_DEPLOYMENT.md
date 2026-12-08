# Kairon API — Render Deployment (Phase 4)

> Status: **PLANNED — not yet created.** Decisions approved 2026-12-08: Starter plan, Singapore region, current Supabase
> project (`cnvghdlcwsqxcdmfgyep`), deploy from `main` after merging `chore/production-config`.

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

## 5. Results

_To be filled after deployment._
