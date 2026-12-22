# ARCHITECTURE.md

## Adaptive Personal Planning System — System Architecture

**Status:** Architecture baseline  
**Source of truth:** `IDEA.md` + `PLANNING.md`  
**Purpose:** Define the implementation architecture, module boundaries, data flow, security boundaries, scalability rules, and coding constraints that the development agent must follow.

---

# 1. Architecture Objective

The Adaptive Personal Planning System is a mobile-first personal planning platform that continuously turns a user's goals, roadmaps, tasks, fixed commitments, availability, deadlines, preferences, and actual progress into an adaptive schedule.

The system follows this loop:

```text
PLAN
  ↓
EXECUTE
  ↓
OBSERVE
  ↓
COMPARE
  ↓
RECALCULATE
  ↓
PLAN AGAIN
```

The architecture must remain:

- modular
- secure
- understandable
- testable
- horizontally scalable
- cost-conscious
- optimized for multiple users
- easy for a small team to maintain
- suitable for gradual feature growth
- free from unnecessary infrastructure complexity

## Core architectural decision

**V1 will use a modular monolith with FastAPI.**

We will **not** introduce microservices, Kafka, Redis, Grafana, Kubernetes, or another infrastructure component unless a measured production requirement proves that the component is necessary.

The first scalability strategy is:

> Better code + correct database design + proper indexes + stateless API + pagination + efficient queries + bounded workloads + background processing where necessary.

---

# 2. High-Level System

```text
                         ┌─────────────────────────┐
                         │       Flutter App       │
                         │ Mobile-first client     │
                         └────────────┬────────────┘
                                      │ HTTPS
                                      ▼
                         ┌─────────────────────────┐
                         │       FastAPI API       │
                         │   Stateless Backend     │
                         └────────────┬────────────┘
                                      │
                ┌─────────────────────┼─────────────────────┐
                │                     │                     │
                ▼                     ▼                     ▼
       ┌────────────────┐    ┌────────────────┐    ┌────────────────┐
       │ Auth / Profile │    │ Planning Core  │    │ AI / Assistant │
       └────────────────┘    └────────────────┘    └────────────────┘
                │                     │                     │
                └─────────────────────┼─────────────────────┘
                                      ▼
                           ┌────────────────────┐
                           │ PostgreSQL /       │
                           │ Supabase           │
                           │ Source of Truth    │
                           └─────────┬──────────┘
                                     │
               ┌─────────────────────┼─────────────────────┐
               │                     │                     │
               ▼                     ▼                     ▼
       ┌────────────────┐    ┌────────────────┐    ┌────────────────┐
       │ Supabase Auth  │    │ Supabase       │    │ Supabase       │
       │                │    │ Storage        │    │ RLS            │
       └────────────────┘    └────────────────┘    └────────────────┘

Optional / external:
       Google Calendar │ GitHub │ Notion │ YouTube │ LLM/Vision/STT │ n8n
```

---

# 3. Architectural Principles

Every implementation decision must follow these principles.

## 3.1 PostgreSQL is the source of truth

Persistent application state belongs in PostgreSQL.

The database is authoritative for:

- users
- profiles
- goals
- roadmaps
- roadmap items
- resources
- tasks
- dependencies
- availability
- calendar events
- schedule blocks
- weekly targets
- progress
- integrations
- notifications
- AI interaction records
- audit records

External services are integrations, not the application's source of truth.

---

## 3.2 FastAPI remains stateless

A FastAPI instance should not depend on local process memory for persistent business state.

Do not store important state in:

- global variables
- Python dictionaries
- local files
- in-memory user sessions
- process-specific caches

Any FastAPI instance should be able to handle any authenticated request.

This allows multiple API instances to run behind a load balancer later without changing application architecture.

---

## 3.3 Modular monolith first

The backend is one deployable FastAPI application, internally divided into strong modules.

```text
FastAPI Application
│
├── Auth
├── Profile
├── Goals
├── Roadmaps
├── Resources
├── Tasks
├── Availability
├── Calendar
├── Scheduling
├── Progress
├── Notifications
├── AI
├── Integrations
├── Analytics
└── Shared Infrastructure
```

Modules must have clear boundaries even though they live in one application.

This gives us:

- low operational complexity
- easy local development
- simple deployment
- simple debugging
- strong code organization
- the ability to extract a service later if evidence requires it

---

# 4. Why We Are Not Using Redis, Kafka, Grafana, or Microservices Initially

These technologies are not forbidden permanently.

They are simply not part of the initial architecture.

## 4.1 Redis

Do not add Redis merely because caching exists.

Start with:

- PostgreSQL indexes
- efficient queries
- pagination
- selective data loading
- request-level optimization
- database constraints
- appropriate HTTP caching where useful
- client-side offline caching

Introduce Redis only if measurements demonstrate a recurring bottleneck such as:

- expensive repeated reads
- high database load from cacheable data
- distributed rate limiting requirements
- shared ephemeral state
- expensive computed results that benefit from centralized caching

Until then, Redis adds operational complexity without guaranteed benefit.

---

## 4.2 Kafka

Kafka is unnecessary for V1.

Normal application events can be handled through:

- database transactions
- explicit service calls
- lightweight background jobs
- n8n for external automation

Kafka should only be considered if the system later develops genuine high-volume event-streaming requirements.

---

## 4.3 Grafana

Grafana is not required for the first monitoring layer.

Use:

- structured application logs
- request IDs
- health/readiness endpoints
- deployment/platform logs
- error tracking such as Sentry
- application metrics where available

The goal is useful observability, not an infrastructure stack for its own sake.

If metric volume and operational complexity later justify a dedicated metrics platform, it can be added without changing the domain architecture.

---

## 4.4 Microservices

Do not split the application into microservices because the feature list is large.

Split only when there is a demonstrated boundary such as:

- independent scaling requirement
- independent deployment requirement
- independent failure isolation requirement
- team ownership requiring isolation
- substantially different workload characteristics

Until then:

```text
One FastAPI deployment
+
Strong internal modules
+
Clean service boundaries
```

is the architecture.

---

# 5. Complete Request Flow

A normal authenticated request follows:

```text
Flutter
  ↓
HTTPS
  ↓
FastAPI Router
  ↓
Authentication
  ↓
Authorization
  ↓
Pydantic Request Validation
  ↓
Application Service
  ↓
Repository
  ↓
PostgreSQL
  ↓
Repository Result
  ↓
Service Business Logic
  ↓
Pydantic Response Schema
  ↓
FastAPI Response
  ↓
Flutter
```

The preferred backend structure is:

```text
Route
  ↓
Service
  ↓
Repository
  ↓
Database
```

Routes must not contain substantial business logic.

---

# 6. Backend Layer Architecture

## 6.1 API / Router Layer

Responsibilities:

- HTTP routing
- authentication dependency
- request parsing
- Pydantic validation
- response serialization
- HTTP status codes
- API versioning
- dependency injection

The router should be thin.

Bad:

```python
@router.post("/tasks")
def create_task(...):
    # 150 lines of scheduling/business logic
```

Good:

```python
@router.post("/tasks")
def create_task(payload, current_user):
    return task_service.create_task(current_user.id, payload)
```

