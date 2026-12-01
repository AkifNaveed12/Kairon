# 03 — Low-Level Backend Architecture

## Adaptive Personal Planning System

**Document type:** Architecture — Low-Level Backend Architecture  
**Diagram ID:** A03  
**Status:** Baseline backend architecture  
**Depends on:** `01-system-context.md`, `02-high-level-system-architecture.md`  
**Purpose:** Define the internal structure of the FastAPI backend, including request flow, routers, authentication, authorization, validation, application services, domain logic, repositories, integrations, scheduler, AI, background jobs, transactions, and infrastructure boundaries.

---

# 1. Purpose

This document translates the high-level backend architecture into an implementation-oriented structure.

It answers:

> **When a request enters the FastAPI backend, which layers process it, where does each responsibility belong, and how does it reach persistent state or an external provider?**

This document is intentionally detailed enough for an AI coding agent to use when creating or modifying backend code.

It does not freeze:

- exact database columns
- exact API endpoint names
- exact Python class names where not yet finalized
- exact queue technology
- exact deployment provider
- exact AI model

Those are defined by their corresponding documents.

---

# 2. Backend Architectural Principle

The backend follows:

```text
HTTP Request
    ↓
Router
    ↓
Authentication / Authorization
    ↓
Request Validation
    ↓
Application Service
    ↓
Domain Logic
    ↓
Repository / Integration Adapter
    ↓
Infrastructure
    ↓
Database / External Provider
```

The reverse response path is:

```text
Database / Provider
    ↓
Repository / Adapter
    ↓
Domain / Service
    ↓
Response Schema
    ↓
FastAPI
    ↓
HTTP Response
    ↓
Flutter
```

The router is a transport boundary.

The service layer is an application/business orchestration boundary.

The repository is a persistence boundary.

The integration adapter is an external-provider boundary.

---

# 3. Backend Low-Level Architecture

