# n8n workflows (Phase 17)

n8n only decides **when** something runs. It calls `POST /api/v1/internal/triggers/{github-sync|calendar-sync|weekly-review}`, which enqueues the same jobs the app uses. All business logic stays in FastAPI, and the worker (`uv run python -m app.workers.runner`) must be running to process the jobs.

| File | Schedule | Effect |
|---|---|---|
| `github-sync.json` | hourly | `github.sync` for users with GitHub connected (or in `error`) |
| `calendar-sync.json` | hourly | `calendar.sync` for users with Google Calendar connected (or in `error`) |
| `weekly-review.json` | Sunday 18:00 UTC | `schedule.reschedule` (reason `system`) for onboarded users |

## Setup
1. Generate a long random token (`python -c "import secrets; print(secrets.token_urlsafe(48))"`) and set it as `INTERNAL_API_TOKEN` in the backend env. Without it the `/internal/*` routes answer 404.
2. In n8n, create a **Header Auth** credential named exactly `Kairon internal token`: name `Authorization`, value `Bearer <token>`. The workflow files reference it by name only; no secret is in this repo.
3. Set `KAIRON_API_URL` (e.g. `https://api.example.com`) in the n8n environment.
4. Import the JSON files, then activate them.

## Safety
- `run_key` is the time slot (hour, or ISO week). A retried or duplicated execution for the same slot creates no new jobs; users with the same job still queued or running are skipped.
- Workflows keep execution data for failures only (`saveDataSuccessExecution: none`) so user counts don't pile up in n8n.
- `/internal/*` is rate-limited (`internal`: 30/min), hidden from the OpenAPI schema, and must never be exposed through the mobile app or a public proxy rule.