---

## 6.2 Service Layer

The service layer contains application/business rules.

Examples:

```text
TaskService
GoalService
RoadmapService
ScheduleService
CalendarService
ProgressService
AIService
IntegrationService
```

Services coordinate:

- validation beyond schema validation
- transactions
- repositories
- domain rules
- external providers
- scheduler calls
- audit logging

---

## 6.3 Repository Layer

Repositories handle database access.

Example:

```text
TaskRepository
GoalRepository
RoadmapRepository
ScheduleRepository
CalendarRepository
```

Repositories should:

- query the database
- insert/update/delete records
- return domain/application data
- avoid UI logic
- avoid external API logic

This keeps SQL/database behavior isolated.

---

## 6.4 Domain / Core Logic

Important deterministic business logic should be isolated from HTTP.

Examples:

```text
scheduler/
    scoring.py
    constraints.py
    allocator.py
    validator.py

planning/
    workload.py
    deadlines.py
    progress.py

tasks/
    dependency_rules.py

availability/
    slot_generation.py
```

This makes the core system easy to unit test without starting FastAPI.

---

# 7. Recommended Backend Structure

```text
backend/
│
├── app/
│   ├── main.py
│   │
│   ├── api/
│   │   └── v1/
│   │       ├── auth.py
│   │       ├── profile.py
│   │       ├── goals.py
│   │       ├── roadmaps.py
│   │       ├── resources.py
│   │       ├── tasks.py
│   │       ├── availability.py
│   │       ├── calendar.py
│   │       ├── schedules.py
│   │       ├── progress.py
│   │       ├── notifications.py
│   │       ├── ai.py
│   │       └── integrations.py
│   │
│   ├── core/
│   │   ├── config.py
│   │   ├── security.py
│   │   ├── database.py
│   │   ├── logging.py
│   │   ├── errors.py
│   │   └── dependencies.py
│   │
│   ├── models/
│   │   ├── user.py
│   │   ├── goal.py
│   │   ├── roadmap.py
│   │   ├── resource.py
│   │   ├── task.py
│   │   ├── availability.py
│   │   ├── calendar.py
│   │   ├── schedule.py
│   │   ├── progress.py
│   │   ├── integration.py
│   │   ├── notification.py
│   │   └── audit.py
│   │
│   ├── schemas/
│   │   ├── auth.py
│   │   ├── profile.py
│   │   ├── goal.py
│   │   ├── roadmap.py
│   │   ├── resource.py
│   │   ├── task.py
│   │   ├── schedule.py
│   │   ├── progress.py
│   │   └── common.py
│   │
│   ├── repositories/
│   │   ├── goals.py
│   │   ├── roadmaps.py
│   │   ├── resources.py
│   │   ├── tasks.py
│   │   ├── schedules.py
│   │   ├── progress.py
│   │   └── integrations.py
│   │
│   ├── services/
│   │   ├── auth_service.py
│   │   ├── goal_service.py
│   │   ├── roadmap_service.py
│   │   ├── resource_service.py
│   │   ├── task_service.py
│   │   ├── schedule_service.py
│   │   ├── progress_service.py
│   │   ├── ai_service.py
│   │   └── integration_service.py
│   │
│   ├── scheduler/
│   │   ├── context.py
│   │   ├── constraints.py
│   │   ├── scoring.py
│   │   ├── allocator.py
│   │   ├── validator.py
│   │   └── engine.py
│   │
│   ├── integrations/
│   │   ├── google_calendar/
│   │   ├── github/
│   │   ├── notion/
│   │   └── youtube/
│   │
│   ├── ai/
│   │   ├── prompts/
│   │   ├── schemas/
│   │   ├── extraction.py
│   │   ├── voice.py
│   │   ├── vision.py
│   │   └── assistant.py
│   │
│   ├── workers/
│   │   ├── tasks.py
│   │   ├── notifications.py
│   │   └── integrations.py
│   │
│   └── utils/
│       ├── datetime.py
│       ├── pagination.py
│       └── ids.py
│
├── tests/
│   ├── unit/
│   ├── integration/
│   ├── component/
│   └── e2e/
│
├── migrations/
├── requirements.txt
├── .env.example
└── Dockerfile
```

The exact filenames may evolve, but the architectural boundaries must remain.

---

# 8. API Versioning

All public API routes use:

```text
/api/v1/
```

Example:

```text
GET    /api/v1/tasks
POST   /api/v1/tasks
GET    /api/v1/tasks/{task_id}
PATCH  /api/v1/tasks/{task_id}
DELETE /api/v1/tasks/{task_id}
```

Future breaking changes use:

```text
/api/v2/
```

Do not silently break V1 clients.

---

# 9. Authentication and Authorization

Authentication is handled through Supabase Auth.

The backend must validate the authenticated identity before accessing protected resources.

Authorization must verify ownership.

Conceptually:

```text
Request
  ↓
Valid authentication?
  ↓
Authenticated user ID
  ↓
Does requested resource belong to user?
  ↓
Allowed
```

Never trust a client-provided `user_id`.

Example:

```text
PATCH /tasks/{task_id}
```

must determine the authenticated user from the token and then verify:

```text
task.user_id == authenticated_user.id
```

---

# 10. Multi-Tenant Data Isolation

Every user is an isolated tenant.

All user-owned tables must have a clear ownership path.

Preferred pattern:

```text
users
  │
  ├── goals
  ├── roadmaps
  ├── resources
  ├── tasks
  ├── availability
  ├── schedule_blocks
  ├── progress
  └── integrations
```

Use UUID identifiers.

Supabase Row Level Security must reinforce ownership boundaries.

The backend must also enforce authorization.

Do not rely on only one security layer.

---

# 11. Database Architecture

PostgreSQL is the primary persistent store.

Core entities:

```text
users
profiles

goals
roadmaps
roadmap_items
resources

tasks
task_dependencies

availability_rules
calendar_events
schedule_blocks

weekly_targets
progress_records
activity_records

integrations
integration_tokens

notifications
ai_interactions
audit_logs
```

## Relationships

```text
User
 ├── Profile
 ├── Goals
 │    └── Roadmaps
 │         └── Roadmap Items
 │              └── Tasks
 │
 ├── Resources
 ├── Tasks
 │    └── Dependencies
 │
 ├── Availability Rules
 ├── Calendar Events
 ├── Schedule Blocks
 ├── Weekly Targets
 ├── Progress Records
 ├── Activity Records
 ├── Integrations
 ├── Notifications
 ├── AI Interactions
 └── Audit Logs
```

---

# 12. Database Performance Rules

Database scalability is a first-class concern.

## Required practices

- index foreign keys where useful
- index frequently filtered columns
- use composite indexes for common query patterns
- paginate large collections
- avoid `SELECT *` where unnecessary
- fetch only required columns for expensive queries
- avoid N+1 queries
- use transactions for multi-step state changes
- use constraints for data integrity
- avoid unbounded queries
- use database-side filtering
- use bulk operations when appropriate
- inspect slow queries before optimizing blindly

## Never do this

```text
Fetch every task for every user
→ load everything into Python
→ filter in Python
```