```mermaid
flowchart TB

    %% =========================================================
    %% CLIENT
    %% =========================================================

    CLIENT["Flutter Client"]

    %% =========================================================
    %% EDGE
    %% =========================================================

    subgraph EDGE["FastAPI Edge"]
        direction TB

        ROUTER["API Router<br/>HTTP Transport"]

        AUTH_DEP["Authentication Dependency<br/>JWT / Supabase Auth Context"]

        AUTHZ["Authorization Layer<br/>Ownership / Permissions / RLS Context"]

        VALIDATOR["Request Validation<br/>Pydantic Schemas • Limits • Normalization"]

        RATE["Rate Limiting / Abuse Protection"]

        ERROR_HANDLER["Central Error Handler<br/>Consistent API Errors • Request ID"]

        ROUTER --> AUTH_DEP
        AUTH_DEP --> AUTHZ
        AUTHZ --> VALIDATOR
        VALIDATOR --> RATE
        RATE --> ERROR_HANDLER
    end

    %% =========================================================
    %% APPLICATION SERVICES
    %% =========================================================

    subgraph APP["Application Service Layer"]
        direction TB

        PROFILE_SVC["ProfileService"]
        GOAL_SVC["GoalService"]
        ROADMAP_SVC["RoadmapService"]
        RESOURCE_SVC["ResourceService"]
        TASK_SVC["TaskService"]
        AVAIL_SVC["AvailabilityService"]
        CALENDAR_SVC["CalendarService"]
        TARGET_SVC["WeeklyTargetService"]
        PROGRESS_SVC["ProgressService"]
        NOTIFY_SVC["NotificationService"]
        DASHBOARD_SVC["DashboardService"]
        INTEGRATION_SVC["IntegrationService"]
        AI_SVC["AIService"]
        FILE_SVC["FileProcessingService"]
        AUDIT_SVC["AuditService"]
    end

    %% =========================================================
    %% DOMAIN
    %% =========================================================

    subgraph DOMAIN["Domain / Planning Layer"]
        direction TB

        TASK_DOMAIN["Task Domain Rules"]
        GOAL_DOMAIN["Goal Domain Rules"]
        ROADMAP_DOMAIN["Roadmap Domain Rules"]
        AVAIL_DOMAIN["Availability Rules"]
        PROGRESS_DOMAIN["Progress Rules"]
        CALENDAR_DOMAIN["Calendar / Schedule Rules"]

        SCHED_CONTEXT["PlanningContext Builder"]
        HARD_CONSTRAINT["Hard Constraint Validator"]
        TASK_SCORER["Task Prioritization / Scoring"]
        SLOT_SCORER["Slot Suitability / Scoring"]
        ALLOCATOR["Schedule Allocator"]
        SCHEDULE_VALIDATOR["Schedule Validator"]
        SCHEDULER["Scheduler"]
        RESCHEDULER["Dynamic Rescheduler"]
        EXPLANATION["Schedule Explanation Builder"]

        AI_VALIDATOR["AI Output / Domain Validator"]
    end

    %% =========================================================
    %% DATA ACCESS
    %% =========================================================

    subgraph DATA_ACCESS["Data Access Layer"]
        direction TB

        REPO_PROFILE["ProfileRepository"]
        REPO_GOAL["GoalRepository"]
        REPO_ROADMAP["RoadmapRepository"]
        REPO_RESOURCE["ResourceRepository"]
        REPO_TASK["TaskRepository"]
        REPO_AVAIL["AvailabilityRepository"]
        REPO_CAL["CalendarRepository"]
        REPO_TARGET["WeeklyTargetRepository"]
        REPO_PROGRESS["ProgressRepository"]
        REPO_NOTIFY["NotificationRepository"]
        REPO_INTEGRATION["IntegrationRepository"]
        REPO_AI["AIInteractionRepository"]
        REPO_AUDIT["AuditRepository"]
    end

    %% =========================================================
    %% INFRASTRUCTURE
    %% =========================================================

    subgraph INFRA["Infrastructure Layer"]
        direction TB

        ORM["SQLAlchemy / Database Session"]
        DB[("Supabase PostgreSQL")]

        STORAGE["Supabase Storage"]

        CACHE["Redis — Optional"]

        AUTH["Supabase Auth"]
    end

    %% =========================================================
    %% INTEGRATIONS
    %% =========================================================

    subgraph PROVIDER["Integration / Provider Layer"]
        direction TB

        GOOGLE_ADAPTER["Google Calendar Adapter"]
        GITHUB_ADAPTER["GitHub Adapter"]
        NOTION_ADAPTER["Notion Adapter"]
        YOUTUBE_ADAPTER["YouTube Adapter"]

        AI_PROVIDER["AI Provider Adapter"]
        FCM_ADAPTER["Notification Provider Adapter"]
        N8N_ADAPTER["n8n Adapter"]
    end

    %% =========================================================
    %% BACKGROUND
    %% =========================================================

    subgraph ASYNC["Background Processing"]
        direction TB

        JOB_DISPATCHER["Job Dispatcher"]
        WORKER["Worker"]
        JOB_HANDLER["Job Handlers"]
        RETRY["Retry / Backoff / Idempotency"]
    end

    %% =========================================================
    %% OBSERVABILITY
    %% =========================================================

    OBS["Observability<br/>Logs • Metrics • Errors • Traces"]

    %% =========================================================
    %% CLIENT → EDGE
    %% =========================================================

    CLIENT -->|"HTTPS / JSON"| ROUTER

    %% =========================================================
    %% EDGE → APPLICATION
    %% =========================================================

    ERROR_HANDLER --> PROFILE_SVC
    ERROR_HANDLER --> GOAL_SVC
    ERROR_HANDLER --> ROADMAP_SVC
    ERROR_HANDLER --> RESOURCE_SVC
    ERROR_HANDLER --> TASK_SVC
    ERROR_HANDLER --> AVAIL_SVC
    ERROR_HANDLER --> CALENDAR_SVC
    ERROR_HANDLER --> TARGET_SVC
    ERROR_HANDLER --> PROGRESS_SVC
    ERROR_HANDLER --> NOTIFY_SVC
    ERROR_HANDLER --> DASHBOARD_SVC
    ERROR_HANDLER --> INTEGRATION_SVC
    ERROR_HANDLER --> AI_SVC
    ERROR_HANDLER --> FILE_SVC

    %% =========================================================
    %% SERVICE → DOMAIN
    %% =========================================================

    GOAL_SVC --> GOAL_DOMAIN
    ROADMAP_SVC --> ROADMAP_DOMAIN
    TASK_SVC --> TASK_DOMAIN
    AVAIL_SVC --> AVAIL_DOMAIN
    CALENDAR_SVC --> CALENDAR_DOMAIN
    PROGRESS_SVC --> PROGRESS_DOMAIN

    TASK_SVC --> SCHEDULER
    CALENDAR_SVC --> SCHEDULER
    AVAIL_SVC --> SCHEDULER
    GOAL_SVC --> SCHEDULER
    ROADMAP_SVC --> SCHEDULER
    TARGET_SVC --> SCHEDULER
    PROGRESS_SVC --> RESCHEDULER

    RESCHEDULER --> SCHEDULER

    AI_SVC --> AI_VALIDATOR
    AI_VALIDATOR --> GOAL_DOMAIN
    AI_VALIDATOR --> ROADMAP_DOMAIN
    AI_VALIDATOR --> TASK_DOMAIN
    AI_VALIDATOR --> CALENDAR_DOMAIN

    %% =========================================================
    %% SCHEDULER INTERNAL FLOW
    %% =========================================================

    SCHEDULER --> SCHED_CONTEXT
    SCHED_CONTEXT --> HARD_CONSTRAINT
    HARD_CONSTRAINT --> TASK_SCORER
    TASK_SCORER --> SLOT_SCORER
    SLOT_SCORER --> ALLOCATOR
    ALLOCATOR --> SCHEDULE_VALIDATOR
    SCHEDULE_VALIDATOR --> EXPLANATION

    RESCHEDULER --> SCHED_CONTEXT
    RESCHEDULER --> HARD_CONSTRAINT

    %% =========================================================
    %% SERVICE → REPOSITORY
    %% =========================================================

    PROFILE_SVC --> REPO_PROFILE
    GOAL_SVC --> REPO_GOAL
    ROADMAP_SVC --> REPO_ROADMAP
    RESOURCE_SVC --> REPO_RESOURCE
    TASK_SVC --> REPO_TASK
    AVAIL_SVC --> REPO_AVAIL
    CALENDAR_SVC --> REPO_CAL
    TARGET_SVC --> REPO_TARGET
    PROGRESS_SVC --> REPO_PROGRESS
    NOTIFY_SVC --> REPO_NOTIFY
    INTEGRATION_SVC --> REPO_INTEGRATION
    AI_SVC --> REPO_AI
    AUDIT_SVC --> REPO_AUDIT

    %% =========================================================
    %% SCHEDULER → REPOSITORY
    %% =========================================================

    SCHED_CONTEXT --> REPO_TASK
    SCHED_CONTEXT --> REPO_GOAL
    SCHED_CONTEXT --> REPO_ROADMAP
    SCHED_CONTEXT --> REPO_AVAIL
    SCHED_CONTEXT --> REPO_CAL
    SCHED_CONTEXT --> REPO_TARGET
    SCHED_CONTEXT --> REPO_PROGRESS

    ALLOCATOR --> REPO_CAL

    %% =========================================================
    %% REPOSITORY → ORM → DATABASE
    %% =========================================================

    REPO_PROFILE --> ORM
    REPO_GOAL --> ORM
    REPO_ROADMAP --> ORM
    REPO_RESOURCE --> ORM
    REPO_TASK --> ORM
    REPO_AVAIL --> ORM
    REPO_CAL --> ORM
    REPO_TARGET --> ORM
    REPO_PROGRESS --> ORM
    REPO_NOTIFY --> ORM
    REPO_INTEGRATION --> ORM
    REPO_AI --> ORM
    REPO_AUDIT --> ORM

    ORM --> DB

    %% =========================================================
    %% STORAGE
    %% =========================================================

    FILE_SVC --> STORAGE

    %% =========================================================
    %% AUTH
    %% =========================================================

    AUTH_DEP --> AUTH

    %% =========================================================
    %% CACHE
    %% =========================================================

    EDGE -.->|"Only justified use"| CACHE
    APP -.->|"Only justified use"| CACHE

    %% =========================================================
    %% INTEGRATIONS
    %% =========================================================

    INTEGRATION_SVC --> GOOGLE_ADAPTER
    INTEGRATION_SVC --> GITHUB_ADAPTER
    INTEGRATION_SVC --> NOTION_ADAPTER
    INTEGRATION_SVC --> YOUTUBE_ADAPTER

    GOOGLE_ADAPTER --> REPO_INTEGRATION
    GITHUB_ADAPTER --> REPO_INTEGRATION
    NOTION_ADAPTER --> REPO_INTEGRATION
    YOUTUBE_ADAPTER --> REPO_INTEGRATION

    AI_SVC --> AI_PROVIDER
    AI_PROVIDER --> REPO_AI

    NOTIFY_SVC --> FCM_ADAPTER
    N8N_ADAPTER --> N8N_ADAPTER

    %% =========================================================
    %% ASYNC
    %% =========================================================

    AI_SVC --> JOB_DISPATCHER
    FILE_SVC --> JOB_DISPATCHER
    INTEGRATION_SVC --> JOB_DISPATCHER
    NOTIFY_SVC --> JOB_DISPATCHER

    JOB_DISPATCHER --> WORKER
    WORKER --> RETRY
    RETRY --> JOB_HANDLER

    JOB_HANDLER --> AI_SVC
    JOB_HANDLER --> FILE_SVC
    JOB_HANDLER --> INTEGRATION_SVC
    JOB_HANDLER --> NOTIFY_SVC

    %% =========================================================
    %% AUDIT
    %% =========================================================

    PROFILE_SVC --> AUDIT_SVC
    GOAL_SVC --> AUDIT_SVC
    ROADMAP_SVC --> AUDIT_SVC
    TASK_SVC --> AUDIT_SVC
    CALENDAR_SVC --> AUDIT_SVC
    AI_SVC --> AUDIT_SVC
    INTEGRATION_SVC --> AUDIT_SVC

    AUDIT_SVC --> REPO_AUDIT

    %% =========================================================
    %% OBSERVABILITY
    %% =========================================================

    EDGE -.-> OBS
    APP -.-> OBS
    DOMAIN -.-> OBS
    DATA_ACCESS -.-> OBS
    ASYNC -.-> OBS
    PROVIDER -.-> OBS


---

# 4. Layer Responsibilities

## 4.1 API Router Layer

The router layer owns HTTP transport concerns only.

It is responsible for:

- route registration
- HTTP method/path
- dependency injection
- authentication dependency attachment
- request schema declaration
- response schema declaration
- calling the appropriate application service
- translating service results into API responses

It must not own complex business logic.

### Good

```text
Router
  ↓
