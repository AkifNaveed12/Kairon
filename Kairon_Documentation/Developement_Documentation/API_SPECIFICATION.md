# API_SPECIFICATION.md

# Adaptive Personal Planning System — API Specification

**Status:** API contract baseline  
**Source of truth:** `IDEA.md` + `PLANNING.md` + `ARCHITECTURE.md` + `DATABASE_SCHEMA.md`  
**Backend:** Python + FastAPI  
**Database:** PostgreSQL via Supabase  
**API version:** `/api/v1`  
**Authentication:** Supabase Auth JWT  
**Transport:** HTTPS  
**Primary consumer:** Flutter mobile client  
**Secondary consumers:** controlled integrations, automation workflows, internal jobs

---

# 1. Purpose

This document defines the public and internal API contract for the Adaptive Personal Planning System.

It specifies:

- endpoint structure
- HTTP methods
- authentication
- authorization
- request formats
- response formats
- validation rules
- pagination
- filtering
- sorting
- errors
- idempotency
- concurrency
- rate limiting
- health/readiness
- scheduler APIs
- AI APIs
- file upload APIs
- integrations
- notifications
- progress tracking
- background jobs
- security requirements
- performance requirements
- scalability rules

The objective is:

> Build a predictable, secure, stateless, efficient FastAPI API that can support multiple users and multiple FastAPI instances without changing the core application architecture.

---

# 2. API Architecture

```text
Flutter
   │
   │ HTTPS
   ▼
┌─────────────────────────────┐
│       FastAPI /api/v1       │
│                             │
│ Authentication              │
│ Authorization               │
│ Validation                  │
│ Rate Limiting               │
│ Error Handling              │
└──────────────┬──────────────┘
               │
               ▼
        Application Services
               │
       ┌───────┼────────┐
       │       │        │
       ▼       ▼        ▼
   Scheduler   AI    Integrations
       │       │        │
       └───────┼────────┘
               ▼
          Repositories
               │
               ▼
       PostgreSQL / Supabase
```

The API layer must remain thin.

Preferred flow:

```text
Router
  ↓
Auth dependency
  ↓
Request schema validation
  ↓
Service
  ↓
Repository
  ↓
Database
```

External provider calls must occur through service/integration boundaries.

---

# 3. API Design Principles

Every API must follow these rules.

## 3.1 Statelessness

FastAPI instances must not depend on local process state.

Do not store persistent:

- sessions
- user data
- scheduler state
- jobs
- tokens
- application state

in Python globals.

Any API instance must be capable of serving any authenticated request.

---

# 4. Base URL

Development:

```text
http://localhost:8000/api/v1
```

Production:

```text
https://<api-domain>/api/v1
```

The exact production hostname is deployment-specific.

Never hard-code production URLs inside business logic.

---

# 5. API Versioning

All current endpoints use:

```text
/api/v1
```

Example:

```text
GET /api/v1/tasks
```

Breaking API changes use:

```text
/api/v2
```

Do not silently change V1 request or response semantics.

---

# 6. Content Type

JSON endpoints:

```http
Content-Type: application/json
```

File upload endpoints:

```http
Content-Type: multipart/form-data
```

Responses:

```http
Content-Type: application/json
```

unless returning a specifically documented file/download response.

---

# 7. Authentication

Supabase Auth provides authentication.

Authenticated requests send:

```http
Authorization: Bearer <supabase_access_token>
```

The backend:

```text
1. receives JWT
2. validates JWT
3. extracts authenticated user ID
4. loads/validates user context
5. applies authorization
6. executes service
```

Never accept:

```json
{
  "user_id": "..."
}
```

as the authority for ownership.

The authenticated identity is authoritative.

---

# 8. Authorization

Every protected endpoint must enforce ownership.

Example:

```text
GET /tasks/{task_id}
```

must behave conceptually like:

```sql
SELECT *
FROM tasks
WHERE id = :task_id
  AND user_id = :authenticated_user_id;
```

Never:

```sql
SELECT *
FROM tasks
WHERE id = :task_id;
```

followed by trusting the result.

This protects against IDOR/BOLA vulnerabilities.

---

# 9. Authorization Layers

Use defense in depth:

```text
JWT authentication
       ↓
FastAPI authorization
       ↓
Service-level ownership validation
       ↓
Supabase RLS
       ↓
Database constraints
```

No single layer is assumed to be sufficient.

---

# 10. User ID Handling

The following is forbidden for ownership:

```text
client-provided user_id
query parameter user_id
path parameter user_id
request-body user_id
```

unless the endpoint is explicitly an administrative/system endpoint and has a separate authorization model.

Normal user APIs derive identity from:

```text
authenticated JWT
```

---

# 11. Common Headers

Recommended:

```http
Authorization: Bearer <token>
Content-Type: application/json
Accept: application/json
X-Request-ID: <optional-client-request-id>
Idempotency-Key: <required-for-selected-write-operations>
```

The server should generate a request ID if one is not provided.

The server must not blindly trust client-generated IDs for security decisions.

---

# 12. Request ID

Every request receives a unique request ID.

Example:

```http
X-Request-ID: 01KABC123...
```

The ID should appear in:

- structured logs
- error responses
- tracing context where available

Never use request IDs as authentication or authorization credentials.

---

# 13. Standard Response Envelope

For normal resources, prefer direct predictable JSON responses.

Example:

```json
{
  "id": "uuid",
  "title": "Learn FastAPI",
  "status": "active"
}
```

Do not wrap every response in unnecessary nesting such as:

```json
{
  "success": true,
  "data": {
    ...
  }
}
```

unless a particular endpoint needs metadata.

For collection endpoints, use:

```json
{
  "items": [],
  "pagination": {}
}
```

---

# 14. Standard Error Format

All API errors should use a consistent structure.

```json
{
  "error": {
    "code": "TASK_NOT_FOUND",
    "message": "Task was not found.",
    "request_id": "01KABC123..."
  }
}
```

Validation errors may include structured field details:

```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Request validation failed.",
    "fields": {
      "deadline": "Deadline must be in the future."
    },
    "request_id": "01KABC123..."
  }
}
```

Never expose:

- stack traces
- SQL
- internal file paths
- access tokens
- API keys
- provider secrets
- internal exception messages when unsafe

---

# 15. HTTP Status Codes

Use predictable status codes.

| Status | Meaning |
|---|---|
| `200` | Successful request |
| `201` | Resource created |
| `202` | Accepted for background processing |
| `204` | Successful request with no response body |
| `400` | Malformed/invalid request |
| `401` | Missing/invalid authentication |
| `403` | Authenticated but not authorized |
| `404` | Resource not found |
| `409` | Conflict |
| `413` | Payload too large |
| `415` | Unsupported media type |
| `422` | Schema/business validation failure |
| `429` | Rate limit exceeded |
| `500` | Unexpected server failure |
| `502` | External provider failure |
| `503` | Service/dependency unavailable |
| `504` | External dependency timeout |

Do not use `200` for failed operations.

---

# 16. Resource Not Found vs Unauthorized

For user-owned resources, it is often preferable to return:

```text
404 Not Found
```

when the resource is not accessible to the current user.

This avoids leaking whether another user's UUID exists.

Do not return:

```text
403
```

in cases where doing so would reveal the existence of another user's resource.

---

# 17. Pagination

Collection endpoints must be bounded.

Recommended initial format:

```text
?page=1&limit=20
```

Maximum:

```text
limit <= 100
```

Example:

```http
GET /api/v1/tasks?page=1&limit=20
```

Response:

```json
{
  "items": [],
  "pagination": {
    "page": 1,
    "limit": 20,
    "total": 42,
    "has_next": true
  }
}
```

For very large collections, cursor pagination should be introduced.

---

# 18. Cursor Pagination

For high-volume tables such as:

```text
activity
audit logs
notifications
```

cursor pagination may be preferred.

Example:

```http
GET /api/v1/activity?limit=50&cursor=<opaque_cursor>
```

Never expose raw database implementation details as cursors.

---

# 19. Filtering

Use explicit query parameters.

Example:

```http
GET /api/v1/tasks?status=in_progress&priority=high
```

Allowed filters must be defined by each endpoint.

Do not accept arbitrary SQL-like filters.

Never expose raw SQL through query parameters.

---

# 20. Sorting

Allow only whitelisted fields.

Example:

```http
GET /api/v1/tasks?sort=deadline&order=asc
```

Never directly concatenate user-provided sorting values into SQL.

Map:

```text
deadline
created_at
priority
```

to known SQLAlchemy columns.

---

# 21. Date Range Queries

Use ISO 8601.

Example:

```text
2026-09-20T00:00:00Z
```

For schedule queries:

```http
GET /api/v1/schedule?start=...&end=...
```

The server must validate:

```text
start < end
```

and impose a maximum allowed range where appropriate.

---

# 22. Request Size Limits

All endpoints must have bounded input.

Examples:

```text
JSON body size limit
description length limit
title length limit
array item limit
file size limit
AI prompt length limit
```

Never accept unlimited request bodies.

---

# 23. Idempotency

Use `Idempotency-Key` for operations where duplicate requests could create duplicate side effects.

Especially:

```text
schedule generation
external synchronization
notification creation
file processing
integration actions
```

Example:

```http
Idempotency-Key: 01KABC123...
```

The key must be scoped to:

```text
authenticated user
+
operation
```

and stored/reconciled safely.

---

# 24. Concurrency

For resources that can be edited simultaneously, use:

- `updated_at`
- version fields where needed
- transactions
- conditional updates

Do not overwrite newer data silently.

---

# 25. API Endpoint Inventory

The V1 API is organized into:

```text
Health
Profile
Goals
Roadmaps
Roadmap Items
Resources
Tasks
Dependencies
Availability
Calendar
Schedule
Weekly Targets
Progress
Activity
Notifications
AI
Voice
Timetable Import
Integrations
Google Calendar
GitHub
Notion
YouTube
Dashboard
Admin/System
```

---

# 26. HEALTH APIs

## 26.1 Liveness

```http
GET /health
```

### Authentication

None.

### Purpose

Confirms that the FastAPI process is alive.

### Response

```json
{
  "status": "ok"
}
```

### Status

```text
200
```

### Important rule

Do not make `/health` perform expensive database queries.

It should be extremely cheap.

---

# 27. Readiness

```http
GET /ready
```

### Authentication

None.

### Purpose

Determines whether the service is ready to accept normal traffic.

It may check required dependencies such as:

- PostgreSQL connectivity
- required configuration
- critical service availability

### Response

```json
{
  "status": "ready",
  "database": "ok"
}
```

### Failure

```text
503 Service Unavailable
```

Example:

```json
{
  "status": "not_ready",
  "database": "unavailable"
}
```

Do not expose sensitive connection information.

---

# 28. Health Endpoint Security

Health endpoints must not expose:

```text
database URL
database hostname
credentials
environment variables
package versions unnecessarily
stack traces
internal paths
```

---

# 29. SUPABASE KEEP-ALIVE / HEALTH AUTOMATION

The application should **not** create a fake user-data API solely to keep Supabase active.

If the deployment plan requires a periodic lightweight request, use a dedicated health/readiness mechanism or deployment/platform-supported scheduled action.

A possible internal endpoint is:

```http
GET /internal/health/db
```

but it must be:

- extremely lightweight
- non-mutating
- authenticated/secret-protected if externally exposed
- rate-limited
- not used as a workaround for database design

If a scheduled request is used externally, it should call a safe read-only endpoint.

Example:

```text
External scheduler
      ↓
GET /health
or controlled DB readiness endpoint
```

Do not build an endpoint such as:

```text
POST /keep-alive
```

that writes fake data.

The database should not contain artificial heartbeat records.

---

# 30. PROFILE APIs

## 30.1 Get Profile

```http
GET /api/v1/profile
```

Auth:

```text
Required
```

Response:

```json
{
  "id": "uuid",
  "display_name": "User",
  "avatar_url": null,
  "timezone": "Asia/Karachi",
  "domains": ["studies", "learning"],
  "onboarding_completed": false,
  "preferences": {},
  "created_at": "2026-09-20T10:00:00Z",
  "updated_at": "2026-09-20T10:00:00Z"
}
```

---

# 31. Update Profile

```http
PATCH /api/v1/profile
```

Request:

```json
{
  "display_name": "Muhammad",
  "timezone": "Asia/Karachi",
  "domains": ["studies", "work"],
  "onboarding_completed": true
}
```

All fields optional; unknown fields → `422 VALIDATION_ERROR`.

Validation:

```text
display_name:
1–80 characters, not blank

timezone:
valid IANA timezone

domains:
unique values from studies | learning | work | personal | fitness | projects (max 6)

onboarding_completed:
boolean — client-set until POST /onboarding/complete owns it (planning.md Phase 8)

preferences:
not writable yet — planning preferences arrive in planning.md Phase 10
```

Response:

```text
200
```

with updated profile.

Never allow:

```text
id
user_id
created_at
```

## 31.1 Account (planning.md Phase 1)

```http
GET    /api/v1/account/export   → 200 {"profile": {...}, "jobs": [...]}  (grows as tables are added)
DELETE /api/v1/account          → 204; deletes the Supabase auth user, which cascades to every app row
```

## 31.2 Planning Preferences as implemented (planning.md Phase 10, `feature/planning-preferences`)