Prefer:

```text
Database
→ filter by authenticated user
→ filter by date/status
→ return only required rows
```

---

# 13. Pagination

Any collection that can grow must be paginated.

Examples:

```text
/tasks
/resources
/roadmaps
/activity
/notifications
/audit-logs
```

Do not return thousands of rows in one request.

Use stable pagination based on a deterministic ordering.

The implementation may start with page/limit or cursor pagination, but cursor/keyset pagination should be preferred for very large datasets.

---

# 14. Time and Date Architecture

Time handling is critical because scheduling depends on it.

Store timestamps consistently.

Recommended approach:

- store absolute timestamps in UTC
- store the user's IANA timezone separately
- perform scheduling using the user's timezone
- convert to UTC for persistence
- render in local time in Flutter

Example:

```text
User timezone:
Asia/Karachi

User says:
Study at 8 PM

Scheduler:
8 PM Asia/Karachi

Database:
UTC timestamp
```

Never manually add/subtract timezone offsets.

Use timezone-aware datetime objects.

Special cases must be tested:

- daylight saving transitions
- midnight
- date boundaries
- recurring events
- timezone changes
- all-day events

---

# 15. Scheduling Architecture

The scheduler is one of the most important parts of the system.

The LLM is **not** the scheduler.

The deterministic scheduler is the authority for schedule generation.

```text
User Data
   ↓
PlanningContext
   ↓
Hard Constraints
   ↓
Available Slots
   ↓
Task Scoring
   ↓
Slot Suitability
   ↓
Allocation
   ↓
Validation
   ↓
Schedule Blocks
   ↓
Database
```

---

# 16. PlanningContext

The scheduler should receive a structured context instead of directly querying every table during algorithm execution.

Example conceptual object:

```text
PlanningContext
├── user_timezone
├── planning_window
├── fixed_events
├── availability
├── tasks
├── dependencies
├── deadlines
├── priorities
├── preferences
├── existing_schedule
└── execution_history
```

The service layer builds this context.

The scheduler operates on this context.

This separation makes the scheduler:

- deterministic
- testable
- reusable
- independent of HTTP
- easier to optimize

---

# 17. Scheduler Constraints

## Hard constraints

The scheduler must never violate:

- fixed commitments
- unavailable periods
- already locked events
- invalid task dependencies
- impossible time overlaps
- user-defined protected periods

## Soft constraints

The scheduler should optimize for:

- preferred study/work times
- task priority
- deadlines
- estimated effort
- continuity
- workload balance
- goal importance
- historical completion patterns

Hard constraints always have precedence over soft preferences.

---

# 18. Scheduler Determinism

Given the same:

```text
PlanningContext
+
Scheduler configuration
```

the scheduler should produce the same result.

Avoid random scheduling unless explicitly required.

If randomness is ever introduced, it must be controlled and testable.

Deterministic scheduling makes:

- debugging easier
- regression testing easier
- user explanations easier
- incident reproduction possible

---

# 19. Dynamic Rescheduling

Dynamic rescheduling follows:

```text
Existing Plan
     ↓
Actual Execution
     ↓
Deviation Detected
     ↓
Impact Analysis
     ↓
Selective Recalculation
     ↓
New Plan
```

Do not regenerate the user's entire schedule after every minor event.

Prefer selective recalculation.

Examples:

```text
Task missed
→ recalculate affected future work

Task partially completed
→ reduce remaining effort

New urgent task
→ calculate affected window

Deadline moved
→ recalculate relevant roadmap/task schedule
```

Fixed events remain protected.

---

# 20. Schedule Persistence

Generated schedule blocks are persisted.

The database should record enough information to understand:

- what task was scheduled
- when it was scheduled
- estimated effort
- schedule generation/version if required
- whether the block was completed
- whether it was skipped
- whether it was manually modified
- why it changed where useful

This supports explainability and debugging.

---

# 21. Scheduler Concurrency

Two requests should not corrupt the user's schedule.

Potential race:

```text
Request A → generate schedule
Request B → generate schedule
Request A → save
Request B → save
```

Use appropriate transaction boundaries and concurrency controls.

The implementation must ensure that schedule regeneration cannot create:

- duplicate blocks
- overlapping blocks
- stale overwrites
- lost updates

Idempotency should be used where appropriate.

---

# 22. Task Architecture

A task is the executable unit of planning.

Important task data includes:

```text
title
description
goal_id
roadmap_item_id
priority
deadline
estimated_effort
remaining_effort
status
dependencies
created_at
updated_at
```

The distinction between:

```text
estimated_effort
```

and:

```text
remaining_effort
```

is important.

Execution changes remaining effort without rewriting historical estimates.

---

# 23. Roadmap Architecture

A roadmap describes:

> What needs to be learned or completed.

A schedule describes:

> When that work will happen.

Never merge these concepts into one entity.

Example:

```text
Roadmap:
Learn Machine Learning

Items:
1. Python revision
2. NumPy
3. Pandas
4. Statistics
5. Linear Regression
6. Classification

Tasks:
Specific executable pieces of those items

Schedule:
Monday 7–8 PM → NumPy practice
Tuesday 7–8 PM → Statistics
...
```

---

# 24. Availability Architecture

Availability rules define when the user can generally work.

Examples:

```text
Monday:
18:00–22:00

Tuesday:
19:00–22:00
```

Calendar events and fixed commitments remove unavailable time from these windows.

The scheduler computes:

```text
Available Time
-
Fixed Events
-
Protected Blocks
=
Schedulable Time
```

---

# 25. Calendar Architecture

Internal calendar data is the application's scheduling source of truth.

Google Calendar is an optional external synchronization layer.

```text
Internal Calendar
       │
       ├── Scheduler
       │
       └── Google Calendar Adapter
```

Never make the core scheduler dependent on Google Calendar being available.

If Google fails:

```text
Internal planning continues.
External synchronization retries later.
```

---

# 26. Integration Adapter Pattern

External services must be isolated behind adapters.

Example:

```text
services/
    calendar_service.py

integrations/
    google_calendar/
        client.py
        mapper.py
        sync.py
```

The core application should depend on an interface/contract rather than provider-specific code.

Conceptually:

```python
class CalendarProvider:
    def create_event(...): ...
    def update_event(...): ...
    def delete_event(...): ...
    def list_events(...): ...
```

Google Calendar implements that contract.

This makes future providers easier to add.

---

# 27. Integration Failure Strategy

External APIs can fail.

The application must not assume:

```text
Google API = always available
GitHub API = always available
LLM = always available
YouTube API = always available
```

Use:

- timeouts
- bounded retries
- idempotency
- graceful degradation
- clear error states
- persisted sync status

Never retry indefinitely.

---

# 28. AI Architecture

AI is an assistant layer, not the authority over application state.

```text
User Input
   ↓
AI Processing
   ↓
Structured Proposal
   ↓
Validation
   ↓
User Confirmation where required
   ↓
Application Service
   ↓
Database
```

AI must not directly write arbitrary database state.

---

# 29. Voice Input Architecture