TaskService.create_task(...)
```

### Bad

```text
Router
  ↓
Validate deadline
  ↓
Calculate scheduler score
  ↓
Query five tables
  ↓
Modify task
  ↓
Call Google
  ↓
Send notification
```

Move that logic into appropriate services/domain components.

---

# 5. Authentication Layer

Authentication determines the identity associated with the request.

Conceptually:

```text
Request
  ↓
Authorization Header / Session
  ↓
Supabase Auth verification
  ↓
Authenticated User Context
```

The resulting identity context should be passed through the application request lifecycle.

Never trust a user ID supplied solely in the request body when the authenticated identity is available.

---

# 6. Authorization Layer

Authentication is not authorization.

Authorization must answer:

```text
Who is requesting this?
What resource is being accessed?
Does this user own or have permission for it?
What operation are they allowed to perform?
```

Typical ownership flow:

```text
Authenticated User
      ↓
Resource ID
      ↓
Ownership / Permission Check
      ↓
Allowed?
   ↙       ↘
 YES       NO
  ↓         ↓
Continue   403/404
```

Where appropriate, database RLS provides an additional enforcement layer.

Application-level authorization must not be removed simply because RLS exists.

---

# 7. Request Validation

Pydantic schemas define the external API contract.

Validation should cover:

- required fields
- types
- ranges
- string lengths
- enum values
- date/time formats
- pagination limits
- file metadata
- nested object structure
- mutually exclusive fields
- safe normalization

Do not assume client-side validation is sufficient.

Every request crossing the backend boundary must be validated server-side.

---

# 8. Service Layer

Application services coordinate use cases.

Examples:

```text
TaskService
GoalService
RoadmapService
ScheduleService
ProgressService
AIService
IntegrationService
```

A service may:

- authorize a use case
- coordinate multiple repositories
- invoke domain rules
- open/coordinate a transaction
- invoke integrations
- enqueue background work
- write audit events
- return a domain/application result

Services should not become giant "god classes."

Keep use-case boundaries explicit.

---

# 9. Domain Layer

The domain layer contains business rules that must remain independent from transport and provider-specific infrastructure.

Examples:

```text
Task deadline rules
Goal progression rules
Roadmap progression rules
Availability rules
Schedule constraints
Progress calculations
Rescheduling rules
```

The domain should not know about:

```text
FastAPI Request
HTTP Response
Flutter Widget
Supabase HTTP client
Google Calendar SDK
n8n workflow
```

---

# 10. Repository Layer

Repositories provide controlled persistence access.

Responsibilities:

- query construction
- persistence
- retrieval
- pagination
- filtering
- ordering
- mapping database records to application/domain structures
- transaction participation

Repositories must not contain product-wide orchestration.

Bad:

```text
TaskRepository
  → calls Google Calendar
  → sends notification
  → invokes LLM