- `GET /api/v1/profile` and `PATCH /api/v1/profile` hydrate and validate `preferences` cleanly via `PlanningPreferences`:
  - `day_mode`: `minimum | normal | deep_work` (default `normal`)
  - `minimum_day_minutes` (`15–480`, default `60`), `normal_day_minutes` (`30–720`, default `180`), `deep_work_day_minutes` (`60–960`, default `300`) with `minimum <= normal <= deep_work`
  - `preferred_session_minutes` (`25–120`, default `60`), `break_minutes` (`0–60`, default `10`)
  - `latest_work_time` (`HH:MM`, default `"22:00"`), `sleep_start` (`"23:00"`), `sleep_end` (`"07:00"`) with 4–14h sleep duration and cutoff outside sleep
  - Server computes `active_day_budget_minutes` and rejects conflicting settings or unknown fields (`extra="forbid"`) with `422 VALIDATION_ERROR`.
  - `max_sleep_delay_minutes` (`0–120`, default `0`, 2026-12-11): how far past `sleep_start` the planner may put weekly-target catch-up work, used only when the rest of the week is full.
- Updating `preferences` triggers selective future rescheduling if an active schedule exists. Soft preference scoring guides daily pacing, break spacing, session split size, cutoff preference, and emits `DAY_OVERLOAD` warnings when days exceed budget.

## 31.3 Offline Cache & Sync Queue Support (planning.md Phase 11, `feature/offline-sync`)

- **Optimistic concurrency (`If-Match` & `version`)**:
  - `Profile` now exposes `version` (`>= 1`); `PATCH /api/v1/profile`, `PATCH /api/v1/tasks/{id}`, `PATCH /api/v1/focus-sessions/{id}`, and schedule block mutations (`/schedule/blocks/{id}*`) accept either body `version` or `If-Match` (`"3"`, `W/"3"`, `version-3`, `3`), returning `409 VERSION_CONFLICT` with `fields.server_version` on mismatch.
- **Persistent mutation idempotency (`Idempotency-Key`)**:
  - Backed by `public.idempotency_records` (owner RLS, SHA-256 request body hash check): `POST /tasks`, `PATCH /tasks/{id}`, `POST /tasks/{id}/complete`, `POST/PATCH /tasks/{id}/checklist*`, `PATCH /profile`, `POST/PATCH/finish /focus-sessions*`, and `PATCH/POST /schedule/blocks/{id}*` replay cached responses on duplicate retries and reject key reuse with mismatched payloads (`409 IDEMPOTENCY_KEY_CONFLICT`).
- **Incremental pull cursors (`updated_since`) & `synced_at`**:
  - `GET /api/v1/schedule`, `GET /api/v1/schedule/today` (user-timezone `[today, today+2d)` window), and `GET /api/v1/tasks` accept optional `updated_since` ISO-8601 cursors and return `synced_at` timestamps.
- **Completion conflict safe merge (doc 18 §24)**:
  - Duplicate/concurrent offline completions (`POST /tasks/{id}/complete` and `POST /schedule/blocks/{id}/complete`) on already-completed records return the authoritative completion snapshot without double-counting effort, while server-cancelled/archived tasks and missed/cancelled blocks reject with `409 INVALID_STATUS_TRANSITION`.

`DELETE /account` returns `502 AUTH_PROVIDER_UNAVAILABLE` and deletes nothing if Supabase Auth can't be reached. Both use the `auth` rate-limit category; an `account.deleted` row is written to `audit_logs`.

## 31.2 Auth errors

Missing bearer token → `401 AUTH_REQUIRED`. Bad signature, expired, wrong `aud`/`iss` or malformed token → `401 AUTH_INVALID`. Rate limit → `429 RATE_LIMITED` with `Retry-After`.

to be modified by the client.

---

# 32. GOAL APIs

## 32.1 List Goals

```http
GET /api/v1/goals
```

Query:

```text
status
priority
target_date_from
target_date_to
page
limit
```

Response:

```json
{
  "items": [
    {
      "id": "uuid",
      "title": "Learn AI Engineering",
      "description": "...",
      "status": "active",
      "target_date": "2027-05-01",
      "priority": 5,
      "created_at": "...",
      "updated_at": "..."
    }
  ],
  "pagination": {
    "page": 1,
    "limit": 20,
    "total": 1,
    "has_next": false
  }
}
```

---

# 33. Create Goal

```http
POST /api/v1/goals
```

Request:

```json
{
  "title": "Learn AI Engineering",
  "description": "Build strong AI engineering fundamentals.",
  "target_date": "2027-05-01",
  "priority": 5
}
```

Validation:

```text
title: 1–200 chars
description: max 5000 chars
priority: defined bounded integer
target_date: valid date
```

Response:

```text
201
```

---

# 34. Get Goal

```http
GET /api/v1/goals/{goal_id}
```

Response includes:

```text
goal metadata
roadmap summary
task summary
progress summary
```

Do not automatically return every task/resource in one response.

Use bounded summaries.

---

# 35. Update Goal

```http
PATCH /api/v1/goals/{goal_id}
```

Allowed:

```text
title
description
status
target_date
priority
```

Ownership required.

Response:

```text
200
```

---

# 36. Delete Goal

```http
DELETE /api/v1/goals/{goal_id}
```

Response:

```text
204
```

Deletion semantics must follow database retention rules.

If dependent historical data exists, the service may instead use an archive state.

---

## 36.1 Goals as implemented (planning.md Phase 3)

```text
GET    /api/v1/goals?status=&status=&page=&limit=   newest first; archived only when status=archived is asked for
POST   /api/v1/goals                                201 {title 1–200, description? ≤ 5000, category? (LifeDomain),
                                                    target_date?, priority low|normal|high, status active|planned}
GET    /api/v1/goals/{id}
PATCH  /api/v1/goals/{id}                           any field + status + optional version (409 VERSION_CONFLICT)
DELETE /api/v1/goals/{id}                           204; removes the goal and everything under it
```

`priority` is a label, not the 1–5 integer above. Status moves follow `goals/domain.py`:
planned → active · active → planned/paused/completed · paused → active · completed → active (reopen) ·
archived → active (restore) · anything → archived. Anything else → `409 INVALID_STATUS_TRANSITION`.
`completed_at` is set on completion and cleared when reopened.

`weekly_target_minutes` (2026-12-11, optional, `15–5040`, `null` = none) on create/PATCH/response and in `POST /onboarding/complete` goals: the scheduler keeps the goal's remaining minutes for the current week spread over the days left, refilling missed time inside the same week.

---

# 37. ROADMAP APIs

## 37.1 List Roadmaps

```http
GET /api/v1/roadmaps
```

Filters:

```text
goal_id
status
page
limit
```

---

# 38. Create Roadmap

```http
POST /api/v1/roadmaps
```

Request:

```json
{
  "goal_id": "uuid",
  "title": "FastAPI Roadmap",
  "description": "...",
  "target_date": "2027-01-01"
}
```

Backend must verify:

```text
goal belongs to authenticated user
```

Response:

```text
201
```

---

# 39. Get Roadmap

```http
GET /api/v1/roadmaps/{roadmap_id}
```

Response:

```json
{
  "id": "uuid",
  "goal_id": "uuid",
  "title": "FastAPI Roadmap",
  "description": "...",
  "status": "active",
  "target_date": "2027-01-01",
  "items_count": 12
}
```

Do not return an unbounded task tree by default.

---

# 40. Update Roadmap

```http
PATCH /api/v1/roadmaps/{roadmap_id}
```

Allowed:

```text
title
description
status
target_date
```

---

# 41. Delete Roadmap

```http
DELETE /api/v1/roadmaps/{roadmap_id}
```

Response:

```text
204
```

Dependent entities must follow defined deletion/archival behavior.

---

# 42. ROADMAP ITEM APIs

## 42.1 List Items

```http
GET /api/v1/roadmaps/{roadmap_id}/items
```

Query:

```text
parent_item_id
status
```

Response:

```json
{
  "items": [
    {
      "id": "uuid",
      "roadmap_id": "uuid",
      "parent_item_id": null,
      "title": "NumPy",
      "description": "...",
      "position": 2,
      "status": "active",
      "estimated_minutes": 300,
      "target_date": "2026-10-01"
    }
  ]
}
```

---

# 43. Create Roadmap Item

```http
POST /api/v1/roadmaps/{roadmap_id}/items
```

Request:

```json
{
  "parent_item_id": null,
  "title": "NumPy",
  "description": "Learn NumPy fundamentals.",
  "position": 2,
  "estimated_minutes": 300,
  "target_date": "2026-10-01"
}
```

Validation:

```text
roadmap ownership
parent ownership
no self-reference
no cycle
position valid
estimated_minutes > 0
```

---

# 44. Update Roadmap Item

```http
PATCH /api/v1/roadmaps/{roadmap_id}/items/{item_id}
```

Allowed:

```text
title
description
parent_item_id
position
status
estimated_minutes
target_date
```

Cycle detection is mandatory when changing `parent_item_id`.

---

# 45. Delete Roadmap Item

```http
DELETE /api/v1/roadmaps/{roadmap_id}/items/{item_id}
```

Response:

```text
204
```

If tasks depend on the item, deletion must either:

- be rejected with `409`, or
- follow explicit cascade/archive semantics.

Never silently orphan tasks.

---

## 45.1 Roadmaps as implemented (planning.md Phase 4)

```text
GET    /api/v1/roadmaps?goal_id=&page=&limit=          page of {…, items_count, completed_count, progress_percent}
POST   /api/v1/roadmaps                                201 {goal_id (must be the caller's), title, description? ≤ 400, target_date?}
GET    /api/v1/roadmaps/{id}                           summary with derived progress
PATCH  /api/v1/roadmaps/{id}                           title, description, status active|completed|archived, target_date
DELETE /api/v1/roadmaps/{id}                           204, items cascade
GET    /api/v1/roadmaps/{id}/items                     every item (≤ 500), flat, with prerequisite_ids
POST   /api/v1/roadmaps/{id}/items                     201 {title, description? ≤ 2000, parent_item_id?, position? (default: last),
                                                        estimated_minutes? 1–100000, target_date?}
PATCH  /api/v1/roadmaps/{id}/items/{item_id}           any field + status todo|in_progress|completed|skipped + version
DELETE /api/v1/roadmaps/{id}/items/{item_id}           204, sub-items cascade, siblings renumbered
POST   /api/v1/roadmaps/{id}/items/reorder             {parent_item_id?, item_ids: every sibling exactly once} → items
PUT    /api/v1/roadmaps/{id}/items/{item_id}/prerequisites   {prerequisite_ids ≤ 50, same roadmap} → item
```

Positions are gap-free per level. Nesting is limited to 5 levels and a parent can't move under its own descendant
(`422`). Prerequisite cycles → `409 DEPENDENCY_CYCLE`. Progress = completed ÷ (items − skipped), never stored.

---

# 46. RESOURCE APIs

## 46.1 List Resources

```http
GET /api/v1/resources
```

Filters:

```text
goal_id
roadmap_id
resource_type
provider
page
limit
```

---

## 46.1 Resources as implemented (planning.md Phase 5)

```text
GET    /api/v1/resources?goal_id=&roadmap_item_id=&type=&page=&limit=   page, newest first
POST   /api/v1/resources        201 {title? (default: link host), url? http(s) only ≤ 2048, type course|book|docs|video|website|article,
                                progress_percent 0–100, metadata ≤ 2 KB, goal_ids ≤ 50, roadmap_item_ids ≤ 50}
GET    /api/v1/resources/{id}
PATCH  /api/v1/resources/{id}   title, url, type, progress_percent, metadata (provider follows the url)
PUT    /api/v1/resources/{id}/links   {goal_ids, roadmap_item_ids} replaces every link
DELETE /api/v1/resources/{id}   204
```

URLs are trimmed, host lower-cased; `javascript:`, `file:`, `intent:`, `data:`, credentials in the URL, bare hosts
without a dot and control characters → `422` with a field message. Links only to the caller's own goals/steps (`422`
otherwise). The server never fetches the URL (metadata fetching with SSRF guards is Phase 19).
`GET /account/export` now includes every app table owned by the user.

---

# 47. Create Resource

```http
POST /api/v1/resources
```

Request:

```json
{
  "title": "FastAPI Documentation",
  "resource_type": "documentation",
  "url": "https://fastapi.tiangolo.com/",
  "provider": "fastapi",
  "goal_id": "uuid",
  "roadmap_id": "uuid",
  "metadata": {}
}
```

Validation:

```text
title: bounded
url: valid HTTPS/allowed URL
metadata: bounded JSON
```

Do not accept dangerous URL schemes such as:

```text
javascript:
data:
file:
```

unless a specific safe use case requires them.

---

# 48. Get Resource

```http
GET /api/v1/resources/{resource_id}
```

---

# 49. Update Resource

```http
PATCH /api/v1/resources/{resource_id}
```

Allowed:

```text
title
description/metadata
url
resource_type
goal_id
roadmap_id
```

All referenced resources must belong to the same user.

---

# 50. Delete Resource

```http
DELETE /api/v1/resources/{resource_id}
```

---

# 51. TASK APIs

Tasks are a central API resource.

## 51.1 List Tasks

```http
GET /api/v1/tasks
```

Filters:

```text
status
priority
goal_id
roadmap_item_id
weekly_target_id
deadline_from
deadline_to
search
page
limit
sort
order
```

Example:

```http
GET /api/v1/tasks?status=in_progress&sort=deadline&order=asc&page=1&limit=20
```

---

# 52. Create Task

```http
POST /api/v1/tasks
```

Request:

```json
{
  "title": "Complete NumPy exercises",
  "description": "Finish array manipulation exercises.",
  "goal_id": "uuid",
  "roadmap_item_id": "uuid",
  "weekly_target_id": "uuid",
  "priority": "high",
  "original_estimate_minutes": 90,
  "deadline": "2026-09-25T18:00:00Z",
  "is_locked": false
}
```

Backend derives:

```text
user_id
remaining_minutes = original_estimate_minutes
status = initial task state
```