```text
Flutter microphone
       ↓
Speech-to-text
       ↓
Structured AI extraction
       ↓
Pydantic/schema validation
       ↓
Business validation
       ↓
User confirmation
       ↓
Application service
       ↓
PostgreSQL
```

Example:

User:

> "I want to learn FastAPI in the next six weeks."

AI may produce:

```json
{
  "goal_title": "Learn FastAPI",
  "target_window_weeks": 6
}
```

The backend validates this before persistence.

---

# 30. AI Output Rules

Every AI output that affects application behavior must use a strict schema.

Required:

- structured output
- validation
- bounded fields
- allowed enum values
- length limits
- ownership validation
- confirmation for consequential changes

Never execute arbitrary AI-generated code.

Never allow AI output to bypass authorization.

Never trust AI-generated IDs without verifying them against the authenticated user's data.

---

# 31. AI Prompt Injection Protection

External content may contain malicious instructions.

Treat imported:

- webpages
- documents
- notes
- YouTube metadata
- Notion content
- GitHub content

as untrusted data.

The system must distinguish:

```text
System instructions
Developer rules
Application rules
User content
External content
```

External content must never gain authority over system behavior.

---

# 32. File Upload Architecture

For timetable/image/PDF uploads:

```text
Flutter
  ↓
FastAPI
  ↓
Authentication
  ↓
File validation
  ↓
Private Supabase Storage
  ↓
Extraction worker/process
  ↓
Structured extraction
  ↓
Validation
  ↓
User confirmation
  ↓
Database
```

Validate:

- file size
- MIME type
- extension
- content where appropriate
- filename
- storage path

Do not expose private files through permanent public URLs.

Use signed URLs when required.

---

# 33. Background Processing

Expensive or slow work should not block normal API requests.

Examples:

- OCR/vision extraction
- large AI requests
- integration synchronization
- notification processing
- analytics aggregation
- large imports

The first implementation may use a simple background worker/job mechanism appropriate to the deployment environment.

Do not introduce Kafka merely to run background work.

The worker must remain idempotent where possible.

---

# 34. Background Job Reliability

Jobs should have:

```text
job ID
status
attempt count
created time
started time
completed time
error information
```

Where persistence is needed, store job state in PostgreSQL.

Jobs should support:

```text
pending
running
completed
failed
```

Retry only known transient failures.

Permanent failures should become visible instead of retrying forever.

---

# 35. Notifications

Notification generation is based on application state.

Examples:

- upcoming task
- missed session
- schedule change
- deadline warning
- weekly review

The notification service creates notification records.

Delivery can use:

- Firebase Cloud Messaging
- local notifications

Do not make the core planning engine depend on notification delivery.

---

# 36. Client Architecture

Flutter should use a layered architecture.

Conceptually:

```text
UI
 ↓
State / Controller
 ↓
Repository
 ↓
API Client
 ↓
FastAPI
```

The Flutter UI should not contain backend business rules.

Example:

```text
Screen
  ↓
ViewModel/Controller
  ↓
TaskRepository
  ↓
ApiClient
```

---

# 37. Flutter Feature Organization

Recommended structure:

```text
mobile/lib/
│
├── core/
│   ├── networking/
│   ├── auth/
│   ├── storage/
│   ├── errors/
│   └── routing/
│
├── features/
│   ├── auth/
│   ├── dashboard/
│   ├── goals/
│   ├── roadmaps/
│   ├── tasks/
│   ├── schedule/
│   ├── calendar/
│   ├── resources/
│   ├── progress/
│   ├── notifications/
│   └── settings/
│
└── shared/
    ├── widgets/
    ├── models/
    └── utilities/
```

---

# 38. Offline Strategy

Offline support should be practical, not an excuse to duplicate the backend.

The mobile client can cache:

- recent schedules
- recently accessed tasks
- goals
- roadmaps
- basic profile data

Writes made offline must have a clear synchronization strategy.

Never silently overwrite newer server state.

Where conflicts are possible:

```text
Local change
+
Server change
→
Conflict detection
→
Resolution
```

---

# 39. Caching Strategy

Caching is selective.

Cache only when:

1. data is expensive to calculate/fetch,
2. data is requested repeatedly,
3. stale data is acceptable for that use case,
4. invalidation can be reasoned about.

Do not cache mutable user state blindly.

Prefer:

```text
Correctness first
→
Measure
→
Identify bottleneck
→
Cache targeted data
```

Not:

```text
Add Redis everywhere
```

---

# 40. Cache Safety

If caching is introduced later:

- namespace keys by user/tenant
- never allow cross-user cache reads
- define TTLs
- define invalidation rules
- avoid storing secrets
- avoid caching authorization decisions for long periods
- document every cache

Example:

```text
user:{user_id}:dashboard:{date}
```

Never:

```text
dashboard:{date}
```

if the data is user-specific.

---

# 41. API Performance

Each endpoint should be designed around bounded work.

Avoid:

```text
Request
→ fetch everything
→ calculate everything
→ return everything
```

Prefer:

```text
Request
→ validate
→ targeted query
→ targeted calculation
→ bounded response
```

For dashboard endpoints, aggregate only the information required for the current screen.

If an endpoint becomes expensive, profile it before adding infrastructure.

---

# 42. Dashboard Architecture

The dashboard should not trigger dozens of independent API requests if the same information can be safely composed into a bounded endpoint.

Possible:

```text
GET /api/v1/dashboard
```

Response:

```text
today
next_tasks
current_goal
schedule_summary
progress_summary
notifications
```

The backend should optimize this through appropriate queries rather than performing an uncontrolled chain of requests.

---

# 43. Security Architecture

Security is enforced in layers:

```text
HTTPS
 ↓
Authentication
 ↓
Authorization
 ↓
RLS
 ↓
Input Validation
 ↓
Business Validation
 ↓
Database Constraints
 ↓
Audit Logging
```

No single layer is assumed to be sufficient.

---

# 44. Secrets Management

Never commit:

```text
API keys
JWT secrets
OAuth client secrets
database passwords
service tokens
LLM keys
```

Repository must contain:

```text
.env.example
```

but never the real `.env`.

Production secrets must be stored in the deployment platform's secret management mechanism.

---

# 45. Error Handling

All API errors should follow a consistent structure.

Conceptual format:

```json
{
  "error": {
    "code": "TASK_NOT_FOUND",
    "message": "Task was not found.",
    "request_id": "..."
  }
}
```

Do not return:

- stack traces
- SQL statements
- secret values
- internal filesystem paths
- provider credentials

to clients.

Detailed information belongs in secure server logs.

---

# 46. Request IDs

Every request should have a request ID.

Flow:

```text
Client
  ↓
Request ID
  ↓
FastAPI
  ↓
Service
  ↓
Database / external provider
```

The request ID should appear in logs and error responses where appropriate.

This makes debugging production failures much easier.

---

# 47. Observability Without Heavy Infrastructure

Initial observability:

```text
Structured logs
+
Request IDs
+
Health endpoint
+
Readiness endpoint
+
Error tracking
+
Deployment logs
+
Basic application metrics
```

Required endpoints:

```text
GET /health
GET /ready
```

`/health` verifies that the application process is alive.

`/ready` verifies that required dependencies are available enough for traffic.