```

Good:

```text
TaskService
  → TaskRepository
  → CalendarService
  → NotificationService
```

---

# 11. Transaction Boundary

Transactions should be placed around atomic business operations.

Example:

```text
Create task
   ↓
Validate
   ↓
Persist task
   ↓
Persist dependencies
   ↓
Persist required schedule state
   ↓
Commit
```

If a transaction fails:

```text
Rollback
```

Do not keep transactions open while waiting for slow external APIs.

Bad:

```text
BEGIN TRANSACTION
  ↓
Database operation
  ↓
Call Google Calendar
  ↓
Wait 10 seconds
  ↓
Call LLM
  ↓
COMMIT
```

Prefer:

```text
Database transaction
  ↓
Commit internal state
  ↓
External operation
  ↓
Persist integration result / retry state
```

where the business operation allows it.

---

# 12. Scheduler Boundary

The scheduler must remain isolated from HTTP transport.

Preferred:

```text
TaskService / ScheduleService
       ↓
PlanningContext
       ↓
Scheduler
       ↓
Schedule Result
       ↓
Schedule Validation
       ↓
Persistence
```

Not:

```text
FastAPI route
  ↓
500 lines of scheduling logic
```

---

# 13. PlanningContext

`PlanningContext` is a structured representation of the state required for planning.

Conceptually it may contain:

```text
Tasks
Goals
Roadmaps
Availability
Fixed commitments
Existing schedule
Deadlines
Dependencies
Weekly targets
Preferences
Progress
Historical estimates
```

The context builder should retrieve only the information needed for the scheduling operation.

Avoid unnecessary full-database loading.

---

# 14. Scheduler Internal Pipeline

The scheduler should follow the conceptual sequence:

```text
PlanningContext
      ↓
Hard Constraint Validation
      ↓
Task Prioritization
      ↓
Slot Suitability
      ↓
Allocation
      ↓
Schedule Validation
      ↓
Explanation
      ↓
Schedule Result
```

The exact algorithm may evolve from heuristic scheduling to OR-Tools or another deterministic optimization approach.

The architecture should keep the scheduler behind an internal interface so the algorithm can evolve without changing the API contract.

---

# 15. Hard vs Soft Constraints

The scheduler must distinguish:

## Hard constraints

Examples:

```text
Fixed class
Fixed meeting
Unavailable period
Sleep period
Deadline impossibility
Task dependency
Locked schedule block
```

These cannot simply be ignored to make the schedule look good.

## Soft preferences

Examples:

```text
Preferred study time
Preferred session length
Preferred task order
Preferred break pattern
Preferred location
```

These may be optimized when possible.

The scheduler must not treat a preference as an absolute constraint unless the domain explicitly defines it that way.

---

# 16. Dynamic Rescheduler

The rescheduler consumes actual execution data.

Typical flow:

```text
Task/session event
      ↓
Progress update
      ↓
Remaining effort recalculation
      ↓
Planning context refresh
      ↓
Affected schedule identification
      ↓
Constraint validation
      ↓
Scheduler
      ↓
New schedule
```

Examples of triggers:

```text
Missed session
Partial completion
Unexpected duration
New urgent task
Deadline change
Availability change
Fixed event addition
Task blocked
Dependency completed
```

The rescheduler should prefer selective recalculation when possible rather than blindly rebuilding all schedules.

---

# 17. AI Boundary

AI is accessed through `AIService` and provider adapters.

Conceptually:

```text
Application Input
      ↓
AIService
      ↓
Prompt / Input Builder
      ↓
Provider Adapter
      ↓
External AI
      ↓
Structured Output
      ↓
Pydantic Validation
      ↓
Domain Validation
      ↓
Application Action
```

AI output is untrusted.

The system must not assume that an LLM followed instructions simply because it returned JSON.

---

# 18. AI Provider Adapter

The application should avoid coupling business logic directly to a specific AI vendor.

Preferred:

```text
AIService
    ↓
AIProvider interface
    ↓
Provider Adapter
    ↓
Specific AI API
```

This makes it possible to change:

```text
provider
model
API version
vision service
speech service
```

without rewriting the domain.

---

# 19. File Processing Boundary

File processing must be isolated.

Example:

```text
FileProcessingService
      ↓
File Validation
      ↓
Private Storage
      ↓
Job
      ↓
OCR / Vision / Parser
      ↓
Structured Result
      ↓