Never trust client-provided:

```text
user_id
remaining_minutes
```

---

# 53. Task Validation

Required:

```text
title not empty
title <= configured max
original_estimate_minutes > 0
remaining_minutes >= 0
deadline valid if supplied
goal belongs to user
roadmap item belongs to user
weekly target belongs to user
```

If a roadmap item belongs to a different goal, reject the request.

---

# 54. Get Task

```http
GET /api/v1/tasks/{task_id}
```

Response:

```json
{
  "id": "uuid",
  "title": "Complete NumPy exercises",
  "description": "...",
  "status": "in_progress",
  "priority": "high",
  "original_estimate_minutes": 90,
  "remaining_minutes": 45,
  "deadline": "2026-09-25T18:00:00Z",
  "is_locked": false,
  "goal_id": "uuid",
  "roadmap_item_id": "uuid",
  "weekly_target_id": "uuid",
  "created_at": "...",
  "updated_at": "..."
}
```

---

# 55. Update Task

```http
PATCH /api/v1/tasks/{task_id}
```

Allowed:

```text
title
description
priority
deadline
status
goal_id
roadmap_item_id
weekly_target_id
is_locked
```

Changing relationships requires ownership validation.

Changing status may trigger progress/scheduling logic.

---

# 56. Complete Task

Instead of forcing all behavior through generic PATCH, provide a semantic endpoint:

```http
POST /api/v1/tasks/{task_id}/complete
```

Request:

```json
{
  "actual_minutes": 75
}
```

The backend:

```text
validates task
→ records progress
→ sets task completion state
→ updates schedule if necessary
→ creates audit event
```

Response:

```json
{
  "task": {...},
  "progress": {...},
  "schedule_updated": true
}
```

---

# 57. Pause Task

```http
POST /api/v1/tasks/{task_id}/pause
```

No body required.

Response:

```json
{
  "task": {...}
}
```

---

# 58. Resume Task

```http
POST /api/v1/tasks/{task_id}/resume
```

---

# 59. Archive Task

```http
POST /api/v1/tasks/{task_id}/archive
```

---

# 60. Delete Task

```http
DELETE /api/v1/tasks/{task_id}
```

If historical schedule/progress data depends on the task, the service must apply defined retention semantics.

Do not silently destroy audit history.

---

# 61. TASK DEPENDENCY APIs

## 61.1 List Dependencies

```http
GET /api/v1/tasks/{task_id}/dependencies
```

Response:

```json
{
  "dependencies": [
    {
      "id": "uuid",
      "task_id": "uuid",
      "depends_on_task_id": "uuid",
      "dependency_type": "blocks"
    }
  ]
}
```

---

# 62. Create Dependency

```http
POST /api/v1/tasks/{task_id}/dependencies
```

Request:

```json
{
  "depends_on_task_id": "uuid",
  "dependency_type": "blocks"
}
```

Validation:

```text
both tasks belong to user
task_id != depends_on_task_id
dependency does not create a cycle
```

Response:

```text
201
```

---

# 63. Delete Dependency

```http
DELETE /api/v1/tasks/{task_id}/dependencies/{dependency_id}
```

---

# 63.1 As implemented (planning.md Phase 7, `feature/tasks-focus`)

Implemented task, dependency, and checklist endpoints under `/api/v1/tasks`:

- `GET /api/v1/tasks` (filters: `goal_id`, `roadmap_item_id`, `status[]`; hides `archived` by default; paginated).
- `POST /api/v1/tasks` (`201`, cross-checks owned goal/step/target consistency; derives `goal_id` from `roadmap_item_id`/`weekly_target_id` if omitted; sets `remaining_minutes = original_estimate_minutes`).
- `GET / PATCH / DELETE /api/v1/tasks/{task_id}` (optimistic `version` conflict → `409 VERSION_CONFLICT`; keeps `original_estimate_minutes` immutable; `DELETE` retains historical `progress_records`/`focus_sessions`/`activity_records` with `task_id = null`).
- `POST /api/v1/tasks/{task_id}/complete` (`actual_minutes` default 0, records `progress_records` + `activity_records`), `/pause`, `/resume`, `/archive`.
- `GET / POST / DELETE /api/v1/tasks/{task_id}/dependencies[/{dependency_id}]` (self-dependency → `422`, duplicate → `409`, cycle → `409 DEPENDENCY_CYCLE`).
- `GET / POST / PATCH / DELETE /api/v1/tasks/{task_id}/checklist[/{item_id}]` (max 200 items, position-ordered).

Focus sessions (`/api/v1/focus-sessions`, planning.md §13):

- `GET /api/v1/focus-sessions` (`task_id` filter, paginated) and `POST /api/v1/focus-sessions` (`201`, moves task to `in_progress`).
- `GET / PATCH /api/v1/focus-sessions/{session_id}` (note saved and synced to task note).
- `POST /api/v1/focus-sessions/{session_id}/pause`, `/resume` (idempotent when already paused/active; accumulates `paused_total_seconds`).
- `POST /api/v1/focus-sessions/{session_id}/finish` (idempotent repeat finish; updates task remaining/actual effort and appends `progress_records` + `activity_records` in one transaction).

---

# 64. AVAILABILITY APIs

## 64.1 List Availability

```http
GET /api/v1/availability
```

Response:

```json
{
  "items": [
    {
      "id": "uuid",
      "weekday": 1,
      "start_time": "18:00:00",
      "end_time": "22:00:00",
      "is_active": true,
      "valid_from": null,
      "valid_until": null
    }
  ]
}
```

---

# 65. Create Availability Rule

```http
POST /api/v1/availability
```

Request:

```json
{
  "weekday": 1,
  "start_time": "18:00",
  "end_time": "22:00",
  "valid_from": null,
  "valid_until": null
}
```

Validation:

```text
weekday: valid range
start_time < end_time
valid_from <= valid_until
```

---

# 66. Update Availability

```http
PATCH /api/v1/availability/{availability_id}
```

---

# 67. Delete Availability

```http
DELETE /api/v1/availability/{availability_id}
```

---

# 68. CALENDAR APIs

## 68.1 List Calendar Events

```http
GET /api/v1/calendar/events
```

Query:

```text
start
end
source
fixed
page
limit
```

Maximum query range should be bounded.

---

# 69. Create Calendar Event

```http
POST /api/v1/calendar/events
```

Request:

```json
{
  "title": "University Lecture",
  "start_at": "2026-09-21T08:00:00Z",
  "end_at": "2026-09-21T10:00:00Z",
  "is_fixed": true,
  "is_all_day": false
}
```

Validation:

```text
start_at < end_at
valid timezone-aware timestamps
title bounded
```

---

# 70. Get Calendar Event

```http
GET /api/v1/calendar/events/{event_id}
```

---

# 71. Update Calendar Event

```http
PATCH /api/v1/calendar/events/{event_id}
```

If the event is externally synchronized, provider sync behavior must be triggered safely.

---

# 72. Delete Calendar Event

```http
DELETE /api/v1/calendar/events/{event_id}
```

If provider-owned:

```text
delete/unsync according to provider policy
```

Never silently break provider synchronization state.

---

## 72.1 Fixed schedule as implemented (planning.md Phase 2)

All routes need a bearer token; ids belong to the caller or return `404 *_NOT_FOUND`.

```text
GET    /api/v1/calendar/events?source=&fixed=&page=&limit=   page envelope (§17)
POST   /api/v1/calendar/events                              201 event
GET    /api/v1/calendar/events/{id}
PATCH  /api/v1/calendar/events/{id}                         optional "version" → 409 VERSION_CONFLICT on mismatch
DELETE /api/v1/calendar/events/{id}                         204
GET    /api/v1/calendar/occurrences?start=&end=             recurring events expanded, ≤ 62 days, aware datetimes
GET    /api/v1/availability?page=&limit=
POST   /api/v1/availability                                 201 rule
PATCH  /api/v1/availability/{id}
DELETE /api/v1/availability/{id}                            204
GET    /api/v1/availability/free?start=YYYY-MM-DD&end=      free windows (≤ 31 local days, profile timezone)
```

Event body: `title` (1–200), `location?` (≤ 200), `start_at`/`end_at` (timezone-aware, end > start, ≤ 24 h),
`timezone?` (IANA, defaults to the profile), `recurrence_weekdays?` (unique ISO 1–7), `recurrence_until?` (date, repeating
events only), `is_fixed` (default true). Response adds `id, source (manual|import|google), version, created_at, updated_at`.
Events from `import`/`google` only accept `is_fixed` changes (`409 PROVIDER_OWNED`).

Rule body: `weekday` (ISO 1–7), `start_time`, `end_time` (end ≤ start = overnight), `kind` (available|blocked|sleep),
`valid_from?`, `valid_until?`, `is_active`. Free time = available rules (whole day when none) − blocked/sleep rules − fixed events.

Errors: `409 SCHEDULE_CONFLICT` when a fixed event overlaps another fixed event within ~6 months —
`fields: {conflict_event_id, conflict_start_at, start_at}`; `422 INVALID_RANGE` for an empty or too-long window.

---

# 73. SCHEDULE APIs

Scheduling is a critical subsystem.

## 73.1 Get Schedule

```http
GET /api/v1/schedule
```

Required:

```text
start
end
```

Example:

```http
GET /api/v1/schedule?start=2026-09-21T00:00:00Z&end=2026-09-28T00:00:00Z
```

Response:

```json
{
  "items": [
    {
      "id": "uuid",
      "task_id": "uuid",
      "start_at": "...",
      "end_at": "...",
      "status": "planned",
      "source": "scheduler",
      "is_locked": false
    }
  ],
  "planning_window": {
    "start": "...",
    "end": "..."
  }
}
```

---

# 74. Generate Schedule

```http
POST /api/v1/schedule/generate
```

Request:

```json
{
  "start": "2026-09-21T00:00:00Z",
  "end": "2026-09-28T00:00:00Z",
  "reason": "manual"
}
```

Allowed reasons:

```text
manual
task_created
deadline_changed
availability_changed
progress_changed
missed_session
calendar_changed
system
```

The backend:

```text
authenticate
→ validate window
→ build PlanningContext
→ run scheduler
→ validate output
→ transactionally persist changes
```

Response:

```json
{
  "schedule_run_id": "uuid",
  "status": "completed",
  "blocks_created": 12,
  "blocks_updated": 3,
  "blocks_removed": 2,
  "planning_window": {
    "start": "...",
    "end": "..."
  }
}
```

---

# 75. Schedule Generation Security

Never accept arbitrary scheduler instructions such as:

```json
{
  "ignore_fixed_events": true
}
```

from clients.

Hard constraints are server-controlled.

The client may request a generation, not override scheduling safety rules.

---

# 76. Schedule Generation Idempotency

Require:

```http
Idempotency-Key
```

for manual schedule-generation requests if the endpoint can be retried.

Repeated identical requests should not create duplicate schedule blocks.

---

# 77. Get Schedule Run

```http
GET /api/v1/schedule/runs/{schedule_run_id}
```

Response:

```json
{
  "id": "uuid",
  "status": "completed",
  "reason": "manual",
  "created_at": "...",
  "blocks_created": 12,
  "blocks_updated": 3
}
```

If a dedicated `schedule_runs` table is not yet implemented, this endpoint should not be exposed until schedule-run persistence is introduced.

---

# 78. Update Schedule Block

```http
PATCH /api/v1/schedule/blocks/{block_id}
```

Allowed:

```text
start_at
end_at
status
is_locked
```

Manual modifications must be validated against:

- fixed events
- availability
- conflicts
- task state

---

# 79. Lock Schedule Block

```http
POST /api/v1/schedule/blocks/{block_id}/lock
```

Locked blocks become protected from automatic rescheduling unless explicitly unlocked.

---

# 80. Unlock Schedule Block

```http
POST /api/v1/schedule/blocks/{block_id}/unlock
```

---

## 80.1 Scheduler V1, Onboarding Submit & Jobs as implemented (planning.md Phase 8, `feature/scheduler-v1`)

- `POST /api/v1/onboarding/complete` (`Idempotency-Key` header supported): sets `profile.onboarding_completed = true`, commits optional domains/inline goals/tasks, creates starter 45m tasks for active onboarding goals without open tasks, and enqueues a `schedule.generate` job (`job_id`).
- `GET /api/v1/jobs/{job_id}`: returns `{id, type, status, stage (goals|schedule|roadmap|time|plan), result, error, attempts, max_attempts, ...}` (`404 JOB_NOT_FOUND` for other users).
- `POST /api/v1/schedule/generate` (`Idempotency-Key` header supported): validates `[start, end)` (`<= 31 days`; defaults to `[today, today+7d)` in user timezone), rejects unknown rules (`extra="forbid"` → `422`), builds `PlanningContext`, allocates deterministic split blocks (`<= 90m`, respecting fixed events, availability/sleep, locked/completed blocks, and task dependencies), validates invariants, and writes `schedule_runs`, `schedule_blocks`, `schedule_changes` atomically.
- `GET /api/v1/schedule?start&end`: returns `{items, fixed_occurrences (server-expanded calendar commitments), planning_window, latest_run}`.
- `GET /api/v1/schedule/runs/{run_id}`, `POST /api/v1/schedule/blocks/{block_id}/lock`, and `POST /api/v1/schedule/blocks/{block_id}/unlock`.

---

# 81. Complete Schedule Block

```http
POST /api/v1/schedule/blocks/{block_id}/complete
```

Request:

```json
{
  "actual_minutes": 55
}
```

Response:

```json
{
  "block": {...},
  "progress": {...},
  "schedule_updated": true
}
```

---

# 82. Miss Schedule Block