Do not make health checks unnecessarily expensive.

---

# 48. Logging Rules

Logs should answer:

```text
What happened?
When?
For which request?
For which user/tenant where safe?
How long did it take?
Did it fail?
Why?
```

Never log:

- passwords
- access tokens
- refresh tokens
- API keys
- sensitive personal content unnecessarily
- raw private documents unnecessarily

Use structured logging instead of random `print()` statements.

---

# 49. Audit Logging

Audit important state changes.

Examples:

```text
goal created
task changed
deadline changed
schedule regenerated
integration connected
integration disconnected
important preference changed
```

Audit records should contain enough information to investigate changes without storing unnecessary sensitive data.

---

# 50. Data Integrity

Use database constraints where possible.

Examples:

- foreign keys
- unique constraints
- not-null constraints
- valid enum/state constraints
- ownership relationships

Business validation belongs in the service layer.

Database constraints provide the final integrity boundary.

---

# 51. Transaction Strategy

Use transactions when multiple changes must succeed or fail together.

Example:

```text
Regenerate schedule
    ↓
Delete affected blocks
    ↓
Create new blocks
    ↓
Update schedule metadata
    ↓
Commit
```

If any critical operation fails:

```text
Rollback
```

Do not leave the user with half-written planning state.

---

# 52. Idempotency

Operations that may be retried must be safe to retry.

Important areas:

- external calendar synchronization
- notification delivery
- background jobs
- file extraction
- AI processing
- schedule generation where applicable

Use provider IDs, unique constraints, operation IDs, or idempotency keys as appropriate.

---

# 53. External API Boundary

External API calls must never be spread throughout the codebase.

Bad:

```text
TaskService
→ Google API

Dashboard
→ Google API

Scheduler
→ Google API

AI Service
→ Google API
```

Better:

```text
Google Calendar Adapter
       ↓
Calendar Service
       ↓
Other application modules
```

The external provider remains behind one controlled boundary.

---

# 54. n8n Architecture

n8n is an automation layer, not the core business engine.

Use n8n for workflows such as:

```text
External event
→ automation
→ FastAPI endpoint
→ application logic
```

Do not put critical scheduling logic exclusively inside n8n.

If n8n is unavailable:

```text
Core planning system should continue working.
```

---

# 55. GitHub Activity Architecture

GitHub integration provides activity evidence.

It should not be interpreted as proof that a user learned a topic.

Possible data:

```text
commit activity
repository activity
pull requests
issues
```

The application may use this as one signal in progress analysis.

Never make a single external activity source the authoritative measure of learning.

---

# 56. Personalization Architecture

Personalization should be based on actual behavior.

Potential signals:

```text
average session duration
completion rate
preferred times
missed-session frequency
task estimation error
workload tolerance
historical schedule adjustments
```

Personalization should modify soft scheduling preferences.

It must not override hard constraints.

The user remains able to inspect and control important preferences.

---

# 57. Progress Architecture

Progress should distinguish:

```text
planned work
actual work
remaining work
completed work
```

Example:

```text
Planned:
60 minutes

Completed:
35 minutes

Remaining:
25 minutes
```

Historical records should not be destroyed merely because the plan changes.

This enables future adaptive scheduling.

---

# 58. Analytics Architecture

Analytics should be derived from application data.

Examples:

```text
completion rate
planned vs actual time
missed sessions
deadline adherence
goal progress
weekly workload
schedule stability
```

Analytics should not slow down normal transactional requests unnecessarily.

If aggregation becomes expensive:

- precompute selected summaries
- use periodic jobs
- optimize queries
- introduce additional infrastructure only after measurement

---

# 59. Scalability Model

The first scaling path is:

```text
1 FastAPI instance
      ↓
Optimize queries
      ↓
Add database indexes
      ↓
Add background workers
      ↓
Run multiple FastAPI instances
      ↓
Use load balancing
      ↓
Optimize PostgreSQL
      ↓
Introduce targeted caching if required
```

The application remains stateless, so multiple API instances can be added without redesigning the domain.

---

# 60. Horizontal Scaling

When user traffic grows:

```text
                    ┌── FastAPI #1
Load Balancer ──────┼── FastAPI #2
                    └── FastAPI #3
                           │
                           ▼
                     PostgreSQL
```

All instances share:

- PostgreSQL
- Supabase services
- external APIs

No instance should own persistent user state.

---

# 61. Database as the Scaling Bottleneck

As traffic increases, PostgreSQL is likely to become more important than adding application servers.

Before adding infrastructure:

1. inspect slow queries
2. inspect indexes
3. inspect query counts
4. remove N+1 behavior
5. reduce unnecessary columns
6. paginate
7. reduce duplicate requests
8. optimize transactions
9. archive/partition only when genuinely necessary

Do not solve inefficient SQL with more servers.

---

# 62. Scheduler Scaling

The scheduler is potentially CPU-heavy.

The system should avoid generating schedules for every user continuously.

Use event-driven recalculation.

Examples:

```text
New task
→ schedule affected user

Deadline change
→ schedule affected user

Missed session
→ schedule affected window

Availability change
→ schedule affected window
```

Do not globally regenerate every user's schedule.

---

# 63. Scheduling Window Optimization

Prefer bounded planning windows.

Example:

```text
Daily recalculation:
today → selected future horizon

Weekly planning:
current week → defined planning horizon
```

Do not calculate years of minute-level schedules.

The scheduler should work on the minimum necessary time window.

---

# 64. Preventing Work Amplification

A common scalability problem is accidental repeated work.

Bad:

```text
One task update
→ regenerate 365 days
→ call AI
→ call calendar API
→ rebuild analytics
```

Better:

```text
One task update
→ identify affected schedule window
→ recalculate affected window
→ synchronize only changed external events
```

Every feature must define its impact scope.

---

# 65. API Rate Limiting

Rate limiting should protect expensive endpoints.

Prioritize:

- authentication-related endpoints
- AI endpoints
- file upload endpoints
- timetable extraction
- schedule regeneration
- integration sync

Do not apply arbitrary aggressive limits to normal lightweight reads without a reason.

If distributed rate limiting becomes necessary later, Redis can be evaluated then.

---

# 66. AI Cost Control

AI requests are potentially expensive.

Use:

- bounded input length
- bounded output size
- structured prompts
- model selection based on task complexity
- caching only where safe
- avoid duplicate calls
- batch compatible work
- asynchronous processing for expensive operations

Never call an LLM when deterministic code can solve the problem reliably.

---

# 67. Scheduler vs AI Responsibility

The boundary is strict.

### AI

Can:

- understand natural language
- extract goals
- extract tasks
- interpret timetable images
- summarize progress
- explain schedule decisions
- suggest changes

### Scheduler

Must:

- enforce constraints
- calculate free time
- allocate tasks
- prevent conflicts
- handle deadlines
- generate schedule blocks
- validate schedules

### Database

Must:

- persist authoritative state
- enforce integrity
- provide historical records

---

# 68. Data Flow: Creating a Task

