# Kairon — Third-Party Integrations (Phase 7)

> Verified 2026-12-08 against the deployed API `https://kairon-api-9inz.onrender.com` with a throwaway user (deleted
> afterwards), plus the release APK on the emulator. Timings are wall-clock from Pakistan to Render Singapore.

## 1. Inventory

| Integration | Used for | Auth model | Where the secret lives | Client sees a secret? |
|---|---|---|---|---|
| **Supabase Auth** | sign-in (email, Google), sessions | publishable key + user JWT | app: publishable key only. Render: service-role key | publishable key only (safe by design) |
| **Google Sign-In** | "Continue with Google" | native ID token → Supabase | GCP Android + Web clients (`GOOGLE_OAUTH_TEAMMATE_HANDOFF.md`) | Web client ID only (public) |
| **Google Calendar** | import busy events | per-user OAuth (server-side, offline), or the user's secret iCal link (read-only, no OAuth; works while the consent screen is in Testing) | Render `GOOGLE_OAUTH_CLIENT_ID/SECRET`; iCal needs nothing | no |
| **GitHub** | link repos and commit activity | user's personal access token (app UI); per-user OAuth when `GITHUB_OAUTH_*` is set | PAT: nothing; OAuth: Render `GITHUB_OAUTH_*` (**not set**) | no |
| **Notion** | import pages/tasks | shared demo workspace or the user's internal-integration token (app UI); OAuth when `NOTION_OAUTH_*` is set | Render `NOTION_API_TOKEN` (set 2026-12-11); `NOTION_OAUTH_*` (**not set**) | no |
| **YouTube Data API v3** | search and metadata for learning resources | app API key; a user's own key (Settings) replaces it for that user | Render `YOUTUBE_API_KEY` | no |
| **Groq** | voice transcription and fast LLM parsing | app API key | Render `GROQ_API_KEY` | no |
| **Gemini** | roadmap extraction and vision (timetable images) | app API key | Render `GEMINI_API_KEY` | no |
| **Sentry** | backend crash reporting | DSN | Render `SENTRY_DSN` | no |
| **n8n** (optional) | scheduled triggers (GitHub/Calendar sync, weekly review) | bearer `INTERNAL_API_TOKEN` | Render (**not set**: `/internal/*` returns 404) | no |

Per-user OAuth tokens are stored in `public.integration_tokens`. They are **Fernet-encrypted** with
`TOKEN_ENCRYPTION_KEY` (`app/modules/integrations/security.py`), and the table has RLS with no client policy, so the
API is the only way in. OAuth `state` is signed (`OAUTH_STATE_SIGNING_KEY`) and single-use (`oauth_consumed_states`).
Each provider has its own concurrency limit (`provider_concurrency_limits`), and the API is rate-limited per user (120 reads / 60 writes per minute).

## 2. Live results (2026-12-08)

| # | Check | Result | Time |
|---|---|---|---|
| 1 | `GET /integrations` | 200: google_calendar, github and notion disconnected; youtube connected | 844 ms |
| 2 | `POST /integrations/google-calendar/connect` | 200: Google auth URL, `redirect_uri` = Render callback, scope `calendar.events`, `access_type=offline` | 215 ms |
| 3 | Same flow in the app (emulator) | Chrome opens Google. The Render redirect is **accepted**; the account is blocked with `403 access_denied` because it is not a **test user** | — |
| 4 | `POST /google-calendar/sync` while not connected | 409 `INTEGRATION_NOT_CONNECTED` (clean error) | 189 ms |
| 5 | `POST /github/connect` | 503 `INTEGRATION_NOT_CONFIGURED` (expected: no OAuth app) | 168 ms |
| 6 | `POST /notion/connect` | 503 `INTEGRATION_NOT_CONFIGURED` (expected) | 149 ms |
| 7 | `GET /youtube/search?q=fastapi tutorial` | 200, 10 results | 893 ms |
| 8 | Same search again | 200 (served from `youtube_cache`) | 172 ms |
| 9 | `GET /youtube/metadata?url=…` | 200, title resolved | 255 ms |
| 10 | `POST /ai/voice/parse` ("Add a task to finish the database report by Friday evening") | 200, `type=task` with the title extracted | 1.4 s |
| 11 | `POST /ai/assistant` | 200 | 1.7 s |
| 12 | `POST /ai/extract-roadmap` → job polling | 202, then job `succeeded` | < 4 s |
| 13 | `POST /internal/triggers/weekly-review` with no token | 404 (internal routes disabled) | — |
| 14 | Google Sign-In (release APK, emulator) | ✅ account picker → Supabase session → onboarding; DB shows a `google` user with a profile | — |
| 15 | `scripts/smoke_check.py --base-url https://kairon-api-9inz.onrender.com --token <user>` | `SMOKE_OK: health, ready, auth_guard, profile, tasks, schedule` | — |