```http
POST /api/v1/schedule/blocks/{block_id}/miss
```

Response:

```json
{
  "block": {...},
  "rescheduling": {
    "triggered": true,
    "status": "completed"
  }
}
```

---

# 83. Partial Schedule Block Completion

```http
POST /api/v1/schedule/blocks/{block_id}/partial
```

Request:

```json
{
  "actual_minutes": 35
}
```

The backend calculates:

```text
remaining task effort
```

rather than trusting a client-provided remaining value.

---

## 83.1 Dynamic Rescheduling & Change Explanations as implemented (planning.md Phase 9, `feature/dynamic-rescheduling`)

- `GET /api/v1/schedule?start&end` and `POST /api/v1/schedule/generate`: include `planning_version` (from `profiles.planning_version`) for optimistic stale-schedule protection.
- `POST /api/v1/schedule/reschedule` (`Idempotency-Key` supported): runs selective horizon rescheduling via `scheduling/engine`, preserving completed/missed/partially_completed/manual/fixed/locked blocks, writing diffed `schedule_changes` (`created|moved|resized|removed`) with human-readable reasons, and bumping `planning_version` under `profiles FOR UPDATE`. Supports optional `expected_planning_version` (`409 VERSION_CONFLICT` if stale).
- `GET /api/v1/schedule/changes?since=&run_id=&limit=`: returns `{items, latest_run, planning_version}` with enriched `task_title`, before/after timestamps, action, and explanation text.
- `PATCH /api/v1/schedule/blocks/{block_id}`: moves/resizes/locks an active session block (`extra="forbid"`, validates `version` + `expected_planning_version` → `409 VERSION_CONFLICT`, rejects fixed/block overlaps → `409 SCHEDULE_CONFLICT` and non-available hours → `409 OUTSIDE_AVAILABILITY`), logs `manual_reschedule` activity and `ScheduleChange`.
- `POST /api/v1/schedule/blocks/{block_id}/complete`, `.../miss`, `.../partial`: enforce transition rules and stale version checks, update task effort via `progress/domain.apply_work_to_effort`, write `ProgressRecord` + `ActivityRecord`, and selectively replan affected future slots. Also auto-triggered on task create/deadline/effort/status changes, fixed calendar event changes, availability rule updates, focus session finish, and `schedule.reschedule` worker jobs.

---

# 84. WEEKLY TARGET APIs

## 84.1 List Weekly Targets

```http
GET /api/v1/weekly-targets
```

Query:

```text
week_start
goal_id
page
limit
```

---

# 85. Create Weekly Target

```http
POST /api/v1/weekly-targets
```

Request:

```json
{
  "goal_id": "uuid",
  "week_start": "2026-09-21",
  "target_minutes": 420
}
```

Validation:

```text
goal belongs to user
target_minutes > 0
week_start normalized
```

---

# 86. Update Weekly Target

```http
PATCH /api/v1/weekly-targets/{target_id}
```

Allowed:

```text
target_minutes
status
```

`completed_minutes` should normally be derived from progress rather than trusted from the client.

---

## 86.1 Weekly targets as implemented (planning.md Phase 6)

```text
GET    /api/v1/weekly-targets?week_start=&goal_id=&page=&limit=   week_start: any day → that week's Monday
POST   /api/v1/weekly-targets         201 {goal_id (caller's), week_start? (default: this week in the profile timezone),
                                      metric minutes|sessions|items (default minutes), target_value 1–100000}
GET    /api/v1/weekly-targets/{id}
PATCH  /api/v1/weekly-targets/{id}    {target_value, version?} → 409 VERSION_CONFLICT on a stale version
DELETE /api/v1/weekly-targets/{id}    204
```

Response adds `completed_value` and `progress_percent` (capped at 100), computed on read, never stored:
`items` = roadmap steps of the goal completed in [Monday 00:00, next Monday 00:00) in the user's timezone;
`minutes`/`sessions` = 0 until progress records exist (Phase 7). One target per goal, week and metric → `409 CONFLICT`.
Supersedes `target_minutes` / `completed_minutes` / `status` above.

---

# 87. PROGRESS APIs

## 87.1 Record Progress

```http
POST /api/v1/progress
```

Request:

```json
{
  "task_id": "uuid",
  "schedule_block_id": "uuid",
  "actual_minutes": 45,
  "status": "completed"
}
```

The backend calculates/update:

```text
remaining_minutes
task state
weekly progress
```

inside a controlled transaction.

---

# 88. Get Task Progress

```http
GET /api/v1/tasks/{task_id}/progress
```

Response:

```json
{
  "items": [
    {
      "id": "uuid",
      "planned_minutes": 60,
      "actual_minutes": 45,
      "remaining_minutes": 15,
      "status": "partial",
      "recorded_at": "..."
    }
  ]
}
```

Paginate if historical records become large.

---

# 89. Get Progress Summary

```http
GET /api/v1/progress/summary
```

Query:

```text
start
end
goal_id
```

Response:

```json
{
  "planned_minutes": 600,
  "actual_minutes": 520,
  "completion_rate": 0.8667,
  "tasks_completed": 8,
  "tasks_missed": 2
}
```

The server calculates these values.

---

# 90. ACTIVITY APIs

Activity is mostly system-generated.

## Get Activity

```http
GET /api/v1/activity
```

Query:

```text
start
end
task_id
activity_type
cursor
limit
```

Users should not be allowed to fabricate arbitrary activity records.

---

## 90.1 Progress & Activity as implemented (planning.md Phase 7)

- `GET /api/v1/tasks/{task_id}/progress` — paginated `ProgressRecord` history for an owned task (`404` otherwise).
- `GET /api/v1/progress/summary` (`start`, `end`, `goal_id`) — aggregates `planned_minutes`, `actual_minutes`, `completion_rate`, `tasks_completed`, `tasks_missed`.
- `GET /api/v1/activity` (`start`, `end`, `task_id`, `activity_type`, paginated) — read-only chronological event stream.
- `GET /api/v1/weekly-targets` now computes `minutes` (`sum(actual_minutes)`) and `sessions` (`count`) from `progress_records` (`completed` / `partial`) inside `[week_start, week_start + 7d)` in the profile's timezone.

---

# 91. NOTIFICATION APIs

## 91.1 List Notifications

```http
GET /api/v1/notifications
```

Filters:

```text
status
type
page
limit
```

---

# 92. Mark Notification Read

```http
POST /api/v1/notifications/{notification_id}/read
```

Response:

```text
200
```

---

# 93. Dismiss Notification

```http
POST /api/v1/notifications/{notification_id}/dismiss
```

---

# 94. AI APIs

AI endpoints must never bypass application validation.

---

# 95. AI Planning Assistant

```http
POST /api/v1/ai/assistant
```

Request:

```json
{
  "message": "I have two hours tonight and need to finish my NumPy tasks."
}
```

Validation:

```text
message length bounded
no arbitrary system prompt
no provider configuration from client
```

Response:

```json
{
  "message": "I found 2 hours of available time tonight...",
  "suggestions": [
    {
      "type": "schedule_change",
      "task_id": "uuid",
      "reason": "..."
    }
  ]
}
```

The assistant proposes.

The scheduler/service layer decides whether a change is valid.

## 95.1 Phase 14 Implemented Planning Assistant (`POST /api/v1/ai/assistant`)

- Accepts `{ message (2..2000), goal_id? }` + optional `Idempotency-Key`.
- Enforces `ai_daily_requests_per_user`, isolates input inside `<untrusted_message>...</untrusted_message>`, validates strict `ModelAssistantOutput` (`extra="forbid"`), and persists actionable suggestions as `public.ai_proposals` (`source: "assistant"`, `status: "pending_confirmation"`).
- `action.type = "reschedule"` creates an unapplied proposal; confirming via `POST /api/v1/ai/proposals/{id}/confirm` executes deterministic `rescheduling_service.reschedule` (scheduler stays authoritative).

---

# 96. AI Goal Extraction

```http
POST /api/v1/ai/extract-goal
```

Request:

```json
{
  "text": "I want to become comfortable with FastAPI in six weeks."
}
```

Response:

```json
{
  "proposal": {
    "title": "Learn FastAPI",
    "target_window_weeks": 6,
    "description": null
  }
}
```

This is a proposal.

It is not automatically persisted.

---

# 97. Confirm AI Goal

```http
POST /api/v1/goals/confirm-ai
```

Request:

```json
{
  "proposal": {
    "title": "Learn FastAPI",
    "target_date": "2026-11-01",
    "description": null
  }
}
```

The backend validates and creates the real goal.

This prevents AI from directly mutating critical state.

---

# 98. AI Roadmap Extraction

```http
POST /api/v1/ai/extract-roadmap
```

Request:

```json
{
  "goal": "Learn FastAPI",
  "context": "Beginner backend developer"
}
```

Response:

```json
{
  "roadmap": {
    "title": "FastAPI Learning Roadmap",
    "items": [
      {
        "title": "HTTP fundamentals",
        "estimated_minutes": 120
      },
      {
        "title": "FastAPI fundamentals",
        "estimated_minutes": 300
      }
    ]
  }
}
```

The client reviews before persistence.

## 98.1 Phase 14 Implemented Roadmap Extraction (`POST /api/v1/ai/extract-roadmap`) & Direct Private File Upload (`POST /api/v1/files`)

- `POST /api/v1/files` (multipart `file`) validates PDF/PNG/JPEG via Phase 13 magic-byte, decompression-bomb, and active-content checks (`<= 10 MB`) and stores privately in `user-uploads`, returning `FileOut`.
- `POST /api/v1/ai/extract-roadmap` accepts `{ goal_id?, goal?, text?, context?, file_id?, source_url? }`, checks daily budget + `http(s)` URL validity (`resources/domain`), and returns `202 Accepted` with `{ job_id, status: "queued" }`.
- Worker `roadmap.extract` calls `ModelRouter` (document vision for `file_id` or structured LLM for notes), rejects prompt injection & circular `parent_ref`/`depends_on` graphs via `roadmaps/domain`, deduplicates repeated item titles and unsafe links, and saves an `ai_proposals` row (`proposal_type: "roadmap"`, `source: "roadmap_ai"`).
- Confirming via `POST /api/v1/ai/proposals/{proposal_id}/confirm` (`Idempotency-Key`, optional `title`, `description`, `selected_refs`) atomically creates `Roadmap`, ordered nested `RoadmapItem`s, acyclic `RoadmapItemPrerequisite`s, and deduplicated `Resource` links via Phase 3–5 services.

---

# 99. Voice API

## Transcribe Voice

```http
POST /api/v1/ai/voice/transcribe
```

Content:

```text
multipart/form-data
```

Field:

```text
file
```

Constraints:

```text
maximum duration
maximum file size
allowed audio MIME types
```

Response:

```json
{
  "transcript": "I want to learn FastAPI in six weeks."
}
```

Do not permanently store raw audio unless explicitly required.

---

# 100. Voice-to-Structured-Intent

```http
POST /api/v1/ai/voice/parse
```

Request:

```json
{
  "transcript": "I want to study Python every evening for one hour."
}
```

Response:

```json
{
  "intent": {
    "type": "availability_or_goal",
    "data": {
      "preferred_duration_minutes": 60
    }
  }
}
```

The result requires application validation before persistence.

## 100.1 Voice & Proposal lifecycle as implemented (planning.md Phase 12, `feature/voice-input`)

- `POST /api/v1/ai/voice/transcribe`: multipart upload (`audio/wav`, `audio/mpeg`, `audio/mp4`, `audio/m4a`, `audio/aac`, `audio/ogg`, `audio/webm`), enforces `<= 10 MB` and `<= 120s`, rejects HTML/executable spoofing and empty audio/speech (`413`, `415`, `422`), discards raw audio immediately, and never persists raw transcripts.
- `POST /api/v1/ai/voice/parse`: delimiter-isolated prompt (`<untrusted_transcript>`), Groq fast LLM with Gemini secondary fallback (`ModelRouter`), strict `ModelVoiceOutput` (`extra="forbid"`, bounded enums/ranges), ambiguous-time clarification detection (`needs_clarification`), and per-user daily budget enforcement (`429 AI_BUDGET_EXCEEDED`). Creates a 24h `ai_proposals` record (`pending_confirmation`) with zero premature persistence.
- `GET /api/v1/ai/proposals/{proposal_id}`, `POST /api/v1/ai/proposals/{proposal_id}/confirm` (`Idempotency-Key` supported, accepts editable field overrides, persists atomically via owning `goals`/`tasks`/`availability`/`roadmaps` service), and `POST /api/v1/ai/proposals/{proposal_id}/reject`.

---

# 101. TIMETABLE APIs

## 101.1 Upload Timetable

```http
POST /api/v1/timetable/import
```

Content:

```text
multipart/form-data
```

Field:

```text
file
```

Allowed:

```text
PDF
JPEG
PNG
```

subject to configured limits.

---

# 102. Timetable Upload Security

Validate:

```text
extension
MIME type
file signature where appropriate
file size
filename
content
```

Use private Supabase Storage.

Never trust the filename extension.

---

# 103. Timetable Import Response

If extraction is synchronous and small:

```json
{
  "import_id": "uuid",
  "status": "review_required",
  "events": [
    {
      "title": "Software Engineering",
      "weekday": 1,
      "start_time": "10:00",
      "end_time": "11:30"
    }
  ]
}
```

For expensive extraction:

```text
202 Accepted
```

with:

```json
{
  "import_id": "uuid",
  "status": "processing"
}
```

---

# 104. Get Timetable Import

```http
GET /api/v1/timetable/imports/{import_id}
```

Response:

```json
{
  "id": "uuid",
  "status": "review_required",
  "events": []
}
```

---