```text
Flutter
  ↓
POST /api/v1/tasks
  ↓
Auth
  ↓
Pydantic validation
  ↓
TaskService
  ↓
Validate goal/roadmap ownership
  ↓
Create task
  ↓
Transaction
  ↓
PostgreSQL
  ↓
Task created
  ↓
Determine whether schedule recalculation is required
  ↓
ScheduleService
  ↓
Scheduler
  ↓
Persist affected schedule
  ↓
Response
```

---

# 69. Data Flow: Missed Session

```text
User misses session
       ↓
Flutter records status
       ↓
FastAPI
       ↓
ProgressService
       ↓
Update actual/remaining effort
       ↓
Identify affected future blocks
       ↓
ScheduleService
       ↓
Scheduler
       ↓
Generate replacement schedule
       ↓
Validate
       ↓
Persist
       ↓
Return updated plan
```

---

# 70. Data Flow: Voice Goal Creation

```text
Voice
 ↓
Speech-to-text
 ↓
AI extraction
 ↓
Structured proposal
 ↓
Schema validation
 ↓
Business validation
 ↓
User confirmation
 ↓
GoalService
 ↓
PostgreSQL
 ↓
Optional schedule recalculation
```

---

# 71. Data Flow: Timetable Import

```text
Image/PDF
 ↓
Secure upload
 ↓
Private storage
 ↓
OCR/Vision
 ↓
Structured events
 ↓
Schema validation
 ↓
Conflict validation
 ↓
User review
 ↓
Persist fixed/recurring events
 ↓
Scheduler updates availability
```

---

# 72. Data Flow: Google Calendar

```text
User connects Google
 ↓
OAuth
 ↓
Secure token storage
 ↓
Calendar Adapter
 ↓
Import/sync
 ↓
Internal calendar_events
 ↓
Scheduler
```

Outbound:

```text
Internal schedule
 ↓
CalendarService
 ↓
Google Adapter
 ↓
Google Calendar
```

The internal database remains authoritative for planning.

---

# 73. Deployment Architecture

Initial production topology:

```text
                Internet
                    │
                    ▼
              HTTPS / TLS
                    │
                    ▼
          ┌──────────────────┐
          │ FastAPI Backend  │
          └────────┬─────────┘
                   │
       ┌───────────┼────────────┐
       │           │            │
       ▼           ▼            ▼
 Supabase DB   Supabase      External APIs
 PostgreSQL    Storage/Auth   / AI Providers
```

Flutter:

```text
Flutter APK / AAB
        ↓
      HTTPS
        ↓
   FastAPI Backend
```

---

# 74. Environment Architecture

Use three logical environments:

```text
Development
Staging
Production
```

Git mapping:

```text
feature/* → test → dev → main
```

Operational meaning:

```text
test
= integration validation

dev
= staging/manual inspection

main
= production
```

The exact deployment provider may be Railway, Render, or an equivalent container platform.

---

# 75. CI/CD Architecture

GitHub Actions should validate changes before merge.

Pipeline concept:

```text
Push feature branch
       ↓
Lint
       ↓
Type/static checks
       ↓
Unit tests
       ↓
Integration tests where configured
       ↓
Build
       ↓
Security checks
       ↓
Pull Request
```

Then:

```text
feature/*
   ↓
test
   ↓
integration tests
   ↓
dev
   ↓
manual validation
   ↓
main
   ↓
production deployment
```

---

# 76. Migration Architecture

Database schema changes must be version-controlled.

Rules:

- every schema change gets a migration
- migrations are reviewed
- destructive migrations require explicit care
- production migrations must be tested before release
- application code and schema version must remain compatible

Never manually change production schema without recording the change.

---

# 77. Failure Isolation

Failures in optional services must not unnecessarily bring down core planning.

Examples:

```text
Google Calendar unavailable
→ planning still works

GitHub unavailable
→ planning still works

YouTube unavailable
→ planning still works

n8n unavailable
→ planning still works

LLM unavailable
→ deterministic task/schedule features still work
```

Core functionality should degrade gracefully.

---

# 78. External Dependency Timeouts

Every external request must have a bounded timeout.

Never allow:

```text
request
→ external API
→ wait forever
```

Use:

```text
timeout
→ controlled failure
→ log
→ user-safe error
→ retry if appropriate
```

---

# 79. API Response Design

Responses should be predictable.

Use consistent:

- status codes
- schemas
- error structures
- pagination metadata
- timestamps
- identifiers

Avoid endpoint-specific response styles unless there is a real reason.

---

# 80. API Contract Stability

Before implementation of a module:

1. define request schema
2. define response schema
3. define error behavior
4. define authorization
5. define pagination if needed
6. define side effects
7. define transaction behavior
8. define integration behavior

Then implement.

This prevents frontend/backend drift.

---

# 81. Module Dependency Rules

Recommended dependency direction:

```text
API
 ↓
Services
 ↓
Domain/Core
 ↓
Repositories
 ↓
Database
```

External integrations are accessed through service boundaries.

Avoid circular dependencies.

Example of a bad dependency:

```text
Repository
→ Flutter/UI concept
```

Repositories must never depend on presentation concerns.

---

# 82. Shared Utilities

Shared utilities should remain small.

Examples:

- datetime handling
- pagination
- IDs
- validation helpers
- error classes

Do not create a giant:

```text
utils.py
```

containing unrelated logic.

If a utility becomes domain-specific, move it into the relevant module.

---

# 83. Avoiding Overengineering

Do not introduce abstractions merely to make the architecture look sophisticated.

Before adding:

- repository abstraction
- cache
- queue
- event bus
- service
- adapter
- helper
- factory

ask:

```text
Does this solve a real current problem?
Is the boundary clear?
Does it reduce complexity?
Will it be tested?
```

If not, keep the implementation simpler.

---

# 84. Code Optimization Rules

The system must favor efficient, readable implementations.

If a solution can be implemented correctly in:

```text
10 clear lines
```

do not write:

```text
100 lines
```

just to appear architecturally complex.

However, brevity must not remove:

- validation
- security
- readability
- maintainability
- tests
- error handling

The target is:

> Minimal correct complexity.

---

# 85. No Duplicate Business Logic

A business rule must have one authoritative implementation.

Bad:

```text
Flutter calculates deadline logic
Backend calculates deadline logic
Scheduler calculates deadline logic differently
```

Better:

```text
Backend domain/service logic
        ↓
single authoritative rule
```

The Flutter client may perform UI-level validation for user experience, but the backend remains authoritative.

---

# 86. No Hidden Business Logic in SQL

SQL should handle:

- filtering
- joins
- aggregation
- ordering
- persistence

Complex business rules should remain understandable in application/domain code unless database-side execution clearly provides a correctness/performance advantage.

---

# 87. Testing Architecture

Testing exists at multiple levels.

```text
Unit
 ↓
Integration
 ↓
Component
 ↓
E2E
 ↓
Manual staging validation
```

## Unit tests

Test:

- scheduler scoring
- constraints
- date handling
- dependency rules
- workload calculations
- validation

## Integration tests

Test:

- FastAPI + database
- authentication
- repositories
- service transactions
- integrations

## Component tests

Test:

- Flutter feature behavior
- API feature boundaries

## E2E

Test:

```text
login
→ create goal
→ create roadmap
→ create task
→ schedule
→ execute
→ miss session
→ reschedule
```

---

# 88. Scheduler Test Matrix

At minimum test:

- fixed commitments
- availability
- deadlines
- priority
- dependencies
- task splitting
- hard constraints
- soft preferences
- empty availability
- overloaded workload
- impossible deadlines
- timezone handling
- midnight boundaries
- repeated generation
- deterministic output
- concurrent regeneration
- locked schedule blocks
- partial completion
- missed sessions

---

# 89. Security Test Matrix

Test:

- unauthenticated access
- invalid tokens
- expired tokens
- cross-user resource access
- RLS isolation
- malformed input
- oversized payloads
- malicious filenames
- unsupported file types
- prompt injection
- OAuth state validation
- token leakage
- CORS behavior
- error leakage
- log leakage
- rate limits

---

# 90. Performance Test Matrix

Measure:

- common API latency
- dashboard latency
- task listing latency
- schedule generation time
- database query count
- slow queries
- large task sets
- large roadmaps
- concurrent users
- external API latency
- background job throughput

Do not optimize based only on intuition.

---

# 91. Production Readiness

Before production:

```text
✓ Tests passing
✓ Security review completed
✓ No secrets in repository
✓ Database migrations verified
✓ RLS verified
✓ API authorization verified
✓ Error handling verified
✓ Logging verified
✓ Health/readiness verified
✓ External timeouts verified
✓ Scheduler regression tests passing
✓ Performance bottlenecks reviewed
✓ Flutter release build verified
✓ Production environment variables verified
✓ Backup/recovery strategy reviewed
✓ context.md updated
✓ repeated bugs.md reviewed
✓ No debug code
✓ No unnecessary TODOs
✓ No dead code
✓ No duplicate logic
```

---

# 92. Development Agent Rules

The coding agent must follow these rules throughout implementation.

## Before coding

Read:

```text
IDEA.md
PLANNING.md
ARCHITECTURE.md
context.md
repeated bugs.md
```

Inspect existing code before creating new code.

Never assume a module does not already exist.

---

## During coding

- implement one feature at a time
- use a feature branch
- follow existing architecture
- reuse existing services where appropriate
- do not duplicate logic
- validate all external input
- protect user ownership
- write tests
- keep functions focused
- keep database queries bounded
- avoid unnecessary dependencies
- avoid infrastructure additions without measured need

---

## Before merging

Perform:

```text
Implementation
→ Tests
→ Security check
→ Performance check
→ Consistency review
→ context.md update
→ repeated bugs.md update if required
→ feature → test
```

---

# 93. Context Documentation

`context.md` is the centralized implementation memory.

For each meaningful feature or bug fix, record approximately 3–4 lines:

```text
## [DATE] — [FEATURE]

Changed: ...
Issue / Root Cause: ...
Resolution: ...
Affected: ...
```

This allows a new development agent to understand important decisions even if previous conversation context is unavailable.

---

# 94. Repeated Bug Documentation

`repeated bugs.md` is for recurring failures.

Record:

```text
Bug
Root Cause
Why It Repeats
Permanent Fix
Regression Test
Affected Modules
```

If the same file or module repeatedly causes unrelated failures, stop patching symptoms.

Investigate the architectural root cause.

---

# 95. Git Architecture

The required branch flow is:

```text
feature/*
    ↓
  test
    ↓
   dev
    ↓
  main
```

Meaning:

### `feature/*`

Individual development work.

### `test`

Integration branch.

All feature components are combined here and tested together.

### `dev`

Staging/manual validation branch.

Akif verifies:

- UI consistency
- complete flows
- real-world scenarios
- cross-module behavior

### `main`

Production.

No direct commits.

---

# 96. Feature Boundary Rule

A feature branch should represent one coherent change.

Examples:

```text
feature/auth
feature/task-management
feature/scheduler-v1
feature/voice-goal-input
feature/google-calendar
```

Avoid giant branches containing unrelated modules.

---

# 97. Merge Safety

Before:

```text
feature → test
```

the feature must pass its own quality gate.

Before:

```text
test → dev
```

the integrated system must pass integration/regression tests.

Before:

```text
dev → main
```

manual staging validation must be complete.

---

# 98. Architecture Evolution

This architecture is intentionally designed to evolve.

Possible future progression:

```text
V1
Modular FastAPI Monolith
        ↓
Multiple FastAPI instances
        ↓
Background workers
        ↓
Targeted caching
        ↓
Database optimization
        ↓
Dedicated service extraction only if justified
```

The domain architecture should remain stable even if infrastructure changes.

---

# 99. When to Introduce New Infrastructure

A new infrastructure component requires evidence.

Before adding Redis/Kafka/another service, document:

```text
Problem
Current measured behavior
Why current architecture is insufficient
Expected benefit
Operational cost
Failure behavior
Security implications
Alternative considered
Migration/rollback plan
```

No technology is added because it is fashionable.

---

# 100. Architecture Decision Record Rule

Major architecture changes should be documented.

Example:

```text
ADR-001 — Keep modular monolith
ADR-002 — PostgreSQL as source of truth
ADR-003 — Scheduler separate from LLM
ADR-004 — No Redis in V1
ADR-005 — Internal calendar as source of truth
```

This prevents future agents from repeatedly reconsidering already-settled decisions without evidence.

---

# 101. Final Architecture

The complete architecture can be summarized as:

```text
                         ┌──────────────────────┐
                         │      Flutter App     │
                         │ UI + Local Cache     │
                         └──────────┬───────────┘
                                    │ HTTPS
                                    ▼
                         ┌──────────────────────┐
                         │      FastAPI         │
                         │   Stateless API      │
                         └──────────┬───────────┘
                                    │
        ┌───────────────────────────┼───────────────────────────┐
        │                           │                           │
        ▼                           ▼                           ▼
 ┌──────────────┐           ┌───────────────┐          ┌───────────────┐
 │ API / Auth   │           │ Core Services │          │ AI Services   │
 └──────┬───────┘           └───────┬───────┘          └───────┬───────┘
        │                           │                           │
        │                           ▼                           │
        │                  ┌─────────────────┐                 │
        │                  │ Scheduler Core  │                 │
        │                  │ deterministic   │                 │
        │                  └────────┬────────┘                 │
        │                           │                           │
        └───────────────────────────┼───────────────────────────┘
                                    ▼
                         ┌──────────────────────┐
                         │ Repositories / ORM   │
                         └──────────┬───────────┘
                                    ▼
                         ┌──────────────────────┐
                         │ PostgreSQL /         │
                         │ Supabase             │
                         │ SOURCE OF TRUTH      │
                         └──────────┬───────────┘
                                    │
                 ┌──────────────────┼──────────────────┐
                 │                  │                  │
                 ▼                  ▼                  ▼
          Supabase Storage     Auth / RLS       Persistent State


External adapters:
Google Calendar │ GitHub │ Notion │ YouTube │ AI Providers │ n8n

Background work:
Workers / Jobs → PostgreSQL + External APIs

Observability:
Structured Logs + Request IDs + Sentry + Health/Readiness
```

---