## 3. Fixed in this phase

| # | Problem | Fix | Evidence |
|---|---|---|---|
| I1 | `SENTRY_DSN` is set on Render, but `sentry-sdk` was not a dependency, so crashes were never reported (`telemetry.py` logs "not installed") | Added `sentry-sdk>=2.20,<3` to `backend/pyproject.toml` / `uv.lock` | `init_sentry()` returns True and the client is active (2.77.0); 191 unit tests pass |
| I2 | The latest `sentry-sdk` 3.0 **removed `send_default_pii`**, which `init_sentry` passes. Installing 3.x would have **crashed the API at startup** on Render | Pinned below 3 (`<3`) | 3.0.2 raised `TypeError: Unknown option 'send_default_pii'`; 2.77.0 initializes |
| I3 | `smoke_check.py` called `GET /schedule` without the required `start`/`end` → 422 | Sends a 7-day window | smoke run #15 passes |

**Deploy note:** I1/I2 take effect on Render's next deploy from `main` (auto-deploy). After it deploys, Render logs
should **not** contain "sentry_sdk package is not installed".

## 4. What the team must configure (outside the code)

| # | Owner | Where | What | Needed for |
|---|---|---|---|---|
| T1 | GCP owner | Google Auth Platform → Audience → **Test users** | add every tester's Gmail (e.g. `hello.hamzaali712@gmail.com`) | Calendar connect (#3) |
| T2 | whoever owns a GitHub account for the team | GitHub → Settings → Developer settings → **OAuth Apps → New**: Homepage `https://kairon-api-9inz.onrender.com`, callback `https://kairon-api-9inz.onrender.com/api/v1/integrations/github/callback` | then Render env: `GITHUB_OAUTH_CLIENT_ID`, `GITHUB_OAUTH_CLIENT_SECRET`, `GITHUB_OAUTH_REDIRECT_URI` (= callback) | GitHub (#5); optional |
| T3 | Notion workspace owner | notion.so/my-integrations → **New integration → Public**, redirect `https://kairon-api-9inz.onrender.com/api/v1/integrations/notion/callback` | then Render env: `NOTION_OAUTH_CLIENT_ID`, `NOTION_OAUTH_CLIENT_SECRET`, `NOTION_OAUTH_REDIRECT_URI` | Notion (#6); optional |
| T4 | team | Render env | replace personal `GEMINI_API_KEY`, `GROQ_API_KEY`, `YOUTUBE_API_KEY` with team-owned keys before handing the app to real users (quota and billing follow the key owner) | resilience |
| T5 | team (only if n8n is used) | Render env `INTERNAL_API_TOKEN` (random), same value in n8n's `Authorization: Bearer` header | scheduled syncs (#13) | optional |

If GitHub or Notion is not configured, the app shows the integration as "Not connected" and connecting returns a clean
503. Nothing else breaks ("Kairon works fully without them").

## 5. Quotas to watch

| Provider | Free-tier constraint | Mitigation already in code |
|---|---|---|
| YouTube Data API | 10,000 units/day; one search costs 100 units | per-user cache (`youtube_cache`), so repeated searches cost 0 |
| Groq / Gemini | per-minute request and token limits on free keys | per-provider concurrency limits, job retries with backoff, AI proposals require user confirmation |
| Google Calendar | per-user quota; ample for this app | incremental sync |