Validation
      ↓
Domain Service
```

Never allow arbitrary uploaded file content to become trusted application data without validation.

---

# 20. Integration Adapter Pattern

External providers must be hidden behind adapters.

Example:

```text
CalendarService
      ↓
CalendarProvider interface
      ↓
GoogleCalendarAdapter
      ↓
Google Calendar API
```

Similarly:

```text
ActivityService
      ↓
GitHubProvider interface
      ↓
GitHubAdapter
```

The domain should consume normalized application-level objects.

---

# 21. Background Job Architecture

Long-running operations use:

```text
Service
  ↓
Job Dispatcher
  ↓
Queue / Worker
  ↓
Job Handler
  ↓
Service / Provider
```

A job should include enough information to execute safely.

Avoid placing entire mutable domain objects into jobs when a stable identifier is sufficient.

Prefer:

```text
job_id
entity_id
operation
request metadata
```

Then reload current state when appropriate.

---

# 22. Job Idempotency

External and asynchronous operations should be designed for safe retry.

A retried job must not accidentally:

```text
send duplicate notifications
create duplicate calendar events
duplicate database records
duplicate synchronization
```

Use appropriate:

- idempotency keys
- provider IDs
- unique constraints
- job status
- retry metadata

The exact implementation belongs to the relevant service.

---

# 23. Retry Policy

Do not retry every error.

Retry appropriate transient failures:

```text
timeout
temporary provider outage
429 / rate limit where policy permits
temporary network error
```

Do not blindly retry:

```text
invalid credentials
invalid user input
authorization failure
malformed request
permanent provider error
```

Retries require bounded attempts and backoff.

---

# 24. Database Access

The application should use a controlled database session lifecycle.

Conceptually:

```text
Request
 ↓
Session
 ↓
Repository operations
 ↓
Commit / Rollback
 ↓
Session close
```

Do not leak sessions.

Do not hold connections longer than necessary.

Use connection pooling appropriate to the deployment environment.

---

# 25. Query Efficiency

Repository implementations must avoid:

```text
N+1 queries
unbounded result sets
unnecessary joins
repeated identical queries
loading huge objects
selecting unused columns where optimization is justified
```

Use:

```text
pagination
indexes
appropriate eager/lazy loading
selective queries
bounded filters
```

based on actual access patterns.

---

# 26. API Response Construction

Response schemas should be explicit.

Do not return raw ORM objects blindly.

Conceptually:

```text
ORM Model
    ↓
Domain/Application Model
    ↓
Response Schema
    ↓
JSON
```

This prevents database implementation details from accidentally becoming API contracts.

---

# 27. Error Architecture

Use consistent application errors.

Conceptually:

```text
Domain / Service Error
       ↓
Application Error
       ↓
Global Exception Handler
       ↓
Standard Error Response
```

Typical categories:

```text
400 Invalid Request
401 Unauthenticated
403 Unauthorized
404 Not Found
409 Conflict
422 Validation Error
429 Rate Limited
500 Internal Error
502/503 External Dependency Failure
```

Exact API error codes are defined in `API_SPECIFICATION.md`.

---

# 28. Request IDs

Every backend request should have a traceable request ID.

Conceptually:

```text
Client
  ↓
request_id
  ↓
FastAPI
  ↓
Service
  ↓
Repository / Worker / Provider
```

The ID should be available in structured logs.

Do not expose internal sensitive tracing information unnecessarily.

---

# 29. Observability Hooks

Relevant layers should emit structured operational information:

```text
Router
Service
Scheduler
AI
Integration
Repository
Worker
```

Useful metadata includes:

```text
request_id
operation
duration
status
user-safe identifiers
provider
job_id
error category
```

Avoid logging:

```text
passwords
tokens
API keys
full private files
sensitive prompts
unnecessary personal data
```

---

# 30. Security Architecture

The backend must implement defense in depth.

```text
Authentication
      ↓
Authorization
      ↓
Input Validation
      ↓
Resource Ownership
      ↓
RLS / Database Enforcement
      ↓
Safe Persistence
```

Security-sensitive external inputs require additional validation.

---

# 31. IDOR / BOLA Prevention

Never implement:

```python
task = get_task(task_id)
return task
```

without verifying ownership/authorization.

Conceptually:

```text
Authenticated User
       ↓
Task ID
       ↓
Ownership / Permission Query
       ↓
Authorized?
```

The same rule applies to:

- goals
- roadmaps
- resources
- schedule blocks
- files
- integrations
- notifications
- AI interactions
- audit records

---

# 32. SQL Injection Prevention

Use parameterized ORM/query mechanisms.

Never construct SQL using untrusted string concatenation.

Avoid:

```python
f"SELECT * FROM tasks WHERE title = '{user_input}'"
```

Use parameterized query construction.

---

# 33. File Upload Security

Validate:

```text
size
MIME type
extension
file signature where appropriate
ownership
storage path
processing limits
```

Protect against:

```text
oversized uploads
path traversal
malicious files
unexpected formats
resource exhaustion
```

Uploaded files must not be executed.

---

# 34. SSRF Protection

Any backend capability that fetches a user-supplied URL must consider SSRF.

Do not allow arbitrary backend access to:

```text
localhost
internal services
private network ranges
metadata endpoints
protected infrastructure
```

Use URL validation and controlled allowlists where appropriate.

---

# 35. AI Security

AI-specific threats include:

```text
prompt injection
malicious uploaded documents
untrusted web content
data leakage
tool abuse
instruction hijacking
oversized prompts
malicious structured output
```

The AI layer must therefore:

```text
limit context
validate output
enforce permissions outside the model
avoid granting arbitrary tool authority
```

The model is never the final authorization layer.

---

# 36. External Provider Security

Provider credentials must be:

```text
server-side
encrypted/protected
environment-specific
never committed
never returned to Flutter
```

OAuth refresh tokens require secure handling.

Provider scopes should use least privilege.

---

# 37. Service Boundaries

The following boundaries should remain explicit:

```text
TaskService
    ≠