# 105. Confirm Timetable

```http
POST /api/v1/timetable/imports/{import_id}/confirm
```

Request:

```json
{
  "event_ids": ["uuid", "uuid"]
}
```

The backend validates all extracted events before persistence.

---

# 106. Reject Timetable Import

```http
POST /api/v1/timetable/imports/{import_id}/reject
```

Temporary extraction state can then be cleaned according to retention policy.

## 106.1 Phase 13 Implemented Endpoints (Timetable Import & Private Files)

- `POST /api/v1/files/upload-url` (`filename`, `mime`, `size`, `sha256`) → creates `public.files` record using opaque `{user_id}/{uuid4()}{safe_ext}` key in private `user-uploads` bucket, checks `(user_id, sha256)` dedupe, and returns short-lived upload credentials (`deduplicated`, `existing_import_id`, `expires_in: 60`).
- `GET /api/v1/files/{file_id}/signed-url` → owner-checked short-lived signed download URL (`expires_in: 60`).
- `POST /api/v1/timetable/import` (multipart `file`) → validates magic bytes, PNG dimensions (`<= 10000x10000`), PDF active-content blocks (`/JavaScript`, `/JS`, `/Launch`, `/RichMedia`) & `<= 25` pages, `<= 10 MB` cap, SHA-256 deduplicates reusable imports (`200`), or uploads privately + queues `timetable.extract` (`202` + `BackgroundTasks`).
- `POST /api/v1/timetable/import-file` (`{ file_id }`) → validates already-uploaded private object and starts/deduplicates `timetable.extract`.
- `GET /api/v1/timetable/imports/{import_id}` → returns `TimetableImportOut` (`status`, `deduplicated`, `events` with per-row `status: "ok" | "conflict"` & `conflicts[]`, `errors`).
- `POST /api/v1/timetable/imports/{import_id}/confirm` (`Idempotency-Key` optional/supported, body `{ events }`) → atomically creates recurring `calendar_events` (`source: "import"`, `external_id: "timetable:{import_id}:{ref}"`) and triggers rescheduling once (`TimetableConfirmOut`).
- `POST /api/v1/timetable/imports/{import_id}/reject` → marks import `rejected` without modifying `calendar_events`.

---

# 107. INTEGRATION APIs

## 107.1 List Integrations

```http
GET /api/v1/integrations
```

Response:

```json
{
  "items": [
    {
      "provider": "google_calendar",
      "status": "connected",
      "external_account_id": "redacted",
      "last_synced_at": "..."
    }
  ]
}
```

Never return tokens.

---

# 108. Google Calendar Connect

```http
POST /api/v1/integrations/google-calendar/connect
```

Response:

```json
{
  "authorization_url": "https://provider.example/...",
  "state": "opaque-state"
}
```

The OAuth state must be securely generated and validated.

---

# 109. Google Calendar OAuth Callback

```http
GET /api/v1/integrations/google-calendar/callback
```

Query:

```text
code
state
```

The backend validates:

```text
state
authorization code
redirect context
```

Never trust arbitrary callback state.

---

# 110. Google Calendar Sync

```http
POST /api/v1/integrations/google-calendar/sync
```

Request:

```json
{
  "start": "2026-09-20T00:00:00Z",
  "end": "2026-10-20T00:00:00Z"
}
```

Response:

```json
{
  "status": "completed",
  "created": 12,
  "updated": 3,
  "deleted": 1
}
```

Use idempotent upserts.

---

# 111. Google Calendar Disconnect

```http
POST /api/v1/integrations/google-calendar/disconnect
```

The backend should:

```text
revoke provider access where supported
→ delete/disable token
→ update integration status
```

Do not expose token values.

## 111.1 Phase 15 Implemented Endpoints (Google Calendar Integration)

- `GET /api/v1/integrations` → returns per-provider status metadata (`provider`, `status`, `external_account_id`, `scopes`, `last_synced_at`, `last_error`) — never exposes tokens.
- `POST /api/v1/integrations/google-calendar/connect` → generates PKCE `S256` challenge + HMAC/JWT-signed single-use `state` (`OAUTH_STATE_SIGNING_KEY`, bound to `user_id`), returning `{ authorization_url, state }` with minimum scope `https://www.googleapis.com/auth/calendar.events`.
- `GET /api/v1/integrations/google-calendar/callback` → validates single-use `state`, exchanges `code` + `code_verifier`, stores Fernet-encrypted tokens in `integration_tokens` (`TOKEN_ENCRYPTION_KEY`), and marks `connected`.
- `POST /api/v1/integrations/google-calendar/sync` (`{ start?, end?, export_block_ids? }`) → auto-refreshes expired access tokens, falls back cleanly on `410` syncToken expiry, upserts normalized blocked events into `calendar_events` (`source: "google"`, `<= 24h` clamp, cancelled events deleted), triggers deterministic rescheduling once on changes, optionally exports schedule blocks idempotently via `calendar_export_mappings`, and isolates provider outages (`status: "error"`) or revocations (`409 REAUTHORIZATION_REQUIRED`) without disrupting local schedules.
- `POST /api/v1/integrations/google-calendar/disconnect` → revokes Google token best-effort, deletes `integration_tokens` & export mappings, clears `sync_cursor`, and marks `disconnected`.

---

# 112. GitHub Integration

## Connect

```http
POST /api/v1/integrations/github/connect
```

## Callback

```http
GET /api/v1/integrations/github/callback
```

## Sync

```http
POST /api/v1/integrations/github/sync
```

## Disconnect

```http
POST /api/v1/integrations/github/disconnect
```

The GitHub integration provides activity evidence, not proof of learning.

## 112.1 Phase 16 Implemented Endpoints (GitHub)

All under `/api/v1/integrations/github`; GitHub calls go through `GitHubPort` (`providers/github/adapter.py`). Connect returns `503 INTEGRATION_NOT_CONFIGURED` until `GITHUB_OAUTH_*` are set.

- `POST /connect` → `{ authorization_url, state }`; scope `read:user` only (public repos and commits), PKCE `S256`, signed single-use `state`.
- `GET /callback?code&state` → exchanges the code, stores the Fernet-encrypted token, records the GitHub login as `external_account_id`. HTML page when the browser asks for `text/html`.
- `GET /repos` → `[{ full_name, private, pushed_at }]` (100 most recently pushed). Revoked token → `409 REAUTHORIZATION_REQUIRED` and the status is persisted.
- `GET /links` / `PUT /links` `{ goal_id, repos: ["owner/name", …] ≤ 20 }` → replaces the goal's repo list; another user's goal → `404`; malformed names → `422`.
- `POST /sync` → `202 { job_id, status }`; queues one `github.sync` job per user (a second call while one is pending returns the same job). Poll `GET /jobs/{id}`; `result` = `{ status: completed|error|reauthorization_required, imported, missing_repos }`. First sync looks back 30 days, later syncs resume from `last_sync_at` minus 1 h; commits are deduped by `(user_id, provider, external_id = "owner/repo@sha")`. Deleted / private repos are reported in `missing_repos` and `last_error`, not fatal. Rate limit or outage → `status: error`, local data untouched.
- `GET /activity?since&until&goal_id` → `{ commit_count, repos, recent[≤10]: { repo, message, occurred_at, url } }`; `since` defaults to 7 days ago.
- `POST /disconnect` → revokes the grant (best effort), deletes the token and repo links; past commit evidence stays in the user's history.

---

## 112.2 Phase 17 Implemented Endpoints (n8n internal triggers)

`POST /api/v1/internal/triggers/{trigger}` with `trigger ∈ github-sync | calendar-sync | weekly-review`, body `{ "run_key": "<1–64 chars [A-Za-z0-9:._-]>" }` (extra fields → 422).

- Auth: `Authorization: Bearer <INTERNAL_API_TOKEN>` (constant-time compare). Missing/wrong → `401 AUTH_INVALID`; user JWTs are rejected. When `INTERNAL_API_TOKEN` is unset the route answers `404`. Hidden from OpenAPI. Rate category `internal` (30/min per caller IP).
- Effect: enqueues one job per eligible user — `github.sync` / `calendar.sync` for integrations in `connected` or `error`; `schedule.reschedule` (`reason: system`) for onboarded users. Job idempotency key `n8n:<trigger>:<run_key>`, so a duplicate execution for the same slot inserts nothing; users with the same job queued/running are skipped.
- Response `{ trigger, enqueued, skipped }`. Workflow definitions: `workflows/n8n/`.

---

# 113. Notion Integration

```http
POST /api/v1/integrations/notion/connect
GET  /api/v1/integrations/notion/callback
POST /api/v1/integrations/notion/sync
POST /api/v1/integrations/notion/disconnect
```

Notion content is untrusted external content.

Do not allow imported content to override system instructions.

---

## 113.1 Phase 18 Implemented Endpoints (Notion)

All under `/api/v1/integrations/notion`; Notion calls go through `NotionPort`. Connect returns `503 INTEGRATION_NOT_CONFIGURED` until `NOTION_OAUTH_*` are set.