# 102. Architecture North Star

The system must remain:

> **Simple at the infrastructure level, strong at the software-engineering level.**

That means:

```text
No unnecessary services
        +
Clean module boundaries
        +
FastAPI stateless backend
        +
PostgreSQL source of truth
        +
Efficient SQL
        +
Deterministic scheduler
        +
AI as assistant, not authority
        +
Secure multi-tenant isolation
        +
Bounded workloads
        +
Background processing where needed
        +
Strong testing
        +
Measured optimization
        +
Disciplined Git workflow
```

The architecture should scale by improving the system that already exists before adding another system around it.

---

# 103. Implementation Order

The development agent should follow this dependency order:

```text
1. Repository foundation
2. Configuration and environments
3. Supabase / PostgreSQL
4. Authentication
5. Profile
6. Fixed schedule / availability
7. Goals
8. Roadmaps
9. Resources
10. Tasks
11. Weekly targets
12. Scheduler V1
13. Progress tracking
14. Dynamic rescheduling
15. Notifications
16. Offline client support
17. Voice input
18. Timetable import
19. AI roadmap extraction
20. Google Calendar
21. GitHub
22. n8n
23. Notion
24. YouTube
25. Personalization
26. Analytics
27. Performance optimization
28. Security hardening
29. Observability
30. Full integration testing
31. Staging validation
32. Production release
```

Dependencies must be respected.

Do not implement downstream features before their required foundation exists.

---

# 104. Final Rule for the Agent

When uncertain about an implementation decision, prefer the option that:

1. preserves the existing architecture,
2. minimizes new complexity,
3. keeps business logic deterministic,
4. keeps PostgreSQL authoritative,
5. keeps FastAPI stateless,
6. protects tenant isolation,
7. is easy to test,
8. can scale horizontally,
9. can be measured,
10. can be replaced later without rewriting the whole system.

The objective is not to build the most technologically complicated architecture.

The objective is to build a **production-grade adaptive planning system that remains simple enough to understand and strong enough to scale.**

---

# 105. Visual Architecture & Viva Flow Diagrams

## 105.1 Complete System & Runtime Architecture

```mermaid
flowchart TB
    USER["User (Android / Web)"]
    MOBILE["Flutter App (Riverpod + GoRouter + Dio + OfflineStore)"]
    API["FastAPI Modular Monolith (:8000, Stateless API)"]
    WORKER["Background Worker (--pool default, ai, imports, sync, notifications)"]
    DB[("Supabase PostgreSQL (33 Tables + RLS + SKIP LOCKED jobs)")]
    AUTH["Supabase Auth (JWKS / JWT)"]
    STORAGE["Supabase Private Storage (user-uploads)"]
    AI["AI Providers (Groq Whisper/LLM + Gemini Vision/JSON)"]
    EXT["Integrations (Google Calendar, GitHub, Notion, YouTube)"]
    N8N["n8n Automation (/internal/triggers/*)"]

    USER --> MOBILE
    MOBILE -->|"HTTPS + Bearer JWT"| API
    MOBILE -->|"Sign-in / Session"| AUTH
    API -->|"Verify JWKS"| AUTH
    API -->|"Async SQLAlchemy"| DB
    API -->|"Signed URLs"| STORAGE
    API -->|"Enqueue Jobs"| DB
    WORKER -->|"FOR UPDATE SKIP LOCKED + Lease Heartbeat"| DB
    WORKER --> STORAGE
    API -->|"Voice / Assistant"| AI
    WORKER -->|"Timetable / Roadmap Extraction"| AI
    WORKER -->|"Sync / Import"| EXT
    API -->|"YouTube / OAuth"| EXT
    N8N -->|"INTERNAL_API_TOKEN"| API
```

## 105.2 End-to-End User Flow (Onboarding to Adaptive Loop)

```mermaid
flowchart LR
    S01["S01 Splash & Session Check"] --> S02["S02-S03 Welcome & Auth (Google / Email)"]
    S02 -->|New user| S04["S04 Life Domains"]
    S02 -->|Returning user| S12["Workspace: S12 Today"]
    S04 --> S05["S05 Fixed Schedule & Timetable PDF/Image Import"]
    S05 --> S06["S06 Goals & Deadlines"]
    S06 --> S07["S07 Roadmap Builder / Voice / AI Stages"]
    S07 --> S08["S08 Learning Resources"]
    S08 --> S09["S09 Review & Confirm"]
    S09 -->|"POST /onboarding/complete"| S10["S10 Generating (Poll GET /jobs/id)"]
    S10 --> S11["S11 Initial Plan Review"]
    S11 --> S12
    S12 --> S13["S13/S21 Plan (Day, Week, Upcoming)"]
    S12 --> S14["S14-S16 Goals -> Roadmap -> Step Detail"]
    S14 --> S17["S17 Task Detail & Checklist"]
    S17 -->|"Start session"| S18["S18 Dark Focus Mode Timer"]
    S18 -->|"Finish"| S19["S19 Session Summary + Plan Diff"]
    S13 -->|"Miss / Partial / Move / New Deadline"| RESCHED["Dynamic Rescheduler + Explanation"]
    RESCHED -->|"S20 What Changed?"| S12
```

## 105.3 Data & Model Layering (Flutter -> FastAPI -> PostgreSQL)

```mermaid
flowchart LR
    UI["Flutter Screens (Widgets)"] -->|"Watches Providers"| REPO["Flutter Repositories & Domain Models (*_models.dart)"]
    REPO -->|"JSON over Dio / Cached in OfflineStore"| SCHEMA["Pydantic Schemas (schemas.py: Request/Response Validation)"]
    SCHEMA -->|"Calls"| SVC["Module Services (service.py: Ownership + Transactions)"]
    SVC -->|"Pure Logic / No IO"| DOM["Domain Dataclasses (domain.py, engine/types.py)"]
    SVC -->|"Reads / Writes"| ORM["SQLAlchemy ORM Models (models.py: Mapped Tables)"]
    ORM -->|"Mirrors"| SQL[("Supabase Migrations (33 Tables + RLS Policies)")]
```

## 105.4 Deterministic Scheduler vs AI & Dynamic Rescheduling Sequence

```mermaid
sequenceDiagram
    participant U as Flutter Client
    participant API as FastAPI Service
    participant DB as PostgreSQL
    participant AI as Gemini / Groq
    participant W as Worker Pool

    Note over U,AI: AI proposes structure; Scheduler owns the calendar
    U->>API: Submit roadmap description or timetable file
    API->>DB: Enqueue ai job + return job_id
    W->>DB: Claim job (FOR UPDATE SKIP LOCKED + lease)
    W->>AI: Extract structured JSON proposal
    W->>DB: Validate & save AIProposal (pending review)
    U->>API: Confirm proposal
    API->>DB: Create Goal / RoadmapItems / Tasks atomically
    API->>DB: Build PlanningContext (free windows - locked - fixed)
    API->>API: Run deterministic allocator & validator
    API->>DB: Save ScheduleRun, ScheduleBlocks, ScheduleChanges
    U->>API: Report partial completion or missed block
    API->>DB: Recompute affected horizon only & explain diff
```