Scheduler

Scheduler
    ≠
AIService

AIService
    ≠
GoogleCalendarAdapter

Repository
    ≠
NotificationProvider

Router
    ≠
Business Logic
```

A service may orchestrate another service when the use case requires it, but responsibilities must remain clear.

---

# 38. Example: Create Task

High-level request:

```text
Flutter
  ↓
POST /tasks
  ↓
Router
  ↓
Auth
  ↓
Authorization
  ↓
Pydantic validation
  ↓
TaskService
  ↓
Task domain validation
  ↓
TaskRepository
  ↓
PostgreSQL
  ↓
Task response schema
  ↓
Flutter
```

If automatic scheduling is part of the requested operation:

```text
TaskService
  ↓
Scheduler / scheduling job
```

depending on the feature contract.

---

# 39. Example: Generate Schedule

```text
Flutter
  ↓
Schedule API
  ↓
Auth / Authorization
  ↓
ScheduleService
  ↓
PlanningContextBuilder
  ↓
HardConstraintValidator
  ↓
TaskScorer
  ↓
SlotScorer
  ↓
Allocator
  ↓
ScheduleValidator
  ↓
ScheduleRepository
  ↓
PostgreSQL
  ↓
Schedule response
  ↓
Flutter
```

---

# 40. Example: Dynamic Rescheduling

```text
Task completion / missed session
       ↓
ProgressService
       ↓
ProgressRepository
       ↓
ReschedulingService
       ↓
PlanningContext refresh
       ↓
Affected schedule analysis
       ↓
Scheduler
       ↓
Validation
       ↓
Schedule persistence
       ↓
Notification
       ↓
Flutter
```

---

# 41. Example: Voice Input

```text
Flutter
  ↓
Voice upload / transcript request
  ↓
Authentication
  ↓
AIService
  ↓
Speech provider
  ↓
Transcript
  ↓
Structured extraction
  ↓
Schema validation
  ↓
Domain validation
  ↓
User confirmation
  ↓
Application Service
  ↓
Database
```

---

# 42. Example: Timetable Import

```text
Flutter
  ↓
File upload
  ↓
Authorization
  ↓
File validation
  ↓
Private Storage
  ↓
Background Job
  ↓
Vision/OCR
  ↓
Structured Events
  ↓
Schema validation
  ↓
Conflict detection
  ↓
User confirmation
  ↓
CalendarService
  ↓
PostgreSQL
```

---

# 43. Example: Google Calendar Sync

```text
User
 ↓
Connect Google Calendar
 ↓
OAuth
 ↓
IntegrationService
 ↓
Token management
 ↓
GoogleCalendarAdapter
 ↓
Google API
 ↓
Normalized events
 ↓
Validation
 ↓
CalendarService
 ↓
PostgreSQL
```

Never store raw provider response objects as the only representation of application state.

---

# 44. Example: GitHub Activity

```text
Scheduled job
 ↓
GitHubAdapter
 ↓
GitHub API
 ↓
Activity normalization
 ↓
Validation
 ↓
Progress/Activity Service
 ↓
PostgreSQL
```

GitHub activity should remain an evidence signal rather than automatically marking arbitrary tasks complete.

---

# 45. Example: AI Roadmap Extraction

```text
User input
 ↓
AIService
 ↓
Provider Adapter
 ↓
LLM
 ↓
Structured roadmap JSON
 ↓
Pydantic validation
 ↓
Domain validation
 ↓
User review
 ↓
RoadmapService
 ↓
RoadmapRepository
 ↓
