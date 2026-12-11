# Kairon — Environment Variables (Phase 1)

> Names and purpose only. **Never** paste values into this file, an `.env.example`, or Git.
> Verified 2026-12-08 against `mobile/lib/core/config/env.dart` and `backend/app/core/config.py`.

## 1. Flutter (`mobile/env/<name>.json`, passed with `--dart-define-from-file`)

These values are compiled into the APK and **are not secret**. Never put a private key here.

| Variable | Required | Read by code? | Development value | Production value |
|---|---|---|---|---|
| `API_BASE_URL` | yes | yes | emulator `http://10.0.2.2:8000/api/v1`; phone on LAN `http://<laptop-LAN-IP>:8000/api/v1`; web `http://localhost:8000/api/v1` | `https://<render-service>.onrender.com/api/v1` (TBD after deploy) |
| `SUPABASE_URL` | yes | yes | `https://cnvghdlcwsqxcdmfgyep.supabase.co` | same, or a separate prod project (decision needed) |
| `SUPABASE_ANON_KEY` | yes | yes | publishable key `sb_publishable_…` | publishable key of the prod project |
| `GOOGLE_WEB_CLIENT_ID` | for Google sign-in | yes | Web OAuth client ID (teammate's GCP) | same Web client ID |
| `GOOGLE_IOS_CLIENT_ID` | iOS only | yes | empty | empty (Android-only release) |
| `SENTRY_DSN` | optional | yes | empty | optional |
| `APP_ENV` | yes | **yes (Phase 3)** | `development` | `production` | Release builds refuse `development`. `staging`/`production` require `https://` and non-local/private hosts for API and Supabase URLs. `API_BASE_URL` must end in `/api/v1`. |

Local files that exist (git-ignored): `env/dev.json` (emulator), `env/phone.json` (LAN `192.168.0.103`), `env/web.json`. Committed templates: `env/example.json` (development) and `env/production.example.json` (copy to the git-ignored `env/prod.json`).

## 2. Backend (`backend/.env` locally; Render "Environment" in production)

| Variable | Required | Secret | Dev | Prod | Notes |
|---|---|---|---|---|---|
| `APP_ENV` | yes | no | `development` | `production` | `production` disables `/docs` and `/openapi.json` |
| `SUPABASE_URL` | yes | no | dev project | prod project | JWKS derived from it |
| `SUPABASE_SERVICE_ROLE_KEY` / `SUPABASE_SECRET_KEY` | yes | **YES** | dev | prod | Bypasses RLS. Backend only. |
| `DATABASE_URL` | yes | **YES** | pooler URL | **Transaction pooler, port 6543** | asyncpg prepared statements already disabled for pgbouncer |
| `TOKEN_ENCRYPTION_KEY` | yes | **YES** | any Fernet key | **new** Fernet key; never rotate without a migration | Encrypts integration tokens |
| `OAUTH_STATE_SIGNING_KEY` | yes | **YES** | random | new random | |
| `GEMINI_API_KEY` | for AI vision/roadmap | **YES** | personal/dev | app-owned key | |
| `GROQ_API_KEY` | for voice | **YES** | personal/dev | app-owned key | |
| `YOUTUBE_API_KEY` | for YouTube | **YES** | personal | app-owned key, restricted to YouTube Data API v3 | |
| `GOOGLE_OAUTH_CLIENT_ID` / `_SECRET` | for Calendar | secret: **YES** | | Web OAuth client | |
| `GOOGLE_OAUTH_REDIRECT_URI` | for Calendar (prod startup rejects http/localhost) | no | `http://localhost:8000/api/v1/integrations/google-calendar/callback` | `https://<api-host>/api/v1/integrations/google-calendar/callback` | Must match GCP exactly |
| `GITHUB_OAUTH_CLIENT_ID` / `_SECRET` / `_REDIRECT_URI` | optional | secret: **YES** | unset | `https://<api-host>/api/v1/integrations/github/callback` | |
| `NOTION_API_TOKEN` | optional | **YES** | unset | Notion internal-integration token for the shared demo workspace; unset → "demo workspace" returns 503 | |
| `NOTION_OAUTH_CLIENT_ID` / `_SECRET` / `_REDIRECT_URI` | optional | secret: **YES** | unset | `https://<api-host>/api/v1/integrations/notion/callback` | |
| `INTERNAL_API_TOKEN` | only with n8n | **YES** | random | new random | Unset → `/internal/*` returns 404 |
| `SENTRY_DSN` | optional | yes | | | |
| `CORS_ORIGINS` | no | no | | leave empty (native app needs no CORS) | |
| `LOG_LEVEL`, `WEB_CONCURRENCY`, `DB_POOL_SIZE`, AI model/limit settings | no | no | defaults | defaults | see `config.py` |
| `PORT` | Render | no | — | injected by Render | Dockerfile binds `${PORT:-8000}` (Phase 3) |

### Variables in `backend/.env` that the code does NOT read (do not copy to Render)

`SUPABASE_JWT_SECRET`, `SUPABASE_PUBLIC_KEY`, `HOST`, `PORT`, `DATABASE`, `USER`, `YOUTUBE_ANALYTICS_API`, `NOTION_CLIENT_ID`, `NOTION_API`, `GROQ`, `GOOGLE_CALENDER_API`, `GEMINI`, `GEMINI_CURL`, `CLIENT_ID`, `CLIENT_SECRET`.
These look like personal or test credentials. Phase 3/7 will decide whether any should be revoked.

## 3. Rules

1. Production secrets are entered **only** in the Render dashboard (or `render` env commands), never committed.
2. Production gets **new** values for `TOKEN_ENCRYPTION_KEY`, `OAUTH_STATE_SIGNING_KEY` and `INTERNAL_API_TOKEN`.
3. Personal API keys are replaced by team-owned keys before release (Phase 7).