- `POST /connect` → `{ authorization_url, state }` (`owner=user`; Notion has no scopes — the user picks which pages to share on Notion's consent screen; no PKCE, signed single-use `state`).
- `GET /callback?code&state` → stores the Fernet-encrypted token; `external_account_id` = workspace name.
- `GET /items` → `[{ id, kind: page|database, title, url, edited_at, imported }]`, top-level shared items only (100 most recently edited). `imported` is true for pages already copied; databases can be re-imported any time. Revoked → `409 REAUTHORIZATION_REQUIRED` (persisted).
- `POST /import` `{ items: [{ id, kind }] (1–50), goal_id? }` → `202 { job_id, status }` (`notion.import` job). Pages → resources (`type: docs`, `metadata.source: notion`, linked to `goal_id`); rows of a database (first 100, archived skipped) → tasks under `goal_id`, with the first date property as `deadline`. Result `{ status, created, updated, unchanged, missing[] }`. Dedupe via `integration_imports`: re-import refreshes title (and deadline) in place, recreates a copy the user deleted, and replans once at the end. Unshared/deleted items land in `missing`; outage → `status: error`, nothing changed. Titles are plain text (control characters stripped, ≤ 200 chars); page bodies are not imported.
- `POST /disconnect` → revokes (best effort) and deletes the token; imported copies stay.

---

# 114. YouTube Integration

YouTube does not necessarily require user OAuth for public resource search.

Possible endpoint:

```http
GET /api/v1/integrations/youtube/search
```

Query:

```text
q
page
limit
```

Response:

```json
{
  "items": [
    {
      "video_id": "abc",
      "title": "FastAPI Tutorial",
      "url": "https://youtube.com/watch?v=abc"
    }
  ]
}
```

Apply provider quotas and bounded limits.

---

## 114.1 Phase 19 Implemented Endpoints (YouTube)

No OAuth: the server's `YOUTUBE_API_KEY` is used for public data only; without it these return `503 INTEGRATION_NOT_CONFIGURED` and `GET /integrations` reports `youtube` as `disconnected` (else `connected`).

- `GET /api/v1/integrations/youtube/search?q=(2–200)&kind=video|playlist` → up to 10 `{ kind, id, title, channel, url, thumbnail_url, duration_seconds?, item_count?, saved_resource_id }`. Cached 6 h per normalized query (shared).
- `GET /api/v1/integrations/youtube/metadata?url=` → one item. Non-YouTube URL → `422`; private/deleted/unknown → `404 YOUTUBE_NOT_FOUND`; quota or outage with nothing cached → `503 PROVIDER_UNAVAILABLE`. Metadata cached 7 days, misses 1 day; stale cache is served during outages.
- `POST /api/v1/integrations/youtube/resources` `{ url, goal_id? }` → create-or-get: `201` new resource (`type` `video` or `course` for playlists, `metadata.youtube = { kind, id, channel, duration_seconds, item_count }`), or `200` with the resource already saved for that video/playlist id.
- `POST /api/v1/integrations/{notion|github|youtube}/token` `{ token? }` (2026-12-11) → connect with a pasted key (Notion internal-integration token, GitHub personal access token, YouTube Data API key). The key is checked with the provider first (`422 INVALID_TOKEN` if rejected), stored encrypted like OAuth tokens and never revoked on disconnect. Notion with an empty body uses the shared demo workspace (`NOTION_API_TOKEN`; `503 INTEGRATION_NOT_CONFIGURED` if unset). A user YouTube key replaces the server key for that user's searches.
- `POST /api/v1/integrations/google-calendar/ical` `{ url }` (2026-12-11) → read-only Google Calendar import from the calendar's "Secret address in iCal format". Only `https://calendar.google.com/calendar/ical/….ics` is accepted (`422` otherwise), fetched without redirects, ≤ 5 MB. Events from 7 days back to 60 days ahead (recurrences, exceptions, cancellations) become blocked `calendar_events`; `/google-calendar/sync` refreshes them; no export back to Google.
- `POST /api/v1/integrations/youtube/resources/{resource_id}/enrich` → fills type and `metadata.youtube` on an existing YouTube link; replaces the title only if it is still the default host name. Other users' ids → `404`; non-YouTube link → `422`.
- SSRF guard: URLs are never fetched. `parse_youtube_url` accepts only `youtube.com` / `www.` / `m.` / `music.` / `youtu.be` over http(s) on the default port, without credentials, and extracts a strictly validated id; only `googleapis.com` is called. Thumbnails are kept only from `i.ytimg.com`. `progress_percent` is never touched (user-reported).

---

## 114.2 Phase 20 Implemented Endpoints (Notifications)

- `GET /api/v1/notifications?limit=1–100 (50)` → `{ items: [{ id, category, title, body, payload, deep_link, read_at, created_at, visible_at }], unread_count }`. Only visible (past quiet hours), not dismissed, not expired; newest first.
- `POST /api/v1/notifications/{id}/read` and `/dismiss` → `204`; another user's id → `404`.
- `POST /api/v1/notifications/read-all` → `{ updated }`.
- `GET /api/v1/notifications/preferences` → `{ disabled_categories, quiet_hours_start, quiet_hours_end }` (defaults when never set). `PUT` same body (`"HH:MM"` local times, both or neither, start ≠ end; unknown category or extra field → `422`).
- No create endpoint: notifications are produced server-side by `notify()` inside the producing transaction (dedupe key per user, 5 per category per 24 h, disabled categories dropped, quiet hours delay `visible_at`). Clients may subscribe to `public.notifications` via Supabase Realtime (RLS limits events to the owner).

---

## 114.3 Phase 21 Implemented Endpoints (Personalization)

- `GET /api/v1/personalization` → `{ enabled, preferred_window, window_confidence, effective_session_minutes, estimate_bias_ratio, completion_rate, sample_count, signals, proposals, last_computed_at }`.
- `POST /api/v1/personalization/recompute` → recalculates signals and pending proposals from recent `progress_records` and missed/skipped `schedule_blocks` using minimum-evidence (`>= 5` valid sessions), outlier clamping (`5..240m`), and recency weighting (2x within 28d, 1x within 90d).
- `PATCH /api/v1/personalization/settings` (`{ enabled }`) → pauses or resumes adaptive personalization and bounded scheduler soft scoring immediately.
- `POST /api/v1/personalization/proposals/{id}/accept` → validates and applies the suggested patch to `profile.preferences` (triggering rescheduling) and marks the proposal `accepted`; `.../reject` marks `rejected`. Already-decided proposals return `409 PROPOSAL_ALREADY_DECIDED`; cross-user ids return `404`.

---

## 114.4 Phase 22 Implemented Endpoints (Analytics & Dashboard)

- `GET /api/v1/dashboard?date=YYYY-MM-DD` → `{ date, timezone, schedule, next_tasks, active_goals, weekly_targets, progress, notifications }` in bounded queries (no N+1).
- `GET /api/v1/analytics/overview?days=1–90&end_date=YYYY-MM-DD` → `{ start_date, end_date, timezone, planned_minutes, actual_minutes, available_minutes, completion_rate, schedule_adherence, utilization_rate, completed_sessions, missed_sessions, rescheduled_sessions, actual_minutes_trend_percent, daily, goals }` read from `daily_analytics_snapshots`.
- `POST /api/v1/analytics/refresh?async=false|true` → synchronously recomputes 30-day snapshots or enqueues an idempotent `analytics.aggregate` background job.

---

## 114.5 Phase 23 Performance Additions

- `GET /api/v1/roadmaps/items` → returns up to 1,000 caller-owned roadmap items across all roadmaps in a single query (`ApiGoalsRepository.fetchGoals` eliminates N+1 per-roadmap fetches).
- `UserScopedCache` (`app/core/cache.py`): bounded TTL cache (`45s`, keys prefixed with `(user_id, namespace, key)`) on `GET /analytics/overview`, invalidated automatically on `record_progress`, snapshot recomputation, profile update, or account deletion.

---

## 114.6 Phase 24 Security Hardening Controls

- OAuth callbacks (`/integrations/{google-calendar,github,notion}/callback`) consume signed state nonces atomically in Postgres (`consume_oauth_state`) and apply IP rate limiting (`auth` category) so replays fail even across multiple workers.
- `DELETE /api/v1/account` deletes stored files in Supabase Storage best-effort (`user-uploads` bucket) alongside auth-user cascade deletion.
- Flutter `ApiClient` deduplicates concurrent `401` token refreshes (reusing already-rotated bearer tokens), bounds long-poll job loops, and safely coerces list-valued `fields` errors.

---

## 114.7 Phase 25 Observability & Readiness

- `GET /ready` checks DB connectivity under an `8s` timeout; failures return `503 DEPENDENCY_UNAVAILABLE` without leaking credentials or connection URLs.
- `GET /api/v1/internal/metrics` (guarded by `INTERNAL_API_TOKEN`, hidden from OpenAPI) exposes HTTP totals/`4xx`/`5xx`/p50/p95 latencies, scheduler run latency, per-type job counts, and provider failure counts.
- JSON logs include `request_id` and `job_id` correlation fields with automatic redaction (`[REDACTED]`); optional `SENTRY_DSN` enables PII-redacted crash tracking across API, worker, and mobile.

---

## 114.8 Phase 26 Background Job Scaling & Dead-Letter Review

- `jobs.enqueue` routes jobs to dedicated pools (`default`, `ai`, `imports`, `sync`, `notifications`) and enforces per-pool queue backpressure (`503 QUEUE_OVERLOADED` with `Retry-After: 30` when queued depth exceeds `job_max_queued_per_pool`; idempotent replays bypass backpressure).
- Worker processes (`python -m app.workers.runner --pool <pool> --concurrency <n>` or `WORKER_POOL`) claim by pool using `FOR UPDATE SKIP LOCKED`, acquire per-provider asyncio semaphores (`gemini`, `groq`, `google_calendar`, `github`, `notion`), maintain lease heartbeats (`heartbeat_at`, `lease_expires_at`), reclaim expired leases, and send non-retryable poison failures straight to `dead`.
- Internal operator endpoints (behind `INTERNAL_API_TOKEN`, hidden from OpenAPI): `GET /api/v1/internal/jobs/stats`, `GET /api/v1/internal/jobs/dead`, `POST /api/v1/internal/jobs/{job_id}/requeue`.

---

# 115. DASHBOARD API

## Get Dashboard

```http
GET /api/v1/dashboard
```

Query:

```text
date
```

Response:

```json
{
  "date": "2026-09-20",
  "schedule": [],
  "next_tasks": [],
  "active_goals": [],
  "weekly_targets": [],
  "progress": {},
  "notifications": []
}
```

The endpoint should use targeted queries.

Avoid N+1 database access.

Do not return huge nested objects.

---

# 116. SEARCH API

A generic global search may be introduced:

```http
GET /api/v1/search
```

Query:

```text
q
type
limit
```

Allowed types:

```text
tasks
goals
roadmaps
resources
```

Never expose arbitrary database search.

---

# 117. SETTINGS APIs

Some settings can remain under profile:

```http
GET /api/v1/profile
PATCH /api/v1/profile
```

Do not create separate endpoints for every small preference.

Split settings into dedicated resources only when they have independent lifecycle or security requirements.

---

# 118. API Endpoint Summary

```text
HEALTH
GET    /health
GET    /ready

PROFILE
GET    /api/v1/profile
PATCH  /api/v1/profile

GOALS
GET    /api/v1/goals
POST   /api/v1/goals
GET    /api/v1/goals/{id}
PATCH  /api/v1/goals/{id}
DELETE /api/v1/goals/{id}

ROADMAPS
GET    /api/v1/roadmaps
POST   /api/v1/roadmaps
GET    /api/v1/roadmaps/{id}
PATCH  /api/v1/roadmaps/{id}
DELETE /api/v1/roadmaps/{id}

ROADMAP ITEMS
GET    /api/v1/roadmaps/{id}/items
POST   /api/v1/roadmaps/{id}/items
PATCH  /api/v1/roadmaps/{id}/items/{item_id}
DELETE /api/v1/roadmaps/{id}/items/{item_id}

RESOURCES
GET    /api/v1/resources
POST   /api/v1/resources
GET    /api/v1/resources/{id}
PATCH  /api/v1/resources/{id}
DELETE /api/v1/resources/{id}

TASKS
GET    /api/v1/tasks
POST   /api/v1/tasks
GET    /api/v1/tasks/{id}
PATCH  /api/v1/tasks/{id}
DELETE /api/v1/tasks/{id}
POST   /api/v1/tasks/{id}/complete
POST   /api/v1/tasks/{id}/pause
POST   /api/v1/tasks/{id}/resume
POST   /api/v1/tasks/{id}/archive

DEPENDENCIES
GET    /api/v1/tasks/{id}/dependencies
POST   /api/v1/tasks/{id}/dependencies
DELETE /api/v1/tasks/{id}/dependencies/{dependency_id}

AVAILABILITY
GET    /api/v1/availability
POST   /api/v1/availability
PATCH  /api/v1/availability/{id}
DELETE /api/v1/availability/{id}

CALENDAR
GET    /api/v1/calendar/events
POST   /api/v1/calendar/events
GET    /api/v1/calendar/events/{id}
PATCH  /api/v1/calendar/events/{id}
DELETE /api/v1/calendar/events/{id}

SCHEDULE
GET    /api/v1/schedule
POST   /api/v1/schedule/generate
GET    /api/v1/schedule/runs/{id}
PATCH  /api/v1/schedule/blocks/{id}
POST   /api/v1/schedule/blocks/{id}/lock
POST   /api/v1/schedule/blocks/{id}/unlock
POST   /api/v1/schedule/blocks/{id}/complete
POST   /api/v1/schedule/blocks/{id}/miss
POST   /api/v1/schedule/blocks/{id}/partial

WEEKLY TARGETS
GET    /api/v1/weekly-targets
POST   /api/v1/weekly-targets
PATCH  /api/v1/weekly-targets/{id}

PROGRESS
POST   /api/v1/progress
GET    /api/v1/tasks/{id}/progress
GET    /api/v1/progress/summary

ACTIVITY
GET    /api/v1/activity

NOTIFICATIONS
GET    /api/v1/notifications
POST   /api/v1/notifications/{id}/read
POST   /api/v1/notifications/{id}/dismiss

AI
POST   /api/v1/ai/assistant
POST   /api/v1/ai/extract-goal
POST   /api/v1/goals/confirm-ai
POST   /api/v1/ai/extract-roadmap
POST   /api/v1/ai/voice/transcribe
POST   /api/v1/ai/voice/parse

TIMETABLE
POST   /api/v1/timetable/import
GET    /api/v1/timetable/imports/{id}
POST   /api/v1/timetable/imports/{id}/confirm
POST   /api/v1/timetable/imports/{id}/reject

INTEGRATIONS
GET    /api/v1/integrations

GOOGLE CALENDAR
POST   /api/v1/integrations/google-calendar/connect
GET    /api/v1/integrations/google-calendar/callback
POST   /api/v1/integrations/google-calendar/sync
POST   /api/v1/integrations/google-calendar/disconnect

GITHUB
POST   /api/v1/integrations/github/connect
GET    /api/v1/integrations/github/callback
POST   /api/v1/integrations/github/sync
POST   /api/v1/integrations/github/disconnect

NOTION
POST   /api/v1/integrations/notion/connect
GET    /api/v1/integrations/notion/callback
POST   /api/v1/integrations/notion/sync
POST   /api/v1/integrations/notion/disconnect

YOUTUBE
GET    /api/v1/integrations/youtube/search

DASHBOARD
GET    /api/v1/dashboard

SEARCH
GET    /api/v1/search
```

---

# 119. FastAPI Project Structure

Recommended:

```text
backend/
├── app/
│   ├── main.py
│   │
│   ├── api/
│   │   └── v1/
│   │       ├── health.py
│   │       ├── profile.py
│   │       ├── goals.py
│   │       ├── roadmaps.py
│   │       ├── resources.py
│   │       ├── tasks.py
│   │       ├── availability.py
│   │       ├── calendar.py
│   │       ├── schedule.py
│   │       ├── progress.py
│   │       ├── notifications.py
│   │       ├── ai.py
│   │       ├── timetable.py
│   │       └── integrations.py
│   │
│   ├── schemas/
│   ├── services/
│   ├── repositories/
│   ├── models/
│   ├── scheduler/
│   ├── integrations/
│   ├── ai/
│   ├── workers/
│   └── core/
│
└── tests/
```

---

# 120. Router Rules

Routers should:

- define endpoints
- declare request/response models
- resolve dependencies
- call services
- map known service exceptions to HTTP errors

Routers should not:

- perform complex SQL
- implement scheduling
- call external APIs directly
- contain large business algorithms
- manipulate tokens directly
- contain duplicated authorization logic

---

# 121. Service Rules

Services should:

- implement business rules
- enforce ownership
- coordinate repositories
- coordinate transactions
- call integrations
- invoke scheduler
- create audit records
- trigger background work

Services should not know about Flutter UI details.

---

# 122. Repository Rules

Repositories should:

- execute database operations
- use parameterized SQL/SQLAlchemy
- return typed data
- avoid business decisions
- avoid HTTP exceptions
- avoid external API calls

---

# 123. Pydantic Schema Rules

Use separate schemas for:

```text
Create
Update
Read
Internal
```

Do not reuse a single model for every operation.

Example:

```text
TaskCreate
TaskUpdate
TaskRead
TaskInternal
```

This prevents clients from modifying fields they should not control.

---

# 124. Create vs Update Schemas

Example:

```python
class TaskCreate(BaseModel):
    title: str
    description: str | None
    priority: TaskPriority
    original_estimate_minutes: int
    deadline: datetime | None
```

Update:

```python
class TaskUpdate(BaseModel):
    title: str | None = None
    description: str | None = None
    priority: TaskPriority | None = None
    deadline: datetime | None = None
```

Do not include:

```text
user_id
remaining_minutes
created_at
```

in normal client-controlled create/update schemas.

---

# 125. Pydantic Validation

Use:

- minimum/maximum lengths
- numeric bounds
- enums
- valid datetime parsing
- URL validation
- collection size limits
- nested model validation

Business constraints remain in services.

---

# 126. SQL Injection Protection

Never build SQL using string interpolation.

Bad:

```python
query = f"SELECT * FROM tasks WHERE id = '{task_id}'"
```

Use:

```text
SQLAlchemy parameterized queries
```

or parameterized SQL.

User input must never become executable SQL.

---

# 127. Path Parameter Validation

UUID parameters must be validated as UUIDs.

Do not accept arbitrary strings for UUID endpoints.

Example:

```python
task_id: UUID
```

---

# 128. External URL Validation

Resource URLs should:

- allow only expected protocols
- reject dangerous schemes
- enforce maximum length
- optionally restrict domains for special provider endpoints

Do not fetch arbitrary URLs server-side without SSRF protection.

---

# 129. SSRF Protection

If the backend ever fetches a user-provided URL:

```text
validate URL
→ restrict protocol
→ resolve safely
→ block private/internal IP ranges
→ enforce timeout
→ limit redirects
→ enforce response size
```

Never allow arbitrary server-side URL fetching by default.

---

# 130. File Upload Security

Every file endpoint must enforce:

```text
maximum bytes
allowed MIME types
allowed extensions
content validation
safe generated filename
private storage
timeouts
processing limits
```

Never execute uploaded files.

Never trust client MIME types alone.

---

# 131. AI Security

AI inputs must be:

```text
bounded
validated
sanitized where appropriate
treated as untrusted
```

AI outputs must be:

```text
schema validated
business validated
ownership validated
```

AI cannot:

```text
execute SQL
execute shell commands
write arbitrary files
change user ownership
bypass scheduler constraints
```

---

# 132. OAuth Security

OAuth flows require:

```text
state validation
PKCE where supported
secure redirect URI
least-privilege scopes
encrypted/secure token storage
token expiration handling
refresh handling
disconnect/revocation
```

Never place OAuth secrets in:

```text
query parameters
logs
client-visible JSON
```

---

# 133. CORS

Production CORS must use an explicit allowlist.

Do not use:

```text
allow_origins=["*"]
```

with credentialed authentication.

Development may use a controlled development origin.

---

# 134. CSRF

The primary mobile API uses bearer-token authentication rather than browser cookies.

If browser-cookie authentication is ever introduced, CSRF protections must be added.

Do not assume mobile bearer-token architecture automatically protects every future browser surface.

---

# 135. Rate Limiting

Rate-limit expensive endpoints.

Suggested categories:

```text
Normal reads:
higher limit

Writes:
moderate limit

AI:
strict limit

File uploads:
strict limit

Schedule generation:
strict limit

OAuth:
strict limit
```

Initial implementation may use application/platform-level rate limiting.

Do not introduce Redis solely for rate limiting until distributed deployment makes it necessary.

---

# 136. Rate Limit Response

```http
429 Too Many Requests
```

Response:

```json
{
  "error": {
    "code": "RATE_LIMITED",
    "message": "Too many requests. Please try again later.",
    "request_id": "..."
  }
}
```

If appropriate:

```http
Retry-After: 30
```

---

# 137. External Provider Timeouts

All external requests must have bounded timeouts.

Examples:

```text
Google Calendar
GitHub
Notion
YouTube
LLM
STT
Vision
```

Never wait indefinitely.

---

# 138. Retry Strategy

Retry only transient failures.

Potential transient:

```text
timeout
429
temporary 5xx
connection reset
```

Do not automatically retry:

```text
invalid credentials
invalid request
authorization failure
malformed response
```

Use bounded exponential backoff where retries are appropriate.

---

# 139. Circuit-Breaker Behavior

V1 does not require a dedicated circuit-breaker infrastructure.

Services should still fail fast after repeated provider failures and avoid making unlimited retries.

If provider instability becomes a measured production problem, a dedicated resilience mechanism can be evaluated.

---

# 140. Database Connection Pool

FastAPI must use a bounded PostgreSQL connection pool.

Important:

```text
total_connections
≈
pool_size × number_of_API_instances
```

Do not configure a large pool on every instance.

---

# 141. Async vs Sync

Use async FastAPI handlers when the implementation uses async I/O.

Do not make CPU-heavy operations run directly inside the request event loop.

CPU-heavy work such as large document/vision processing should be moved to background processing where appropriate.

---

# 142. Background Job APIs

Long-running tasks should return:

```text
202 Accepted
```

Example:

```http
POST /api/v1/timetable/import
```

Response:

```json
{
  "job_id": "uuid",
  "status": "processing"
}
```

Then:

```http
GET /api/v1/timetable/imports/{id}
```

returns status.

---

# 143. Job State

Potential states:

```text
pending
running
completed
failed
```

Do not expose internal stack traces.

Expose safe failure codes.

---

# 144. API Timeout Policy

Normal API endpoints should remain bounded.

Avoid endpoints that:

```text
wait for multiple external APIs
+
perform huge database operations
+
run an LLM
+
generate an entire year's schedule
```

Split expensive operations into jobs.

---

# 145. Dashboard Performance

The dashboard should be fast because it is frequently opened.

Optimize through:

```text
bounded date window
targeted SQL
minimal payload
limited joins
pagination where needed
```

Do not add Redis until dashboard profiling proves it is necessary.

---

# 146. Schedule API Performance

Schedule queries should always have:

```text
start
end
```

The server should reject unbounded requests.

Example maximum:

```text
30 days
```

unless a specific endpoint supports larger windows.

---

# 147. Scheduler API Security

The scheduler must ignore client attempts to override:

```text
fixed events
protected blocks
ownership
dependency rules
```

The request can specify:

```text
planning window
reason
```

but not arbitrary internal scoring weights unless an explicit product feature exposes safe bounded preferences.

---

# 148. Scheduler API Response Explainability

Where useful, return:

```json
{
  "schedule_run_id": "uuid",
  "status": "completed",
  "summary": {
    "blocks_created": 8,
    "blocks_updated": 2,
    "unscheduled_minutes": 60
  },
  "warnings": [
    {
      "code": "DEADLINE_OVERLOAD",
      "message": "Some work could not fit before the deadline."
    }
  ]
}
```

Warnings must be factual and generated from scheduler state.

---

# 149. No Silent Data Loss

When schedule regeneration removes/replaces blocks, preserve necessary historical information.

Never:

```text
DELETE everything
→ regenerate
```

without considering:

```text
completed
missed
partial
locked
manual
historical
```

state.

---

# 150. Audit API

Normal users do not need arbitrary audit mutation.

A read-only endpoint may be introduced if the UI needs it:

```http
GET /api/v1/audit
```

Filters:

```text
entity_type
entity_id
start
end
cursor
limit
```

Never expose secrets contained in internal metadata.

---

# 151. Admin/System APIs

Administrative APIs are separate from normal user APIs.

Do not expose:

```text
/admin
```

until a real admin authorization model exists.

If introduced later:

```text
role-based access control
+
separate policies
+
audit logging
+
strong authentication
```

must be implemented.

---

# 152. OpenAPI

FastAPI automatically generates OpenAPI documentation.

Development:

```text
/docs
/redoc
/openapi.json
```

Production exposure should be deliberate.

If public documentation is unnecessary, restrict or disable interactive docs in production.

At minimum:

```text
OpenAPI schema must remain accurate.
```

---

# 153. OpenAPI Security

The OpenAPI specification should document:

```text
Bearer authentication
request schemas
response schemas
error schemas
status codes
```

Do not expose secret values in example schemas.

---

# 154. API Contract Testing

For every endpoint:

```text
request validation
response schema
status codes
authorization
error behavior
```

must be tested.

Contract tests should prevent accidental Flutter/backend incompatibility.

---

# 155. API Testing Matrix

Every protected endpoint should test:

```text
No token
Invalid token
Expired token
Valid token
Correct owner
Wrong owner
Malformed body
Boundary values
Invalid UUID
Invalid enum
Oversized input
Concurrent request where relevant
```

---

# 156. API Performance Testing

Measure:

```text
p50 latency
p95 latency
p99 latency
throughput
DB query count
external provider latency
error rate
```

Do not define universal latency targets without measuring deployment conditions.

Critical endpoints should have explicit service-level targets later.

---

# 157. API Scalability

The API scales horizontally because:

```text
FastAPI is stateless
+
PostgreSQL is shared source of truth
+
files are in Supabase Storage
+
external integrations are provider-backed
+
no persistent state lives in process memory
```

Therefore:

```text
Load Balancer
     │
 ┌───┼────┐
 ▼   ▼    ▼
API API  API
 └───┼────┘
     ▼
PostgreSQL
```

---

# 158. No Local File Persistence

Production API containers must not rely on local filesystem persistence for user data.

Use:

```text
Supabase Storage
```

for uploaded objects.

Temporary files must be cleaned after processing.

---

# 159. Caching

V1 API should work correctly without Redis.

Potential safe caches later:

```text
public YouTube metadata
stable provider metadata
expensive read-only derived data
```

Do not cache mutable:

```text
tasks
schedule
authorization
progress
```

without explicit invalidation design.

---

# 160. ETag / HTTP Caching

For suitable read-only resources, HTTP caching may be used.

Examples:

```text
static configuration
stable public metadata
```

Do not blindly cache personalized mutable endpoints.

---

# 161. API Data Minimization

Return only what the client needs.

Bad:

```text
GET /tasks
→ full goal
→ full roadmap
→ all resources
→ all progress
→ all schedule history
```

Better:

```text
task summary
+
IDs
+
small relevant metadata
```

Detailed subresources have dedicated endpoints.

---

# 162. Nested Resource Rule

Nested routes are useful for strong relationships:

```text
/tasks/{id}/dependencies
/tasks/{id}/progress
/roadmaps/{id}/items
```

Avoid deeply nested URLs such as:

```text
/goals/{goal}/roadmaps/{roadmap}/items/{item}/tasks/{task}/progress
```

unless the relationship itself is required for authorization.

Keep routes readable.

---

# 163. Bulk APIs

Bulk operations should only be added where they solve a real client/performance problem.

Potential:

```http
POST /api/v1/tasks/bulk
```

but not required initially.

If introduced:

- maximum item count
- transactional semantics
- per-item validation
- idempotency
- authorization
- bounded processing

are mandatory.

---

# 164. PATCH Semantics

Use PATCH for partial updates.

Do not interpret omitted fields as:

```text
set null
```

unless explicitly documented.

Example:

```json
{
  "deadline": null
}
```

means:

```text
remove deadline
```

while:

```json
{}
```

means:

```text
change nothing
```

---

# 165. DELETE Semantics

DELETE should be idempotent where practical.

For already-deleted resources, the API may return:

```text
204
```

or:

```text
404
```

depending on endpoint semantics.

Choose one consistent policy and document it.

---

# 166. Error Code Naming

Use stable machine-readable codes.

Examples:

```text
AUTH_REQUIRED
INVALID_TOKEN
RESOURCE_NOT_FOUND
FORBIDDEN
VALIDATION_ERROR
TASK_DEPENDENCY_CYCLE
SCHEDULE_CONFLICT
SCHEDULE_OVERLOAD
EXTERNAL_PROVIDER_ERROR
EXTERNAL_PROVIDER_TIMEOUT
RATE_LIMITED
FILE_TOO_LARGE
UNSUPPORTED_FILE_TYPE
AI_OUTPUT_INVALID
INTEGRATION_NOT_CONNECTED
```

Clients should use error codes, not parse human messages.

---

# 167. Error Handling Architecture

```text
Exception
   ↓
Service/domain exception
   ↓
Global FastAPI exception handler
   ↓
Stable error code
   ↓
Safe response
   ↓
Structured server log
```

Do not scatter arbitrary `try/except` blocks across every router.

---

# 168. Database Exception Mapping

Examples:

```text
unique violation
→ 409 Conflict

foreign key violation
→ controlled validation/conflict

check violation
→ 422 or 409 depending on semantics

connection failure
→ 503
```

Never expose raw PostgreSQL messages.

---

# 169. External Provider Exception Mapping

Example:

```text
Google timeout
→ 504

Google rate limit
→ 429/502 depending on API semantics

Google authorization revoked
→ integration_requires_reauth
```

The internal provider error should be logged.

The client receives a safe application-level error.

---

# 170. API Security Headers

The deployment should configure appropriate HTTP security headers, including where applicable:

```text
Strict-Transport-Security
X-Content-Type-Options
Content-Security-Policy for browser-facing surfaces
Referrer-Policy
```

Headers must match the actual clients and deployment architecture.

---

# 171. TLS

Production API must use HTTPS.

Never send:

```text
Authorization: Bearer ...
```

over plain HTTP in production.

---

# 172. Secret Management

Never store secrets in:

```text
Git
source code
OpenAPI examples
logs
database metadata
Flutter application bundle
```

Flutter must never contain backend master secrets.

---

# 173. Supabase Service Role Key

The Supabase service-role key is highly privileged.

Rules:

```text
Never send it to Flutter.
Never commit it.
Never expose it through API responses.
Never log it.
```

Use it only in trusted server-side contexts where required.

Prefer user-scoped authentication and RLS whenever possible.

---

# 174. Supabase Database Access

The backend may use:

```text
SQLAlchemy → PostgreSQL
```

for application database operations.

Supabase remains the managed PostgreSQL platform.

Do not mix multiple database access strategies without a clear reason.

---

# 175. RLS and Service Role

If the backend uses a highly privileged database/service credential, RLS may not automatically protect backend mistakes.

Therefore:

```text
application authorization remains mandatory.
```

The backend must explicitly scope every user query.

---

# 176. API and RLS Consistency

For each endpoint:

```text
API ownership rule
=
service ownership rule
=
database/RLS ownership rule
```

If these disagree, the stricter intended policy must be resolved before deployment.

---

# 177. Health Endpoint and Supabase Availability

The `/ready` endpoint may check database connectivity.

Example internal behavior:

```text
SELECT 1
```

or equivalent lightweight connection validation.

Do not run:

```text
SELECT COUNT(*) FROM tasks
```

for readiness.

Do not run migrations during health checks.

---

# 178. Supabase Keep-Alive Recommendation

If the operational requirement is to prevent an inactive Supabase project from pausing, the keep-alive mechanism should be external to core business logic.

Recommended pattern:

```text
External scheduler / monitoring service
          ↓
Periodic HTTPS GET
          ↓
/health or a dedicated safe readiness endpoint
          ↓
FastAPI
          ↓
lightweight database check if required
```

If the deployment/platform itself provides a supported anti-idling or activity mechanism, prefer that.

Do not create artificial application records.

The API specification therefore deliberately treats keep-alive as **operations infrastructure**, not a product API.

---

# 179. API Deployment

Initial production:

```text
Flutter
   ↓
HTTPS
   ↓
FastAPI
   ↓
PostgreSQL/Supabase
```

Optional:

```text
FastAPI
 ↓
Worker
 ↓
External APIs
```

---

# 180. Worker Separation

Workers share application code but should not duplicate business logic.

Example:

```text
ScheduleService
```

is reusable from:

```text
HTTP request
background job
scheduled automation
```

Do not create:

```text
HTTP scheduler implementation
+
worker scheduler implementation
```

with different logic.

---

# 181. n8n Integration

n8n may call controlled FastAPI endpoints.

Example:

```text
n8n
→ POST /api/v1/internal/...
```

Internal endpoints must use strong authentication.

Never create an unauthenticated mutation endpoint merely because n8n needs access.

---

# 182. Internal API Security

If internal endpoints are required:

```text
API key / signed secret / service authentication
+
IP/network restrictions where possible
+
rate limits
+
audit logs
```

Do not reuse normal user tokens for machine-to-machine operations unless intentionally designed.

---

# 183. API Observability

Each request should record:

```text
request_id
route
method
status_code
latency_ms
authenticated user ID where safe
error code if failed
```

Never record sensitive request bodies by default.

---

# 184. Slow Endpoint Detection

Log or monitor endpoints exceeding a configured latency threshold.

Example:

```text
request:
POST /api/v1/schedule/generate

latency:
1800ms

query_count:
14

external_calls:
0
```

This allows optimization based on evidence.

---

# 185. API Metrics

Useful metrics:

```text
requests_total
requests_failed
request_latency
database_query_latency
schedule_generation_duration
AI_request_duration
external_provider_errors
rate_limit_count
background_job_failures
```

The system does not require Grafana initially.

Metrics can be collected through the deployment/observability stack already available.

---

# 186. API Logging

Use structured logs.

Example conceptual event:

```json
{
  "event": "request_completed",
  "request_id": "01K...",
  "method": "GET",
  "path": "/api/v1/tasks",
  "status": 200,
  "latency_ms": 42
}
```

Do not log:

```text
Authorization header
refresh tokens
API keys
raw private prompts
```

---

# 187. Production API Checklist

Before release:

```text
✓ HTTPS
✓ Authentication
✓ Authorization
✓ RLS
✓ Input validation
✓ Request size limits
✓ Rate limiting
✓ Safe errors
✓ SQL injection protection
✓ IDOR protection
✓ SSRF protection where relevant
✓ File upload validation
✓ AI output validation
✓ OAuth state validation
✓ Secrets removed
✓ CORS configured
✓ Timeouts configured
✓ Retries bounded
✓ Database pool bounded
✓ Pagination implemented
✓ N+1 reviewed
✓ Health endpoint
✓ Readiness endpoint
✓ Request IDs
✓ Structured logging
✓ Monitoring
✓ Tests
✓ OpenAPI verified
✓ Migrations verified
```

---

# 188. API Test Layers

```text
Unit
 ↓
Service tests
 ↓
Repository/database tests
 ↓
API integration tests
 ↓
Security tests
 ↓
E2E tests
 ↓
Load/performance tests
 ↓
Staging manual validation
```

---

# 189. Critical E2E Flow

The following complete flow must work:

```text
Register/Login
    ↓
Create Profile
    ↓
Create Goal
    ↓
Create Roadmap
    ↓
Create Roadmap Item
    ↓
Create Task
    ↓
Configure Availability
    ↓
Create Fixed Calendar Event
    ↓
Generate Schedule
    ↓
Execute Schedule Block
    ↓
Record Progress
    ↓
Miss/Partially Complete Another Block
    ↓
Dynamic Rescheduling
    ↓
Updated Schedule
```

---

# 190. Security E2E Flow

Test:

```text
User A login
    ↓
Create Task A
    ↓
User B login
    ↓
Attempt Task A access
    ↓
Request rejected
    ↓
Attempt Task A modification
    ↓
Request rejected
```

This must pass for every major user-owned resource.

---

# 191. Scheduler E2E Flow

Test:

```text
Availability
+
Fixed Events
+
Tasks
+
Dependencies
+
Deadlines
+
Preferences
        ↓
Scheduler
        ↓
Valid schedule
```

Then:

```text
Missed session
        ↓
Progress update
        ↓
Selective rescheduling
        ↓
No fixed-event conflicts
```

---

# 192. API Contract Stability

Once Flutter depends on an endpoint:

```text
Do not casually rename fields.
Do not change types.
Do not remove fields.
Do not change semantics.
```

Breaking changes require:

```text
new API version
```

or a backward-compatible migration.

---

# 193. API Documentation Requirements

Each endpoint should document:

```text
Purpose
Authentication
Authorization
Path
Query parameters
Request body
Validation
Response
Status codes
Errors
Side effects
Idempotency
Rate limit
Pagination
```

The FastAPI OpenAPI schema should reflect the same contract.

---

# 194. Agent Implementation Workflow

For every endpoint:

```text
1. Read IDEA.md
2. Read PLANNING.md
3. Read ARCHITECTURE.md
4. Read DATABASE_SCHEMA.md
5. Read API_SPECIFICATION.md
6. Inspect existing models
7. Inspect existing services
8. Inspect existing repositories
9. Check context.md
10. Check repeated bugs.md
11. Define/verify Pydantic schemas
12. Implement repository query
13. Implement service logic
14. Implement router
15. Add authorization
16. Add tests
17. Review SQL
18. Review security
19. Review performance
20. Update context.md
21. Merge feature → test
```

---

# 195. API Code Quality Rules

The agent must prefer:

```text
small focused functions
typed interfaces
explicit dependencies
bounded queries
clear schemas
centralized errors
reusable services
```

Avoid:

```text
giant route functions
global mutable state
duplicated SQL
duplicated business logic
unbounded queries
generic catch-all exceptions
hidden side effects
```

---

# 196. No Premature Abstraction

Do not create an abstraction merely because two pieces of code look similar once.

Abstract when:

```text
behavior is genuinely shared
+
boundary is stable
+
abstraction reduces duplication
```

Otherwise keep code direct.

---

# 197. API Performance Philosophy

Optimize in this order:

```text
Correctness
 ↓
Security
 ↓
Database query efficiency
 ↓
Payload size
 ↓
Algorithmic efficiency
 ↓
Concurrency
 ↓
Measured caching
 ↓
Infrastructure scaling
```

Do not sacrifice correctness for premature micro-optimizations.

---

# 198. API Scalability Philosophy

The API should scale through:

```text
stateless FastAPI
+
bounded requests
+
efficient SQL
+
proper indexes
+
pagination
+
short transactions
+
background processing
+
horizontal API instances
```

Redis/Kafka/microservices are optional future tools, not requirements.

---

# 199. Final API Architecture

```mermaid
flowchart TD

    CLIENT["Flutter Client"]

    HTTPS["HTTPS"]

    ROUTER["FastAPI Router"]

    AUTH["Authentication"]

    AUTHZ["Authorization"]

    SCHEMA["Pydantic Validation"]

    SERVICE["Application Service"]

    DOMAIN["Domain Logic"]

    REPO["Repository"]

    DB[("PostgreSQL / Supabase")]

    EXTERNAL["External Providers"]

    CLIENT --> HTTPS
    HTTPS --> ROUTER
    ROUTER --> AUTH
    AUTH --> AUTHZ
    AUTHZ --> SCHEMA
    SCHEMA --> SERVICE
    SERVICE --> DOMAIN
    SERVICE --> REPO
    REPO --> DB
    SERVICE --> EXTERNAL
```

---

# 200. Final Request Lifecycle

```mermaid
sequenceDiagram

    participant C as Flutter
    participant A as FastAPI
    participant AU as Auth
    participant S as Service
    participant R as Repository
    participant DB as PostgreSQL

    C->>A: HTTPS request
    A->>AU: Validate JWT
    AU-->>A: User identity
    A->>A: Validate request
    A->>S: Authorized command/query
    S->>R: Database operation
    R->>DB: Parameterized query
    DB-->>R: Result
    R-->>S: Typed data
    S-->>A: Response model
    A-->>C: JSON response
```

---

# 201. Final Security Boundary

```mermaid
flowchart LR

    INPUT["Untrusted Input"]

    AUTH["Authentication"]

    AUTHZ["Authorization"]

    VALIDATE["Pydantic + Business Validation"]

    DOMAIN["Domain Rules"]

    DB["Database Constraints + RLS"]

    OUTPUT["Safe Response"]

    INPUT --> AUTH
    AUTH --> AUTHZ
    AUTHZ --> VALIDATE
    VALIDATE --> DOMAIN
    DOMAIN --> DB
    DB --> OUTPUT
```

Every request must pass through the relevant boundaries.

---

# 202. Final Architecture Rules for the Agent

The coding agent must never violate these rules:

```text
1. FastAPI is stateless.
2. PostgreSQL is the source of truth.
3. Supabase Auth is the authentication source.
4. User identity comes from the authenticated token.
5. Never trust client-provided user_id.
6. Every user-owned query is tenant-scoped.
7. RLS provides defense in depth.
8. Routes remain thin.
9. Business logic belongs in services/domain modules.
10. Database access belongs in repositories.
11. External APIs belong behind adapters/services.
12. AI is an assistant, not a state authority.
13. AI outputs must be schema-validated.
14. Scheduler logic is deterministic and separate from AI.
15. Scheduler hard constraints cannot be overridden by clients.
16. Every unbounded collection must be paginated.
17. Every expensive request must be bounded.
18. Every external call needs a timeout.
19. Retries must be bounded and selective.
20. Side-effecting retryable operations need idempotency.
21. Never expose secrets.
22. Never expose stack traces.
23. Never construct SQL from raw user strings.
24. Validate uploads.
25. Protect server-side URL fetching from SSRF.
26. OAuth requires state validation and least privilege.
27. CORS must be explicit in production.
28. Database transactions must be short.
29. Never hold DB transactions while waiting for external APIs.
30. Avoid N+1 queries.
31. Inspect query plans for expensive endpoints.
32. Do not introduce Redis without measured need.
33. Do not introduce Kafka without measured need.
34. Do not introduce microservices without measured need.
35. Do not use fake keep-alive writes to Supabase.
36. Health checks must be lightweight.
37. Readiness checks must be safe and bounded.
38. Preserve historical execution data where required.
39. Never silently destroy user schedule history.
40. Every schema/API change must be tested.
41. Every significant fix updates context.md.
42. Recurring bugs go into repeated bugs.md.
43. No direct commits to main.
44. Feature branches merge through test → dev → main.
45. No duplicate business logic.
46. No dead/debug/junk code.
47. Prefer minimal correct complexity.
48. Measure before optimizing.
49. Preserve API contract stability.
50. Security and tenant isolation are mandatory, not optional.
```

---

# 203. Final API North Star

The API should remain:

> **A secure, stateless, versioned, typed, tenant-isolated FastAPI contract that exposes the application's capabilities without leaking business logic, database internals, secrets, or infrastructure complexity to the client.**

The scalability model is:

```text
Clean API
   ↓
Clean services
   ↓
Efficient queries
   ↓
Bounded work
   ↓
Stateless instances
   ↓
Horizontal scaling
   ↓
Measured optimization
   ↓
Targeted infrastructure only when necessary
```

---

# 204. Final Implementation Order

```text
1. FastAPI foundation
2. Config/environment
3. Database connection
4. Authentication
5. Error handling
6. Request IDs/logging
7. Health/readiness
8. Profile API
9. Goals API
10. Roadmaps API
11. Roadmap Items API
12. Resources API
13. Tasks API
14. Dependencies API
15. Availability API
16. Calendar API
17. Schedule API
18. Weekly Targets API
19. Progress API
20. Activity API
21. Notifications API
22. Dashboard API
23. AI Assistant API
24. Voice API
25. Timetable Import API
26. Integration foundation
27. Google Calendar API
28. GitHub API
29. Notion API
30. YouTube API
31. Background jobs
32. Security hardening
33. Performance optimization
34. Full API contract testing
35. Load testing
36. Staging validation
37. Production release
```

Each stage follows the feature workflow defined in `PLANNING.md`.

---

# 205. Final Agent Instruction

When implementing an endpoint, do not begin with:

> "What code should I write?"

Begin with:

```text
What data does this endpoint operate on?
Who owns that data?
What is the allowed operation?
What validation is required?
What database query is required?
What transaction boundary is required?
What external dependencies exist?
What can fail?
Can the request be retried?
Can it race with another request?
What is the maximum workload?
What data should be returned?
What must never be returned?
How will this be tested?
```

Then implement the smallest correct solution.

The objective is not to produce the largest API.

The objective is to produce a **stable, secure, predictable, efficient, scalable API contract that remains maintainable as the Adaptive Personal Planning System grows from a small V1 deployment to a multi-user production platform.**