PostgreSQL
```

No direct:

```text
LLM → RoadmapRepository
```

path is permitted.

---

# 46. API-to-Service Mapping

Conceptually:

```text
/api/v1/auth/*
        ↓
Auth boundary

/api/v1/profile/*
        ↓
ProfileService

/api/v1/goals/*
        ↓
GoalService

/api/v1/roadmaps/*
        ↓
RoadmapService

/api/v1/resources/*
        ↓
ResourceService

/api/v1/tasks/*
        ↓
TaskService

/api/v1/availability/*
        ↓
AvailabilityService

/api/v1/calendar/*
        ↓
CalendarService

/api/v1/schedule/*
        ↓
ScheduleService / Scheduler

/api/v1/progress/*
        ↓
ProgressService

/api/v1/notifications/*
        ↓
NotificationService

/api/v1/ai/*
        ↓
AIService

/api/v1/integrations/*
        ↓
IntegrationService
```

The detailed endpoint list remains in `API_SPECIFICATION.md`.

---

# 47. Database Boundary

The backend should treat PostgreSQL as a controlled infrastructure dependency.

Do not let:

```text
Router
Flutter
AI Provider
n8n
External API
```

directly manipulate core PostgreSQL state.

Preferred:

```text
Application Service
       ↓
Repository
       ↓
PostgreSQL
```

There may be controlled administrative/migration paths, but they are separate from normal product request flow.

---

# 48. Supabase RLS

RLS provides database-level defense in depth.

Conceptually:

```text
Authenticated Identity
       ↓
PostgreSQL
       ↓
RLS Policy
       ↓
Owned Rows Only
```

Application authorization remains necessary.

RLS policies must eventually be documented and tested alongside the physical database schema.

---

# 49. Concurrency

The backend must assume multiple operations can happen close together.

Examples:

```text
Two devices update the same task
Scheduler runs while availability changes
Calendar sync runs while user edits a schedule
Two workers process the same job
```

Use appropriate:

```text
transactions
unique constraints
optimistic concurrency where needed
idempotency
row-level locking where justified
version fields where justified
```

Do not add locks without understanding the contention pattern.

---

# 50. Scheduler Concurrency

Schedule generation must consider concurrent changes.

Example:

```text
Scheduler reads planning context
        ↓
User changes availability
        ↓
Scheduler attempts persistence
```

The final design must ensure stale schedule decisions do not silently overwrite newer critical state.

Possible mechanisms include:

```text
version checks
transaction boundaries
schedule generation IDs
optimistic concurrency
```

The exact mechanism will be finalized with the scheduler/database design.

---

# 51. Background Job Concurrency

Jobs must be safe under:

```text
retry
duplicate delivery
worker restart
network failure
provider timeout
```

A job should be designed so that repeating it does not corrupt state.

---

# 52. Dependency Injection

FastAPI dependencies should be used for cross-cutting request concerns such as:

```text
authenticated user
database session
authorization context
configuration
service construction
```

Avoid hiding major business logic inside dependency functions.

---

# 53. Configuration

Configuration should be environment-based.

Conceptually:

```text
Development
Test
Dev/Staging
Production
```

Sensitive values:

```text
DATABASE credentials
Supabase keys
AI provider keys
OAuth secrets
FCM credentials
```

must never be committed.

Flutter receives only public/client-safe configuration.

---

# 54. Health and Readiness

The backend should expose lightweight operational checks.

Conceptually:

```text
/health
```

answers:

> Is the process alive?

```text
/ready
```

answers:

> Can the application serve normal traffic given its required dependencies?

Readiness checks must be carefully designed so a temporary optional provider failure does not unnecessarily make the entire application unavailable.

---

# 55. Keep-Alive Principle

Do not create fake application/database records simply to make a hosted service appear active.

If periodic operational activity is required:

```text
External scheduler / monitor
       ↓
Lightweight health/readiness request
```

Keep operational activity separate from product data.

---

# 56. Low-Level Dependency Graph

The core backend dependency direction is:

```mermaid
flowchart LR

    ROUTER["API Routers"]
    AUTH["Auth / Authorization"]
    SCHEMA["Pydantic Schemas"]
    SERVICE["Application Services"]
    DOMAIN["Domain Rules"]
    SCHED["Scheduler"]
    AI["AI Orchestration"]
    REPO["Repositories"]
    ADAPTER["Integration Adapters"]
    JOB["Background Jobs"]
    ORM["SQLAlchemy"]
    DB[("PostgreSQL")]
    STORAGE["Storage"]
    EXT["External Providers"]

    ROUTER --> AUTH
    AUTH --> SCHEMA
    SCHEMA --> SERVICE

    SERVICE --> DOMAIN
    SERVICE --> SCHED
    SERVICE --> AI
    SERVICE --> REPO
    SERVICE --> ADAPTER
    SERVICE --> JOB

    DOMAIN --> REPO
    SCHED --> REPO
    AI --> ADAPTER

    REPO --> ORM
    ORM --> DB

    SERVICE --> STORAGE

    ADAPTER --> EXT
    JOB --> SERVICE
```

The important direction is:

```text
Transport
   ↓
Application
   ↓
Domain
   ↓
Infrastructure
```

not the reverse.

---

# 57. What Belongs Where

| Responsibility | Correct Layer |
|---|---|
| HTTP route | Router |
| Authentication | Auth dependency/service |
| Authorization | Authorization layer + domain/resource checks |
| Request validation | Pydantic/API schema |
| Business use case | Application service |
| Business invariant | Domain |
| Database query | Repository |
| SQLAlchemy session | Infrastructure |
| Schedule calculation | Scheduler |
| Rescheduling | Rescheduler |
| AI provider call | AI adapter |
| AI output validation | AI/domain validation |
| Google API call | Google adapter |
| GitHub API call | GitHub adapter |
| File storage | File/storage infrastructure |
| Long-running work | Background job |
| Notification delivery | Notification provider |
| Persistent product state | PostgreSQL |
| Temporary cache | Redis where justified |
| UI | Flutter |

---

# 58. Anti-Patterns

The following patterns should trigger code review.

## Fat Router

```text
Router
  ↓
100+ lines business logic
```

Avoid.

## God Service

```text
UniversalService
  ↓
Everything
```

Avoid.

## Repository With Business Logic

```text
Repository
  ↓
Scheduler
  ↓
Google Calendar
  ↓
Notifications
```

Avoid.

## AI as Authority

```text
LLM
  ↓
Database
```

Avoid.

## Client as Authority

```text
Flutter
  ↓
Direct database mutation
```

Avoid.

## Integration Leakage

```text
TaskService
  ↓
Google SDK
```

Prefer an integration abstraction.

## n8n as Domain

```text
n8n
  ↓
Core business logic
```

Avoid.

## Permanent Redis State

```text
Redis
  ↓
Only copy of task state
```

Avoid.

---

# 59. Testing Boundaries

Each layer should have appropriate tests.

## Router

- request validation
- authentication
- authorization
- response contract

## Service

- use-case behavior
- transaction behavior
- domain orchestration

## Domain

- pure business rules
- edge cases
- invariants

## Repository

- queries
- filtering
- pagination
- ownership

## Scheduler

- constraints
- prioritization
- allocation
- impossible cases
- determinism

## AI

- structured outputs
- invalid outputs
- prompt-injection scenarios
- provider failure

## Integrations

- provider responses
- timeouts
- retries
- idempotency

## Workers

- execution
- retry
- duplicate jobs
- failure recovery

---

# 60. Performance Boundaries

Measure:

```text
API latency
DB query latency
Scheduler execution time
AI provider latency
External provider latency
Worker duration
Payload size
Memory
CPU
```

The architecture should make these measurable independently.

---

# 61. Security Boundaries

At minimum:

```text
HTTP boundary
Authentication boundary
Authorization boundary
File boundary
AI boundary
External integration boundary
Database boundary
Worker boundary
```

Each boundary should validate inputs and enforce least privilege.

---

# 62. Production Readiness Gate

Before a backend module is considered complete:

```text
✓ Requirements understood
✓ API contract defined
✓ Authentication implemented
✓ Authorization implemented
✓ Validation implemented
✓ Business rules isolated
✓ Repository queries reviewed
✓ Transactions reviewed
✓ Concurrency reviewed
✓ External calls have timeouts
✓ Retry policy reviewed
✓ Idempotency reviewed where needed
✓ Security review complete
✓ Tests complete
✓ Performance reviewed
✓ Observability added
✓ Error handling verified
✓ No secret leakage
✓ No unnecessary dependency
✓ No duplicated logic
✓ Architecture consistency checked
```

---

# 63. Agent Operating Rules

An AI coding agent implementing backend functionality must:

1. Read the relevant architecture documents.
2. Identify the correct layer before editing.
3. Search existing code before creating new classes/functions.
4. Reuse existing services/repositories/components where appropriate.
5. Keep routers thin.
6. Keep business rules out of routers.
7. Keep database queries out of routers.
8. Keep provider SDK calls behind adapters.
9. Keep AI behind an application/provider boundary.
10. Treat AI output as untrusted.
11. Validate all external input.
12. Verify authorization for every protected resource.
13. Consider concurrency.
14. Consider idempotency for retryable operations.
15. Use transactions only where required.
16. Avoid long transactions around external APIs.
17. Add tests before declaring completion.
18. Inspect the final diff.
19. Update `context.md`.
20. Follow `feature/* → test → dev → main`.

---

# 64. Relationship to Future Architecture Documents

This document is the detailed backend foundation for:

```text
A04 Flutter Architecture
A05 Backend Module Architecture
A06 Modular Monolith Boundaries
A07 Request/Data Flow
A08 Async/Background Job Architecture
```

It also provides the structural foundation for:

```text
Database ERDs
Backend UML
Sequence diagrams
Scheduler diagrams
AI diagrams
Security diagrams
DevOps diagrams
```

Future documents must refine these boundaries rather than contradict them.

---

# 65. Final Backend Model

```text
                         FLUTTER
                            │
                            ▼
                    ┌───────────────┐
                    │ FASTAPI ROUTER│
                    └───────┬───────┘
                            │
                    AUTH + AUTHORIZATION
                            │
                    REQUEST VALIDATION
                            │
                            ▼
                    ┌───────────────┐
                    │ APPLICATION   │
                    │   SERVICES    │
                    └───────┬───────┘
                            │
              ┌─────────────┼──────────────┐
              ▼             ▼              ▼
          DOMAIN       SCHEDULER          AI
              │             │              │
              └─────────────┼──────────────┘
                            │
                 ┌──────────┴──────────┐
                 ▼                     ▼
           REPOSITORIES          ADAPTERS
                 │                     │
                 ▼                     ▼
           PostgreSQL             Providers
                 │
                 ▼
              Storage
```

---

# 66. Final Engineering Principle

> **Every backend responsibility must have one clear home. HTTP concerns belong at the edge, business orchestration belongs in services, invariants belong in the domain, persistence belongs in repositories, schedule decisions belong in the scheduler, provider-specific behavior belongs in adapters, expensive work belongs in workers, and PostgreSQL remains the persistent source of truth.**

The backend should be easy for an engineer—or an AI agent—to navigate because the architecture makes it obvious **where new code belongs before code is written**.

---

# 67. Definition of Done

A backend implementation is architecturally acceptable when an agent can answer:

```text
Where does this request enter?
Who authenticates it?
Who authorizes it?
Where is it validated?
Which service owns the use case?
Which domain rule applies?
Which repository owns persistence?
Which adapter owns external communication?
Should this be synchronous or asynchronous?
What transaction is required?
What happens if the provider fails?
Can the operation be retried safely?
How is ownership enforced?
How is the operation tested?
How is it observed?
```

If those answers are unclear, the implementation is not ready to be considered production-grade.

---

# 68. North-Star Backend Flow

```text
REQUEST
   ↓
AUTHENTICATE
   ↓
AUTHORIZE
   ↓
VALIDATE
   ↓
APPLICATION SERVICE
   ↓
DOMAIN RULES
   ↓
┌───────────────┬────────────────┐
│               │                │
▼               ▼                ▼
REPOSITORY    SCHEDULER       AI / ADAPTER
│               │                │
▼               ▼                ▼
DATABASE      SCHEDULE       PROVIDER
│               │                │
└───────────────┴────────────────┘
                ↓
          VALIDATE RESULT
                ↓
             PERSIST
                ↓
           OBSERVE/AUDIT
                ↓
            RESPONSE
```

This is the backend architecture that subsequent diagrams and implementation must refine, not contradict.
