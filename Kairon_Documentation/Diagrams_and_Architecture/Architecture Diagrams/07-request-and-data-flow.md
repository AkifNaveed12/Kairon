# 07 — Request and Data Flow Architecture

## Adaptive Personal Planning System

**Document type:** Architecture — Request Lifecycle, Data Flow, State Flow  
**Diagram ID:** A07  
**Status:** Baseline request/data-flow specification  
**Depends on:** `01-system-context.md`, `02-high-level-system-architecture.md`, `03-low-level-backend-architecture.md`, `04-flutter-architecture.md`, `05-backend-module-architecture.md`, `06-modular-monolith-boundaries.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`  
**Purpose:** Define how requests, data, authentication, validation, business logic, database operations, external providers, background jobs, AI, scheduling, errors, caching, and responses move through the system.

---

# 1. Purpose

This document defines the complete lifecycle of information through the system.

The central flow is:

```text
USER
 ↓
FLUTTER
 ↓
HTTPS
 ↓
FASTAPI
 ↓
AUTHENTICATION
 ↓
AUTHORIZATION
 ↓
VALIDATION
 ↓
CORRECT MODULE
 ↓
SERVICE
 ↓
DOMAIN
 ↓
REPOSITORY / ADAPTER
 ↓
POSTGRESQL / EXTERNAL PROVIDER
 ↓
VALIDATED RESULT
 ↓
FLUTTER STATE
 ↓
UI
```

For asynchronous work:

```text
REQUEST
 ↓
VALIDATE
 ↓
CREATE JOB
 ↓
WORKER
 ↓
MODULE
 ↓
RESULT
 ↓
PERSIST / NOTIFY
 ↓
FLUTTER
```

For planning:

```text
CHANGE
 ↓
PLANNING CONTEXT
 ↓
SCHEDULER
 ↓
VALIDATE
 ↓
PERSIST
 ↓
DISPLAY
```

For AI:

```text
USER INTENT
 ↓
MINIMAL CONTEXT
 ↓
AI
 ↓
STRUCTURED OUTPUT
 ↓
VALIDATION
 ↓
PROPOSAL
 ↓
CONFIRMATION
 ↓
DOMAIN SERVICE
 ↓
PERSIST
```

---

# 2. Request/Data Flow Principles

The following rules are architectural invariants:

```text
1. Flutter communicates through the API boundary.
2. Every protected request carries authenticated identity.
3. Authentication is not authorization.
4. Authorization happens before sensitive business operations.
5. Request schemas validate structure.
6. Domain rules validate business semantics.
7. Services own business orchestration.
8. Repositories own database access.
9. External providers are accessed through adapters.
10. PostgreSQL is authoritative for product state.
11. Scheduler owns schedule decisions.
12. AI is assistance/extraction, not authoritative state.
13. Slow work is asynchronous where appropriate.
14. Errors are normalized before reaching Flutter.
15. Client state reflects server authority.
16. Cache is never silently treated as authoritative mutable state.
17. External failures are isolated.
18. Transactions are short and intentional.
19. Sensitive data is minimized at every boundary.
20. Every important flow is observable and testable.
```

---

# 3. End-to-End System Flow

```mermaid
flowchart LR

    USER["User"]

    FLUTTER["Flutter Client"]

    HTTPS["HTTPS"]

    API["FastAPI API"]

    AUTH["Authentication"]

    AUTHZ["Authorization"]

    VALIDATE["Request Validation"]

    SERVICE["Application Service"]

    DOMAIN["Domain Logic"]

    REPO["Repository"]

    DB[("Supabase PostgreSQL")]

    RESPONSE["Response Mapping"]

    STATE["Flutter State"]

    UI["UI"]

    USER --> FLUTTER
    FLUTTER --> HTTPS
    HTTPS --> API
    API --> AUTH
    AUTH --> AUTHZ
    AUTHZ --> VALIDATE
    VALIDATE --> SERVICE
    SERVICE --> DOMAIN
    DOMAIN --> REPO
    REPO --> DB
    DB --> REPO
    REPO --> DOMAIN
    DOMAIN --> SERVICE
    SERVICE --> RESPONSE
    RESPONSE --> API
    API --> HTTPS
    HTTPS --> FLUTTER
    FLUTTER --> STATE
    STATE --> UI
    UI --> USER
```

---

# 4. Request Lifecycle

Every normal API request should conceptually follow:

```text
1. Client action
2. Request construction
3. HTTPS transport
4. Authentication
5. Request ID / context
6. Authorization
7. Rate limiting where applicable
8. Schema validation
9. Application service
10. Domain validation
11. Repository/provider operation
12. Transaction where required
13. Result mapping
14. Audit/observability
15. HTTP response
16. Client state update
17. UI rendering
```

---

# 5. Request Entry Point

Flutter initiates an operation.

Example:

```text
User taps "Complete Task"
```

Flutter should:

```text
create request
attach authenticated session
send request
show submitting state
handle result
```

It should not decide the final business state independently.

---

# 6. HTTP Transport

All production API traffic uses:

```text
HTTPS
```

The client must not communicate with:

```text
PostgreSQL
Supabase database directly
internal worker endpoints
provider APIs requiring private credentials
```

unless an explicitly documented public/client-safe integration exists.

---

# 7. Request Context

The backend should establish request context containing appropriate metadata such as:

```text
request_id
authenticated_user_id
route
HTTP method
timestamp
client metadata where safe
```

Request context supports:

```text
logging
debugging
audit
tracing
support
```

Do not place secrets inside request context.

---

# 8. Request ID Flow

```mermaid
sequenceDiagram

    participant Flutter
    participant API
    participant Service
    participant Repository
    participant DB

    Flutter->>API: HTTPS request + request context
    API->>Service: request_id + authenticated principal
    Service->>Repository: request_id context
    Repository->>DB: database operation
    DB-->>Repository: result
    Repository-->>Service: result
    Service-->>API: business result
    API-->>Flutter: response + request_id
```

A request ID allows failures to be correlated across logs.

---

# 9. Authentication Flow

Authentication establishes:

```text
Who is the caller?
```

It does not establish:

```text
What may the caller do?
```

The backend must still authorize the requested operation.

---

# 10. Authentication Sequence

```mermaid
sequenceDiagram

    actor User
    participant Flutter
    participant SupabaseAuth as Supabase Auth
    participant FastAPI

    User->>Flutter: Sign in
    Flutter->>SupabaseAuth: Authenticate
    SupabaseAuth-->>Flutter: Session
    Flutter->>FastAPI: API request + auth credential
    FastAPI->>SupabaseAuth: Validate identity/token as configured
    SupabaseAuth-->>FastAPI: Authenticated principal
    FastAPI-->>Flutter: Authorized response
```

The exact token-validation mechanism follows the authentication implementation and API contract.

---

# 11. Authorization Flow

```mermaid
flowchart TB

    REQUEST["Authenticated Request"]

    PRINCIPAL["Authenticated Principal"]

    RESOURCE["Requested Resource"]

    OWNERSHIP["Ownership / Permission Check"]

    BUSINESS["Business Authorization"]

    ALLOW["Allow"]

    DENY["Deny"]

    REQUEST --> PRINCIPAL
    PRINCIPAL --> RESOURCE
    RESOURCE --> OWNERSHIP
    OWNERSHIP --> BUSINESS

    BUSINESS -->|Allowed| ALLOW
    BUSINESS -->|Rejected| DENY
```

Authorization must fail closed.

---

# 12. Multi-Tenant Data Flow

Every user-owned resource should follow:

```text
Authenticated Principal
        ↓
User/Tenant Scope
        ↓
Repository Query
        ↓
Ownership Predicate
        ↓
RLS Defense in Depth
        ↓
Resource
```

Never rely only on a client-supplied user ID.

---

# 13. Standard CRUD Flow

For ordinary CRUD:

```mermaid
sequenceDiagram

    actor User
    participant Flutter
    participant API as FastAPI
    participant Auth as Auth/Authz
    participant Schema as Pydantic
    participant Service
    participant Repo as Repository
    participant DB as PostgreSQL

    User->>Flutter: User action
    Flutter->>API: HTTPS request
    API->>Auth: Authenticate + authorize
    Auth-->>API: Authorized principal
    API->>Schema: Validate request
    Schema-->>API: Validated data
    API->>Service: Application operation
    Service->>Repo: Data operation
    Repo->>DB: Query / mutation
    DB-->>Repo: Result
    Repo-->>Service: Data
    Service-->>API: Application result
    API-->>Flutter: Standard response
    Flutter-->>User: Updated UI
```

---

# 14. Create Flow

Example:

```text
POST /api/v1/tasks
```

Flow:

```text
Flutter
 ↓
API Router
 ↓
Authentication
 ↓
Authorization
 ↓
TaskCreateRequest
 ↓
TaskService.create_task()
 ↓
Task domain validation
 ↓
TaskRepository
 ↓
PostgreSQL
 ↓
Audit
 ↓
TaskResponse
 ↓
Flutter
```

---

# 15. Read Flow

Example:

```text
GET /api/v1/tasks
```

Flow:

```text
Flutter
 ↓
API
 ↓
Auth
 ↓
Authorization
 ↓
Query Validation
 ↓
TaskService
 ↓
TaskRepository
 ↓
PostgreSQL
 ↓
Pagination
 ↓
Response Schema
 ↓
Flutter
```

Reads should remain bounded and paginated where appropriate.

---

# 16. Update Flow

```text
Flutter
 ↓
PUT/PATCH
 ↓
Authentication
 ↓
Authorization
 ↓
Validation
 ↓
Service
 ↓
Current State Check
 ↓
Domain Rules
 ↓
Repository
 ↓
Transaction
 ↓
Persistence
 ↓
Side Effects
 ↓
Response
```

---

# 17. Delete Flow

Deletion requires explicit consideration of:

```text
ownership
dependencies
audit
foreign keys
soft vs hard deletion
downstream effects
```

Do not automatically delete related records without a defined cascade policy.

---

# 18. Mutation Flow

```mermaid
flowchart TB

    REQUEST["Mutation Request"]

    AUTH["Authenticate"]

    AUTHZ["Authorize"]

    VALIDATE["Schema Validation"]

    CURRENT["Load Current State"]

    RULES["Business Rules"]

    TX["Transaction"]

    MUTATE["Persist Mutation"]

    SIDE["Required Side Effects"]

    AUDIT["Audit"]

    COMMIT["Commit"]

    RESPONSE["Response"]

    REQUEST --> AUTH
    AUTH --> AUTHZ
    AUTHZ --> VALIDATE
    VALIDATE --> CURRENT
    CURRENT --> RULES
    RULES --> TX
    TX --> MUTATE
    MUTATE --> SIDE
    SIDE --> AUDIT
    AUDIT --> COMMIT
    COMMIT --> RESPONSE
```

If validation fails, the mutation must not partially persist.

---

# 19. Transaction Boundary

Transactions should contain only the work that must be atomic.

Preferred:

```text
BEGIN
 ↓
read required state
 ↓
validate
 ↓
mutate
 ↓
write required related state
 ↓
audit if part of transaction
 ↓
COMMIT
```

Avoid long-running external operations inside the transaction.

---

# 20. Transaction Failure

If a transaction fails:

```text
rollback
 ↓
log structured error
 ↓
return safe error
```

Do not return success if authoritative persistence failed.

---

# 21. Concurrency Flow

When two requests modify the same resource:

```mermaid
sequenceDiagram

    participant ClientA
    participant API
    participant DB
    participant ClientB

    ClientA->>API: Update resource
    ClientB->>API: Update same resource

    API->>DB: Read/version check
    API->>DB: Read/version check

    DB-->>API: Version N
    DB-->>API: Version N

    API->>DB: Update version N → N+1
    DB-->>API: Success

    API->>DB: Update version N → N+1
    DB-->>API: Conflict

    API-->>ClientA: Success
    API-->>ClientB: Conflict
```

The exact implementation may use:

```text
optimistic locking
row locks
conditional updates
idempotency
```

as appropriate.

---

# 22. Idempotent Request Flow

For operations requiring idempotency:

```mermaid
flowchart TB

    REQUEST["Request + Idempotency Key"]

    LOOKUP["Check Existing Operation"]

    EXISTS{"Already Processed?"}

    RETURN["Return Existing Result"]

    EXECUTE["Execute Operation"]

    STORE["Persist Result / Key"]

    RESPONSE["Response"]

    REQUEST --> LOOKUP
    LOOKUP --> EXISTS

    EXISTS -->|Yes| RETURN
    EXISTS -->|No| EXECUTE
    EXECUTE --> STORE
    STORE --> RESPONSE
    RETURN --> RESPONSE
```

This prevents retries from creating duplicate state.

---

# 23. Pagination Flow

```text
Flutter
 ↓
GET /tasks?page/cursor/limit
 ↓
API validation
 ↓
Repository bounded query
 ↓
PostgreSQL
 ↓
Paginated result
 ↓
Flutter list
 ↓
Next-page request
```

Never fetch an unbounded production collection by default.

---

# 24. Filtering Flow

Filters should be explicit.

Example:

```text
status
priority
goal_id
roadmap_id
deadline range
date range
```

Flow:

```text
Client Filter
 ↓
Validated Query
 ↓
Repository Query
 ↓
Indexed Database Query
```

Do not load the entire dataset and filter it in Flutter unless the dataset is deliberately small/local.

---

# 25. Sorting Flow

Sorting must be validated against allowed fields.

Never blindly interpolate a client-provided field into SQL.

Preferred:

```text
sort=deadline
```

maps to:

```text
known internal column
```

not:

```text
raw SQL string
```

---

# 26. Search Flow

Search should use an explicit search strategy.

Possible:

```text
indexed text search
PostgreSQL full-text search
provider search API
```

Avoid:

```text
SELECT *
```

followed by large in-memory filtering.

---

# 27. Dashboard Data Flow

```mermaid
sequenceDiagram

    participant Flutter
    participant API
    participant Dashboard
    participant Goals
    participant Tasks
    participant Roadmaps
    participant Progress
    participant Targets
    participant Schedule

    Flutter->>API: GET dashboard
    API->>Dashboard: Build dashboard

    Dashboard->>Goals: Query summary
    Dashboard->>Tasks: Query summary
    Dashboard->>Roadmaps: Query summary
    Dashboard->>Progress: Query summary
    Dashboard->>Targets: Query summary
    Dashboard->>Schedule: Query today's schedule

    Goals-->>Dashboard: Summary
    Tasks-->>Dashboard: Summary
    Roadmaps-->>Dashboard: Summary
    Progress-->>Dashboard: Summary
    Targets-->>Dashboard: Summary
    Schedule-->>Dashboard: Summary

    Dashboard-->>API: Dashboard response
    API-->>Flutter: Dashboard
```

The dashboard does not become the owner of those entities.

---

# 28. Task Completion Data Flow

```mermaid
sequenceDiagram

    actor User
    participant Flutter
    participant API
    participant Task as TaskService
    participant Progress as ProgressService
    participant Rescheduler
    participant Scheduler
    participant DB

    User->>Flutter: Complete task
    Flutter->>API: Complete request
    API->>Task: complete_task()
    Task->>DB: Validate/load task
    DB-->>Task: Task state
    Task->>Task: Validate transition
    Task->>DB: Update task
    Task->>Progress: Record completion
    Progress->>DB: Save progress
    Task->>Rescheduler: Evaluate impact
    Rescheduler->>Scheduler: Recalculate
    Scheduler-->>Rescheduler: Validated schedule
    Rescheduler->>DB: Persist affected schedule
    DB-->>Task: Transaction/result
    Task-->>API: Completion result
    API-->>Flutter: Updated task + schedule
    Flutter-->>User: Updated UI
```

For expensive recalculation, the rescheduling step may become asynchronous.

---

# 29. Partial Completion Flow

```text
User reports partial completion
 ↓
Task API
 ↓
Task Service
 ↓
Validate remaining effort
 ↓
Progress Service
 ↓
Update remaining effort
 ↓
Detect schedule impact
 ↓
Rescheduler
 ↓
Scheduler
 ↓
Persist validated schedule
 ↓
Return result
```

---

# 30. Missed Task Flow

```mermaid
flowchart TB

    MISSED["Task Missed"]

    DETECT["Miss Detection"]

    TASK["Task State"]

    PROGRESS["Progress Record"]

    IMPACT["Schedule Impact"]

    RESCHED["Rescheduler"]

    SCHED["Scheduler"]

    VALIDATE["Schedule Validator"]

    DB[("PostgreSQL")]

    MISSED --> DETECT
    DETECT --> TASK
    DETECT --> PROGRESS
    TASK --> IMPACT
    PROGRESS --> IMPACT
    IMPACT --> RESCHED
    RESCHED --> SCHED
    SCHED --> VALIDATE
    VALIDATE --> DB
```

---

# 31. Goal Creation Flow

```text
User
 ↓
Flutter
 ↓
Goal API
 ↓
Auth
 ↓
Validation
 ↓
Goal Service
 ↓
Goal Domain
 ↓
Goal Repository
 ↓
PostgreSQL
 ↓
Audit
 ↓
Response
```

If AI assistance was used:

```text
AI Proposal
 ↓
User Confirmation
 ↓
Goal Service
```

---

# 32. Roadmap Creation Flow

```mermaid
flowchart LR

    USER["User"]

    FLUTTER["Flutter"]

    AI["Optional AI"]

    VALIDATE["Validation"]

    ROADMAP["Roadmap Service"]

    GOAL["Goal Service"]

    DB[("PostgreSQL")]

    USER --> FLUTTER
    FLUTTER --> AI
    AI -. proposal .-> FLUTTER
    FLUTTER --> VALIDATE
    VALIDATE --> ROADMAP
    ROADMAP --> GOAL
    ROADMAP --> DB
```

AI-generated roadmap content remains a proposal until validated and accepted.

---

# 33. AI Roadmap Extraction Flow

```mermaid
sequenceDiagram

    actor User
    participant Flutter
    participant API
    participant AIService
    participant Context
    participant Provider
    participant Validator
    participant Roadmap
    participant DB

    User->>Flutter: Request roadmap extraction
    Flutter->>API: AI request
    API->>AIService: Process request
    AIService->>Context: Build minimal context
    Context-->>AIService: Structured context
    AIService->>Provider: Prompt / structured request
    Provider-->>AIService: AI output
    AIService->>Validator: Validate schema + semantics
    Validator-->>AIService: Validated proposal
    AIService-->>API: Proposal
    API-->>Flutter: Preview proposal
    User->>Flutter: Confirm
    Flutter->>API: Confirm proposal
    API->>Roadmap: Create roadmap
    Roadmap->>DB: Persist
    DB-->>Roadmap: Saved
    Roadmap-->>API: Result
    API-->>Flutter: Created roadmap
```

---

# 34. AI Request Context Flow

AI context should be:

```text
requested
 ↓
minimal
 ↓
filtered
 ↓
authorized
 ↓
redacted
 ↓
structured
 ↓
provider
```

Never:

```text
send entire database to LLM
```

---

# 35. AI Failure Flow

```mermaid
flowchart TB

    REQUEST["AI Request"]

    PROVIDER["AI Provider"]

    TIMEOUT["Timeout / Failure"]

    RETRY["Bounded Retry"]

    FALLBACK["Graceful Fallback"]

    ERROR["Safe AI Error"]

    REQUEST --> PROVIDER
    PROVIDER --> TIMEOUT
    TIMEOUT --> RETRY
    RETRY --> PROVIDER
    RETRY --> FALLBACK
    FALLBACK --> ERROR
```

The system should not indefinitely retry AI requests.

---

# 36. AI Invalid Output Flow

```text
AI Provider
 ↓
Output
 ↓
Schema Parsing
 ↓
Invalid
 ↓
Bounded repair/retry if appropriate
 ↓
Still invalid
 ↓
AIValidationError
 ↓
Safe response
```

Never persist structurally invalid AI output as authoritative state.

---

# 37. Timetable Import Flow

```mermaid
sequenceDiagram

    actor User
    participant Flutter
    participant API
    participant Files
    participant Jobs
    participant Import
    participant Vision
    participant Validator
    participant Calendar
    participant DB

    User->>Flutter: Upload timetable
    Flutter->>API: File upload
    API->>Files: Validate + store
    Files-->>API: File reference
    API->>Jobs: Enqueue extraction
    API-->>Flutter: Processing state

    Jobs->>Import: Process timetable
    Import->>Vision: OCR / vision extraction
    Vision-->>Import: Candidate events
    Import->>Validator: Validate candidates
    Validator-->>Import: Preview result
    Import-->>Jobs: Persist preview/result
    Jobs-->>Flutter: Processing complete

    User->>Flutter: Confirm timetable
    Flutter->>API: Confirmation
    API->>Calendar: Create/update events
    Calendar->>DB: Persist
    DB-->>Calendar: Success
    Calendar-->>API: Result
    API-->>Flutter: Timetable confirmed
```

---

# 38. File Upload Flow

```mermaid
flowchart TB

    CLIENT["Flutter"]

    UPLOAD["Upload Endpoint"]

    AUTH["Auth + Authorization"]

    LIMIT["Size / MIME / Extension Validation"]

    STORAGE["Private Object Storage"]

    METADATA["File Metadata"]

    JOB["Processing Job"]

    RESULT["Processing Result"]

    CLIENT --> UPLOAD
    UPLOAD --> AUTH
    AUTH --> LIMIT
    LIMIT --> STORAGE
    STORAGE --> METADATA
    METADATA --> JOB
    JOB --> RESULT
```

---

# 39. File Download Flow

```text
Flutter
 ↓
File metadata/request
 ↓
Authorization
 ↓
Generate signed/authorized access
 ↓
Private storage
 ↓
File response/access
```

Do not expose private bucket credentials.

---

# 40. Google Calendar Sync Flow

```mermaid
sequenceDiagram

    participant Job
    participant Integration as Integration Service
    participant Google as Google Calendar
    participant Calendar as Calendar Service
    participant DB

    Job->>Integration: Start calendar sync
    Integration->>Google: Fetch changes
    Google-->>Integration: External events
    Integration->>Integration: Normalize events
    Integration->>Calendar: Upsert normalized events
    Calendar->>DB: Persist internal events
    DB-->>Calendar: Saved
    Calendar-->>Integration: Result
    Integration-->>Job: Sync complete
```

---

# 41. GitHub Activity Flow

```text
Background Job
 ↓
GitHub Adapter
 ↓
Fetch activity
 ↓
Normalize
 ↓
Activity Record
 ↓
PostgreSQL
 ↓
Progress/analytics consumers
```

GitHub activity remains evidence.

It does not automatically prove learning completion.

---

# 42. Notification Flow

```mermaid
flowchart TB

    EVENT["Business Event"]

    NOTIFY["Notification Service"]

    PREF["Notification Preferences"]

    RECORD["Notification Record"]

    JOB["Notification Job"]

    FCM["FCM"]

    CLIENT["Flutter"]

    EVENT --> NOTIFY
    NOTIFY --> PREF
    PREF --> RECORD
    RECORD --> JOB
    JOB --> FCM
    FCM --> CLIENT
```

---

# 43. Notification Failure

If push delivery fails:

```text
notification intent
 ↓
persisted notification
 ↓
delivery attempt
 ↓
failure
 ↓
retry if appropriate
 ↓
final delivery state
```

Do not lose the notification intent merely because FCM is temporarily unavailable.

---

# 44. Schedule Generation Flow

```mermaid
sequenceDiagram

    actor User
    participant Flutter
    participant API
    participant SchedulerService
    participant ContextBuilder
    participant Scheduler
    participant Validator
    participant DB

    User->>Flutter: Generate / recalculate schedule
    Flutter->>API: Schedule request
    API->>SchedulerService: Request planning
    SchedulerService->>ContextBuilder: Build context
    ContextBuilder->>DB: Read current planning state
    DB-->>ContextBuilder: Planning data
    ContextBuilder-->>SchedulerService: PlanningContext
    SchedulerService->>Scheduler: Generate schedule
    Scheduler-->>SchedulerService: Candidate schedule
    SchedulerService->>Validator: Validate constraints
    Validator-->>SchedulerService: Validated schedule
    SchedulerService->>DB: Persist schedule
    DB-->>SchedulerService: Saved
    SchedulerService-->>API: Schedule result
    API-->>Flutter: Schedule
```

---

# 45. Scheduler Conflict Flow

```mermaid
flowchart TB

    REQUEST["Planning Request"]

    CONTEXT["Planning Context"]

    GENERATE["Generate Candidate Schedule"]

    VALIDATE["Validate"]

    CONFLICT{"Valid?"}

    RETRY["Recalculate / Adjust"]

    PARTIAL["Return Partial Plan + Explanation"]

    PERSIST["Persist"]

    REQUEST --> CONTEXT
    CONTEXT --> GENERATE
    GENERATE --> VALIDATE
    VALIDATE --> CONFLICT

    CONFLICT -->|Yes| PERSIST
    CONFLICT -->|No, recoverable| RETRY
    RETRY --> VALIDATE
    CONFLICT -->|No valid solution| PARTIAL
```

The scheduler must not silently violate hard constraints.

---

# 46. Dynamic Rescheduling Trigger Flow

```text
State Change
 ↓
Detect Planning Impact
 ↓
Identify Affected Time/Tasks
 ↓
Build Current Planning Context
 ↓
Run Scheduler
 ↓
Validate
 ↓
Persist
 ↓
Notify / Explain
```

---

# 47. Schedule Lock / Manual Override

If manual schedule locking exists:

```text
User locks block
 ↓
Schedule Service
 ↓
Persist lock
 ↓
Rescheduler sees locked block
 ↓
Scheduler treats it as constraint
```

The scheduler must not silently overwrite explicit user control.

---

# 48. User Preference Flow

```text
Flutter
 ↓
Profile API
 ↓
Profile Service
 ↓
Profile Repository
 ↓
PostgreSQL
 ↓
Future planning context
 ↓
Scheduler
```

Preferences influence planning according to their defined hard/soft semantics.

---

# 49. Calendar + Schedule Combined Flow

```mermaid
flowchart TB

    CAL["Calendar Events"]

    AVAIL["Availability"]

    TASKS["Tasks"]

    GOALS["Goals"]

    TARGETS["Weekly Targets"]

    CONTEXT["Planning Context"]

    SCHED["Scheduler"]

    BLOCKS["Schedule Blocks"]

    CAL --> CONTEXT
    AVAIL --> CONTEXT
    TASKS --> CONTEXT
    GOALS --> CONTEXT
    TARGETS --> CONTEXT

    CONTEXT --> SCHED
    SCHED --> BLOCKS
```

---

# 50. Progress Data Flow

```mermaid
flowchart LR

    USER["User Activity"]

    TASK["Task Service"]

    PROGRESS["Progress Service"]

    DB[("PostgreSQL")]

    DASH["Dashboard"]

    RESCHED["Rescheduler"]

    USER --> TASK
    TASK --> PROGRESS
    PROGRESS --> DB
    DB --> DASH
    DB --> RESCHED
```

---

# 51. Progress Must Represent Observation

Progress should primarily record:

```text
what happened
when it happened
how much was completed
what effort was observed
```

It should not invent:

```text
user intention
future schedule
AI assumptions
```

---

# 52. Resource Data Flow

```text
Resource Discovery
 ↓
Provider Adapter
 ↓
Normalized Resource
 ↓
Resource Service
 ↓
Resource Repository
 ↓
PostgreSQL
 ↓
Flutter
```

Resource metadata should remain independent from provider-specific SDK objects.

---

# 53. Roadmap → Task Flow

```mermaid
flowchart TB

    GOAL["Goal"]

    ROADMAP["Roadmap"]

    ITEM["Roadmap Item"]

    TASK["Task"]

    SCHED["Scheduler"]

    GOAL --> ROADMAP
    ROADMAP --> ITEM
    ITEM --> TASK
    TASK --> SCHED
```

The scheduler consumes tasks, not raw roadmap HTML/text.

---

# 54. Goal → Roadmap → Task Data Model Flow

```text
Goal
 ↓
Roadmap
 ↓
Roadmap Item
 ↓
Task
 ↓
Progress
 ↓
Scheduling
```

Each transition should be explicit.

---

# 55. Weekly Target Flow

```mermaid
flowchart LR

    TARGET["Weekly Target"]

    PROGRESS["Progress"]

    SCHED["Scheduler"]

    DASH["Dashboard"]

    TARGET --> SCHED
    PROGRESS --> TARGET
    TARGET --> DASH
```

Weekly targets influence planning but do not directly become arbitrary schedule blocks.

---

# 56. API Response Flow

The backend response pipeline is:

```text
Domain Result
 ↓
Application Result
 ↓
Response Schema
 ↓
Serialization
 ↓
HTTP Response
 ↓
Flutter DTO
 ↓
UI Model
 ↓
State
 ↓
UI
```

Do not expose ORM models directly as API contracts.

---

# 57. Response Mapping

Responses should intentionally select fields.

Avoid returning:

```text
internal database fields
private metadata
internal provider tokens
security information
```

unless explicitly required.

---

# 58. Standard Success Response

Follow the response conventions in `API_SPECIFICATION.md`.

Conceptually:

```json
{
  "data": {},
  "meta": {}
}
```

Exact schemas are defined by the API specification.

---

# 59. Standard Error Flow

```mermaid
flowchart LR

    ERROR["Internal Error"]

    CLASSIFY["Classify"]

    SAFE["Safe Error Mapping"]

    API["Standard API Error"]

    CLIENT["Flutter Error State"]

    ERROR --> CLASSIFY
    CLASSIFY --> SAFE
    SAFE --> API
    API --> CLIENT
```

Internal stack traces must not be returned to users.

---

# 60. Error Categories

The system should distinguish:

```text
validation
authentication
authorization
not found
conflict
rate limit
external provider
network
processing
internal
```

The exact API status mapping follows `API_SPECIFICATION.md`.

---

# 61. Domain Error Flow

```text
Domain Rule
 ↓
Domain Error
 ↓
Service
 ↓
Central Error Handler
 ↓
HTTP Status + Safe Error Code
 ↓
Flutter Error Model
 ↓
UI
```

This keeps domain code independent from HTTP.

---

# 62. Network Error Flow

```mermaid
flowchart TB

    CLIENT["Flutter"]

    REQUEST["API Request"]

    NETWORK["Network"]

    FAILURE["Network Failure"]

    MAPPER["Client Error Mapper"]

    UI["Retry / Offline UI"]

    CLIENT --> REQUEST
    REQUEST --> NETWORK
    NETWORK --> FAILURE
    FAILURE --> MAPPER
    MAPPER --> UI
```

The Flutter client should not expose raw socket exceptions.

---

# 63. Backend Dependency Failure

```text
FastAPI
 ↓
External Provider
 ↓
Timeout
 ↓
Adapter maps failure
 ↓
Service decides fallback
 ↓
Safe response / job retry
```

The error must remain contained.

---

# 64. Caching Data Flow

```mermaid
flowchart TB

    CLIENT["Flutter"]

    API["FastAPI"]

    CACHE["Optional Cache"]

    DB[("PostgreSQL")]

    CLIENT --> API
    API --> CACHE

    CACHE -->|Hit| API
    CACHE -->|Miss| DB
    DB --> CACHE
    CACHE --> API
    API --> CLIENT
```

Caching is optional and must not replace PostgreSQL as source of truth.

---

# 65. Cache Invalidation Flow

```text
Authoritative Mutation
 ↓
Database Commit
 ↓
Invalidate / update derived cache
 ↓
Future read
 ↓
Fresh result
```

If cache invalidation is unreliable, TTL/staleness behavior must be explicit.

---

# 66. Flutter Local Cache Flow

```mermaid
flowchart TB

    UI["Flutter UI"]

    STATE["Feature State"]

    REPO["Repository"]

    LOCAL["Local Cache"]

    API["API"]

    BACKEND["FastAPI"]

    UI --> STATE
    STATE --> REPO

    REPO --> LOCAL
    REPO --> API

    API --> BACKEND
    BACKEND --> API

    API --> REPO
    REPO --> LOCAL
    REPO --> STATE
    STATE --> UI
```

---

# 67. Offline Read Flow

```text
User
 ↓
Flutter
 ↓
Repository
 ↓
Local Cache
 ↓
Cached Data
 ↓
UI
```

If the data is stale:

```text
show stale state appropriately
+
attempt synchronization when possible
```

---

# 68. Offline Synchronization Flow

```mermaid
sequenceDiagram

    participant UI
    participant Repo as Repository
    participant Cache
    participant Sync as Sync Coordinator
    participant API
    participant Backend

    UI->>Repo: Request data
    Repo->>Cache: Read cached state
    Cache-->>Repo: Cached data
    Repo-->>UI: Render cached data

    Sync->>API: Refresh
    API->>Backend: Request
    Backend-->>API: Current state
    API-->>Sync: Data
    Sync->>Cache: Reconcile
    Cache-->>Repo: Updated state
    Repo-->>UI: Fresh state
```

---

# 69. Offline Mutation Flow

Offline mutation is only supported where explicitly designed.

```text
User action
 ↓
Local pending operation
 ↓
Sync queue
 ↓
Reconnect
 ↓
API
 ↓
Server validation
 ↓
Success / conflict
 ↓
Reconcile local state
```

---

# 70. Offline Conflict

If server state differs:

```text
Local mutation
+
Server state
 ↓
Conflict
 ↓
Defined conflict policy
 ↓
User feedback / automatic safe resolution
```

Do not silently overwrite authoritative server state.

---

# 71. Data Freshness

Every cache should have an intentional freshness model.

Possible:

```text
fresh
stale
unknown
```

Do not represent:

```text
cached
```

as:

```text
guaranteed current
```

without evidence.

---

# 72. Background Job Flow

```mermaid
sequenceDiagram

    participant API
    participant Dispatcher
    participant Queue
    participant Worker
    participant Service
    participant DB

    API->>Dispatcher: Create job
    Dispatcher->>DB: Persist job
    Dispatcher->>Queue: Enqueue
    API-->>Dispatcher: Accepted

    Queue->>Worker: Job
    Worker->>Service: Execute module capability
    Service->>DB: Persist result
    DB-->>Service: Success
    Service-->>Worker: Complete
    Worker->>DB: Update job status
```

The API should not wait for long-running jobs unnecessarily.

---

# 73. Job Status Flow

```text
Queued
 ↓
Running
 ↓
Succeeded
```

or:

```text
Queued
 ↓
Running
 ↓
Retrying
 ↓
Running
 ↓
Failed
```

Cancellation may be added where supported.

---

# 74. Job Retry Flow

```mermaid
flowchart TB

    JOB["Job"]

    EXECUTE["Execute"]

    RESULT{"Result"}

    SUCCESS["Succeeded"]

    RETRYABLE["Retryable Failure"]

    RETRY["Backoff + Retry"]

    FINAL["Final Failure"]

    JOB --> EXECUTE
    EXECUTE --> RESULT

    RESULT -->|Success| SUCCESS
    RESULT -->|Retryable| RETRYABLE
    RESULT -->|Permanent| FINAL

    RETRYABLE --> RETRY
    RETRY --> EXECUTE
```

Retry counts must be bounded.

---

# 75. AI Background Job Flow

For expensive AI tasks:

```text
Flutter
 ↓
API
 ↓
Create AI Job
 ↓
Return processing status
 ↓
Worker
 ↓
AIService
 ↓
Provider
 ↓
Validate
 ↓
Persist result/proposal
 ↓
Notification/polling
 ↓
Flutter
```

---

# 76. Polling vs Push

For asynchronous results, the system may use:

```text
polling
push notification
realtime mechanism
```

depending on implementation.

The backend remains the source of truth for job status.

---

# 77. Integration Background Flow

```text
Scheduler/Job Trigger
 ↓
Integration Service
 ↓
Provider Adapter
 ↓
External API
 ↓
Normalize
 ↓
Owning Domain Module
 ↓
Database
```

External provider objects do not become internal state automatically.

---

# 78. Data Normalization Boundary

```mermaid
flowchart LR

    EXTERNAL["External Data"]

    ADAPTER["Provider Adapter"]

    DTO["Normalized DTO"]

    DOMAIN["Internal Domain"]

    DB[("PostgreSQL")]

    EXTERNAL --> ADAPTER
    ADAPTER --> DTO
    DTO --> DOMAIN
    DOMAIN --> DB
```

---

# 79. Webhook Flow

If webhooks are later introduced:

```text
External Provider
 ↓
Webhook Endpoint
 ↓
Signature Verification
 ↓
Event Validation
 ↓
Idempotency Check
 ↓
Integration Service
 ↓
Owning Domain Module
 ↓
Database
```

Never trust a webhook merely because it came from a public endpoint.

---

# 80. Webhook Security

Required where applicable:

```text
signature validation
timestamp/replay protection
idempotency
payload validation
provider verification
rate limiting
```

---

# 81. Deep Link Flow

For mobile deep links:

```text
External Link
 ↓
Flutter Router
 ↓
Session Check
 ↓
Authorization
 ↓
Target Screen
 ↓
Fetch authoritative data
```

Do not trust IDs from a deep link without backend authorization.

---

# 82. Notification Tap Flow

```mermaid
flowchart LR

    PUSH["Push Notification"]

    FLUTTER["Flutter"]

    ROUTER["App Router"]

    SESSION["Session Check"]

    API["Backend"]

    SCREEN["Target Screen"]

    PUSH --> FLUTTER
    FLUTTER --> ROUTER
    ROUTER --> SESSION
    SESSION --> API
    API --> SCREEN
```

The app should fetch current state rather than relying entirely on stale notification payloads.

---

# 83. Authentication Expiration Flow

```text
API request
 ↓
401
 ↓
Flutter Auth Manager
 ↓
Attempt safe session refresh
 ↓
Success → retry safe request
```

If refresh fails:

```text
clear session
 ↓
authenticated state ends
 ↓
route to auth
```

Do not endlessly retry authentication.

---

# 84. Authorization Failure Flow

```text
API request
 ↓
403
 ↓
Client maps AuthorizationError
 ↓
Show safe access-denied state
```

Do not treat authorization failure as:

```text
network error
```

---

# 85. Conflict Flow

For `409`-style conflicts:

```text
Request
 ↓
Server detects current-state conflict
 ↓
Conflict response
 ↓
Flutter displays/reloads current state
 ↓
User decides next action
```

Do not automatically overwrite conflicting server state.

---

# 86. Rate-Limit Flow

```text
Request
 ↓
Rate limiter
 ↓
Limit exceeded
 ↓
429
 ↓
Client backoff
 ↓
Retry only when appropriate
```

For expensive AI operations, rate limits may be stricter.

---

# 87. API Performance Flow

```text
Request
 ↓
Authentication
 ↓
Validation
 ↓
Efficient query
 ↓
Minimal serialization
 ↓
Response
```

Avoid:

```text
Request
 ↓
load entire database graph
 ↓
massive object graph
 ↓
serialize everything
 ↓
Flutter
```

---

# 88. Database Query Flow

```mermaid
flowchart LR

    SERVICE["Service"]

    REPO["Repository"]

    QUERY["Parameterized Query"]

    INDEX["Indexes"]

    DB[("PostgreSQL")]

    RESULT["Bounded Result"]

    SERVICE --> REPO
    REPO --> QUERY
    QUERY --> INDEX
    INDEX --> DB
    DB --> RESULT
    RESULT --> REPO
    REPO --> SERVICE
```

Queries must be parameterized and bounded.

---

# 89. Database Write Flow

```text
Service
 ↓
Transaction
 ↓
Repository
 ↓
Parameterized Mutation
 ↓
Constraints
 ↓
PostgreSQL
 ↓
Commit
```

Database constraints provide a final integrity layer.

---

# 90. Database Constraint Failure

```text
Repository
 ↓
PostgreSQL constraint error
 ↓
Map to application/domain conflict
 ↓
Central error handler
 ↓
Safe API error
```

Do not expose raw SQL/constraint details to the user.

---

# 91. Data Integrity Flow

The system validates at multiple levels:

```text
Flutter UX validation
        ↓
API schema validation
        ↓
Domain validation
        ↓
Database constraints
```

Each layer protects a different boundary.

---

# 92. Security Data Flow

Sensitive data should follow:

```text
Minimal Collection
 ↓
Authenticated Transport
 ↓
Authorization
 ↓
Restricted Processing
 ↓
Minimal Logging
 ↓
Protected Storage
 ↓
Controlled Access
```

---

# 93. Sensitive Data Logging Rule

Never place these in ordinary logs:

```text
passwords
access tokens
refresh tokens
provider secrets
database credentials
private file content
full private AI prompts
private AI outputs when unnecessary
```

---

# 94. AI Data Minimization Flow

```mermaid
flowchart TB

    REQUEST["AI Request"]

    AUTH["Authorize"]

    CONTEXT["Build Context"]

    SELECT["Select Required Data"]

    REDACT["Redact Unnecessary Sensitive Data"]

    PROMPT["Structured Prompt"]

    PROVIDER["AI Provider"]

    AUTH --> CONTEXT
    REQUEST --> AUTH
    CONTEXT --> SELECT
    SELECT --> REDACT
    REDACT --> PROMPT
    PROMPT --> PROVIDER
```

---

# 95. Audit Data Flow

```mermaid
flowchart LR

    ACTION["Important Business Action"]

    SERVICE["Application Service"]

    AUDIT["Audit Recorder"]

    DB[("PostgreSQL")]

    ACTION --> SERVICE
    SERVICE --> AUDIT
    AUDIT --> DB
```

Audit data should be structured and append-oriented.

---

# 96. Observability Flow

```text
Request
 ↓
Request ID
 ↓
Structured Logs
 ↓
Metrics
 ↓
Tracing where enabled
 ↓
Error Reporting
```

The same request should be traceable across important backend layers.

---

# 97. Module Flow Trace

Example:

```text
request_id=abc

API
 ↓
TaskService
 ↓
ProgressService
 ↓
Rescheduler
 ↓
Scheduler
 ↓
PostgreSQL
```

This allows debugging of complex planning behavior.

---

# 98. External Provider Trace

Example:

```text
request_id=abc
integration=google_calendar
operation=list_events
duration_ms=...
result=success
```

Do not log provider access tokens.

---

# 99. Scheduling Trace

Useful scheduler telemetry:

```text
planning_request_id
user_id/safe internal identifier
algorithm_version
planning duration
candidate tasks
candidate slots
hard conflicts
unscheduled effort
final block count
```

Sensitive user content should not be logged unnecessarily.

---

# 100. Request Timeout Flow

```text
Client
 ↓
API timeout budget
 ↓
Service
 ↓
Repository/provider timeout
```

Each layer should have bounded execution.

Avoid a backend request waiting indefinitely for:

```text
AI
Google
GitHub
database
OCR
```

---

# 101. Timeout Budget

A request may conceptually have:

```text
Client timeout
    >
API timeout
    >
service operation
    >
provider timeout
```

The exact durations are implementation/configuration decisions and should be centrally configured.

---

# 102. External Provider Retry Flow

```mermaid
flowchart TB

    CALL["Provider Call"]

    RESULT{"Result"}

    SUCCESS["Success"]

    TRANSIENT["Transient Failure"]

    PERMANENT["Permanent Failure"]

    BACKOFF["Exponential Backoff"]

    RETRY["Retry"]

    FAIL["Mapped Failure"]

    CALL --> RESULT
    RESULT -->|Success| SUCCESS
    RESULT -->|Transient| TRANSIENT
    RESULT -->|Permanent| PERMANENT

    TRANSIENT --> BACKOFF
    BACKOFF --> RETRY
    RETRY --> CALL

    PERMANENT --> FAIL
```

Retry count must be bounded.

---

# 103. API Request Cancellation

If supported:

```text
Flutter cancels request
 ↓
API/provider cancellation where practical
```

Do not assume cancellation is always possible.

Long-running jobs should use job cancellation rather than keeping an HTTP request open.

---

# 104. Long-Running Operation Pattern

For operations expected to take significant time:

```text
POST /operation
 ↓
Validate
 ↓
Create job
 ↓
202 / accepted state
 ↓
Worker
 ↓
Result
 ↓
GET status/result
```

This is preferable to holding a client connection open unnecessarily.

---

# 105. Long-Running Operation State

```text
queued
running
completed
failed
```

Optional:

```text
cancelled
expired
```

The exact states depend on the job type.

---

# 106. Data Flow for Search/Discovery

For resource discovery:

```text
Flutter
 ↓
API
 ↓
Authorization
 ↓
Resource Service
 ↓
Provider Adapter
 ↓
YouTube/other provider
 ↓
Normalize
 ↓
Resource Result
 ↓
Flutter
```

External provider data should not be persisted automatically unless the user/product flow requires it.

---

# 107. External URL Resource Flow

```text
User submits URL
 ↓
API validation
 ↓
SSRF-safe URL validation
 ↓
Resource Service
 ↓
Provider/metadata adapter
 ↓
Normalized metadata
 ↓
User confirmation where needed
 ↓
Resource persistence
```

---

# 108. Integration Connection Flow

```mermaid
sequenceDiagram

    actor User
    participant Flutter
    participant API
    participant Integration
    participant Provider
    participant DB

    User->>Flutter: Connect provider
    Flutter->>API: Start OAuth
    API->>Integration: Create authorization state
    Integration->>Provider: Authorization
    Provider-->>User: Consent
    Provider-->>API: Callback
    API->>Integration: Validate callback
    Integration->>Provider: Exchange code
    Provider-->>Integration: Tokens
    Integration->>DB: Store protected token state
    Integration-->>API: Connected
    API-->>Flutter: Connection status
```

---

# 109. Integration Disconnect Flow

```text
User
 ↓
Flutter
 ↓
API
 ↓
Integration Service
 ↓
Revoke provider access where supported
 ↓
Delete/disable token state
 ↓
Audit
 ↓
Response
```

Disconnect must be idempotent where practical.

---

# 110. Data Flow Invariant

At every boundary ask:

```text
Who owns this data?
Who authorized this operation?
Is the data trusted?
Is the data validated?
Is the data necessary?
Can the operation be retried?
What happens if the next system fails?
```

---

# 111. Trusted vs Untrusted Data

## Untrusted

```text
Flutter input
uploaded files
AI output
external provider payloads
webhook payloads
URL input
external content
```

## Trusted only after validation

```text
domain commands
normalized provider data
AI proposals
file extraction results
webhook events
```

---

# 112. Trust Boundary Diagram

```mermaid
flowchart LR

    UNTRUSTED["Untrusted Input"]

    VALIDATE["Validate / Authenticate / Authorize"]

    DOMAIN["Trusted Application Context"]

    DB[("Authoritative State")]

    PROVIDER["External Provider"]

    PROVIDER_VALIDATE["Provider Validation"]

    UNTRUSTED --> VALIDATE
    VALIDATE --> DOMAIN
    DOMAIN --> DB

    PROVIDER --> PROVIDER_VALIDATE
    PROVIDER_VALIDATE --> DOMAIN
```

---

# 113. Request Replay Protection

Sensitive operations should consider:

```text
idempotency keys
timestamps
nonce/state
provider signatures
```

especially for:

```text
OAuth callbacks
webhooks
payment-like future operations
external mutations
```

---

# 114. Data Flow and Privacy

Data should be minimized before:

```text
AI provider
external provider
analytics
logs
notifications
```

Do not forward full objects when a few fields are sufficient.

---

# 115. Notification Payload Minimization

Push notifications should avoid exposing unnecessary private content.

Prefer:

```text
notification ID
safe title
safe short message
navigation target
```

Fetch sensitive/current data from the backend after opening the app.

---

# 116. Client State Reconciliation

After mutation:

```text
Server response
 ↓
Repository
 ↓
Cache update
 ↓
Feature state update
 ↓
UI
```

Avoid maintaining a separate permanent client truth.

---

# 117. Server Authority

When client and server disagree:

```text
Server wins
```

except where an explicit offline conflict-resolution policy exists.

---

# 118. Optimistic Mutation Flow

For safe operations:

```mermaid
flowchart TB

    USER["User Action"]

    OPT["Optimistic Local Update"]

    API["Server Request"]

    SUCCESS["Server Success"]

    FAIL["Server Failure"]

    COMMIT["Keep Local State"]

    ROLLBACK["Rollback"]

    USER --> OPT
    OPT --> API
    API --> SUCCESS
    API --> FAIL
    SUCCESS --> COMMIT
    FAIL --> ROLLBACK
```

Use only where rollback is safe and well-defined.

---

# 119. Schedule Optimistic Update Restriction

Avoid optimistic updates for high-impact schedule mutations unless:

```text
rollback
conflict behavior
server reconciliation
```

are explicitly implemented.

---

# 120. User Confirmation Flow

For high-impact AI or planning changes:

```mermaid
flowchart LR

    INPUT["User Input"]

    PROPOSAL["System / AI Proposal"]

    PREVIEW["Preview"]

    CONFIRM["User Confirmation"]

    SERVICE["Business Service"]

    DB[("PostgreSQL")]

    INPUT --> PROPOSAL
    PROPOSAL --> PREVIEW
    PREVIEW --> CONFIRM
    CONFIRM --> SERVICE
    SERVICE --> DB
```

---

# 121. Data Flow for Manual Schedule Override

```text
User moves block
 ↓
Flutter sends requested change
 ↓
Schedule API
 ↓
Authorization
 ↓
Validate request
 ↓
Check locked/hard constraints
 ↓
Apply allowed mutation
 ↓
Validate resulting schedule
 ↓
Persist
 ↓
Return authoritative schedule
```

The client does not simply persist its visual arrangement.

---

# 122. Schedule Recalculation After Override

```text
Manual change
 ↓
Validate
 ↓
Persist/prepare override
 ↓
Identify affected blocks
 ↓
Rescheduler
 ↓
Scheduler
 ↓
Validate
 ↓
Persist
```

---

# 123. API-to-Database Data Flow

```mermaid
flowchart TB

    ROUTER["Router"]

    SERVICE["Service"]

    DOMAIN["Domain"]

    REPO["Repository"]

    ORM["SQLAlchemy"]

    DB[("Supabase PostgreSQL")]

    RLS["RLS / DB Constraints"]

    ROUTER --> SERVICE
    SERVICE --> DOMAIN
    DOMAIN --> REPO
    REPO --> ORM
    ORM --> RLS
    RLS --> DB
    DB --> RLS
    RLS --> ORM
    ORM --> REPO
    REPO --> DOMAIN
    DOMAIN --> SERVICE
    SERVICE --> ROUTER
```

---

# 124. API-to-External-Provider Data Flow

```mermaid
flowchart TB

    ROUTER["Router"]

    SERVICE["Service"]

    PORT["Provider Interface"]

    ADAPTER["Provider Adapter"]

    PROVIDER["External Provider"]

    RESULT["Normalized Result"]

    ROUTER --> SERVICE
    SERVICE --> PORT
    PORT --> ADAPTER
    ADAPTER --> PROVIDER
    PROVIDER --> ADAPTER
    ADAPTER --> RESULT
    RESULT --> PORT
    PORT --> SERVICE
    SERVICE --> ROUTER
```

---

# 125. Data Flow Ownership

At every step:

```text
Transport
= API

Authentication
= Auth

Authorization
= Security/Application

Business orchestration
= Service

Business rules
= Domain

Persistence
= Repository/Database

External communication
= Adapter

Schedule decisions
= Scheduler

Async execution
= Jobs

AI interpretation
= AI module
```

---

# 126. Data Flow Anti-Patterns

Avoid:

```text
Flutter → DB
Flutter → AI Provider with private key
Router → SQL
Router → provider SDK
Service → raw SQL everywhere
Domain → HTTP
Repository → business decisions
Scheduler → DB
AI → DB
Dashboard → direct domain table mutation
Job → duplicated business logic
```

---

# 127. Performance Data Flow

The ideal normal request is:

```text
small request
 ↓
fast authentication
 ↓
bounded query
 ↓
minimal business processing
 ↓
small response
 ↓
fast UI update
```

Expensive work becomes:

```text
job
```

rather than blocking the request.

---

# 128. Performance Measurement

Observe:

```text
API latency
DB latency
query count
serialization time
external provider latency
job duration
Flutter rendering
cache hit rate
```

Optimize measured bottlenecks.

---

# 129. Request Budgeting

Every expensive flow should have a defined operational budget for:

```text
time
memory
payload size
provider calls
database queries
AI tokens/cost
```

Do not allow user-controlled inputs to create unbounded work.

---

# 130. Payload Limits

Protect endpoints with limits for:

```text
JSON body size
file size
array length
pagination size
prompt/context size
resource count
```

Limits should be centrally configurable.

---

# 131. AI Prompt Limits

AI requests should enforce:

```text
maximum context
maximum input size
maximum output size where provider supports it
maximum retries
timeout
```

This protects both reliability and cost.

---

# 132. Timetable Processing Limits

Timetable import should enforce:

```text
maximum file size
supported MIME types
maximum pages where applicable
processing timeout
OCR/Vision budget
maximum extracted event count
```

---

# 133. Queue Backpressure

If background jobs become overloaded:

```text
queue grows
 ↓
rate control
 ↓
bounded concurrency
 ↓
retry/backoff
```

Do not allow unlimited worker spawning.

---

# 134. Worker Concurrency

Concurrency should be controlled per workload.

Examples:

```text
AI jobs
OCR jobs
integration sync
notifications
```

may have different concurrency limits.

---

# 135. Data Flow During Deployment

```text
Flutter Build
 ↓
Backend API
 ↓
Database Migration
 ↓
Worker
 ↓
External Providers
```

Version compatibility must be considered during deployment.

---

# 136. Migration Compatibility

When backend and mobile versions overlap:

```text
old Flutter
+
new backend
```

should remain compatible where supported.

Avoid immediately removing API behavior still required by deployed clients.

---

# 137. Rollback Flow

If a release fails:

```text
Detect failure
 ↓
Stop rollout
 ↓
Rollback application where safe
 ↓
Preserve database integrity
 ↓
Investigate request traces
 ↓
Fix
 ↓
Regression test
 ↓
Redeploy
```

Database migrations must be rollback-aware where possible.

---

# 138. Data Flow During Failure

A good failure path is:

```text
failure
 ↓
contain
 ↓
rollback if transactional
 ↓
record
 ↓
notify if needed
 ↓
return safe state
```

Never:

```text
failure
 ↓
partial hidden mutation
 ↓
success response
```

---

# 139. End-to-End Trace Example

Example: user misses a scheduled task.

```text
Flutter
 ↓
Detect / report missed task
 ↓
FastAPI
 ↓
Auth
 ↓
Task Service
 ↓
Task State
 ↓
Progress Service
 ↓
Progress Record
 ↓
Rescheduler
 ↓
Planning Context
 ↓
Scheduler
 ↓
Schedule Validator
 ↓
PostgreSQL
 ↓
Notification Service
 ↓
Job
 ↓
FCM
 ↓
Flutter
```

---

# 140. End-to-End Trace Example — Timetable

```text
Flutter
 ↓
Upload
 ↓
FastAPI
 ↓
File validation
 ↓
Private storage
 ↓
Job
 ↓
Timetable Import
 ↓
OCR/Vision
 ↓
Structured candidates
 ↓
Validation
 ↓
Preview
 ↓
User confirmation
 ↓
Calendar Service
 ↓
PostgreSQL
 ↓
Scheduler impact
 ↓
Rescheduler
 ↓
New schedule
 ↓
Flutter
```

---

# 141. End-to-End Trace Example — AI Roadmap

```text
Flutter
 ↓
User intent
 ↓
FastAPI
 ↓
Auth
 ↓
AI context builder
 ↓
Minimal authorized context
 ↓
AI provider
 ↓
Structured output
 ↓
Schema validation
 ↓
Business validation
 ↓
Proposal
 ↓
User confirmation
 ↓
Roadmap Service
 ↓
PostgreSQL
 ↓
Flutter
```

---

# 142. End-to-End Trace Example — Google Calendar

```text
Google Calendar
 ↓
Provider Adapter
 ↓
Normalize
 ↓
Integration Service
 ↓
Calendar Service
 ↓
PostgreSQL
 ↓
Schedule Context
 ↓
Scheduler
 ↓
Validated Schedule
 ↓
Flutter
```

---

# 143. End-to-End Trace Example — Dashboard

```text
Flutter
 ↓
Dashboard API
 ↓
Dashboard Service
 ↓
Parallel/batched read queries
 ↓
Goals
Tasks
Roadmaps
Progress
Targets
Schedule
 ↓
Aggregated response
 ↓
Flutter state
 ↓
Dashboard UI
```

Avoid sequentially making dozens of unnecessary queries.

---

# 144. Parallel Read Strategy

Where safe:

```text
Dashboard
 ├── Goals
 ├── Tasks
 ├── Progress
 ├── Targets
 └── Schedule
```

may be fetched concurrently.

But concurrency must not create:

```text
DB overload
duplicate work
inconsistent snapshots
```

Use appropriate query optimization.

---

# 145. Consistency Consideration

Aggregated dashboards may tolerate slightly different read timestamps.

Critical mutations should not rely on inconsistent snapshots.

For operations requiring consistency:

```text
single transaction
consistent query
or explicit versioning
```

should be used.

---

# 146. Snapshot-Based Planning

Scheduler planning should operate on a coherent planning context.

Conceptually:

```text
Context Build
 ↓
Planning Snapshot
 ↓
Scheduler
 ↓
Validation
 ↓
Persistence
```

If the underlying state changes during planning, concurrency handling must determine whether the result can still be committed.

---

# 147. Stale Planning Result

If schedule inputs changed while calculation was running:

```text
calculated version != current version
```

then:

```text
reject stale result
```

or:

```text
recalculate
```

rather than blindly overwriting newer state.

---

# 148. Schedule Version Flow

```mermaid
flowchart TB

    CURRENT["Current Schedule Version N"]

    PLAN["Generate Plan from Version N"]

    CHANGE["Concurrent Change"]

    VERSION["Current Version N+1"]

    RESULT["Generated Result for N"]

    CHECK["Version Check"]

    ACCEPT["Persist"]

    REJECT["Discard / Recalculate"]

    CURRENT --> PLAN
    CHANGE --> VERSION
    PLAN --> RESULT
    RESULT --> CHECK
    VERSION --> CHECK

    CHECK -->|Matches| ACCEPT
    CHECK -->|Mismatch| REJECT
```

This is especially important for concurrent mobile devices.

---

# 149. Data Flow and Audit

Critical mutation:

```text
Request
 ↓
Service
 ↓
Mutation
 ↓
Audit
 ↓
Commit
```

The audit strategy should be consistent with transaction requirements.

---

# 150. Data Flow and Security

Security should not be a separate final step only.

It is applied at:

```text
transport
 ↓
authentication
 ↓
authorization
 ↓
validation
 ↓
business rules
 ↓
persistence
 ↓
external provider
 ↓
logging
```

---

# 151. Data Flow and Secrets

Secrets should terminate inside trusted boundaries.

Example:

```text
Flutter
   X private provider secret

FastAPI
   ↓
Provider Adapter
   ↓
External Provider
```

The Flutter client receives only safe results.

---

# 152. Data Flow and PII

If personal information is involved:

```text
collect minimum
 ↓
use only where necessary
 ↓
store securely
 ↓
do not log unnecessarily
 ↓
do not send to AI unnecessarily
```

---

# 153. Data Flow and Audit Privacy

Audit records should capture enough to investigate actions without unnecessarily storing sensitive payloads.

Prefer:

```text
entity_id
action
actor
timestamp
request_id
```

over:

```text
entire request body
```

unless there is a justified requirement.

---

# 154. Data Flow Contract

Every important flow should be describable as:

```text
INPUT
 ↓
AUTH
 ↓
VALIDATE
 ↓
AUTHORIZE
 ↓
PROCESS
 ↓
PERSIST / PROVIDE
 ↓
OBSERVE
 ↓
OUTPUT
```

If a flow cannot be described clearly, its architecture needs clarification.

---

# 155. Agent Request-Flow Procedure

When implementing an endpoint, an agent must determine:

```text
1. Who initiates it?
2. Which Flutter feature calls it?
3. Which router owns it?
4. Which schema validates it?
5. Which service owns the operation?
6. Which domain rules apply?
7. Which repository/provider is involved?
8. Which transaction is required?
9. Which side effects occur?
10. Which errors can occur?
11. Is it synchronous or asynchronous?
12. What is returned to Flutter?
13. What tests prove the flow?
```

---

# 156. Agent Data-Flow Search

Before implementation, inspect:

```text
API specification
router
schema
service
repository
domain
database model
existing tests
Flutter repository
Flutter state
screen
```

Do not implement only one side of the contract.

---

# 157. Agent No-Hallucination Rule

Never assume:

```text
endpoint exists
field exists
table exists
column exists
route exists
repository exists
provider adapter exists
cache exists
job exists
```

Search the actual repository first.

---

# 158. Agent Request-Flow Testing

A complete feature should test at least:

```text
Flutter action
 ↓
API request
 ↓
authorization
 ↓
service
 ↓
repository
 ↓
database
 ↓
response
 ↓
Flutter state
```

where the feature's integration level warrants it.

---

# 159. Request/Data Flow Definition of Done

A flow is complete when:

```text
✓ Input contract defined
✓ Authentication defined
✓ Authorization defined
✓ Validation defined
✓ Module owner defined
✓ Service defined
✓ Domain rules defined
✓ Repository/provider defined
✓ Transaction defined
✓ Error paths defined
✓ Async behavior defined
✓ Retry/idempotency defined where needed
✓ Response contract defined
✓ Flutter state mapping defined
✓ Offline behavior considered
✓ Observability defined
✓ Security reviewed
✓ Performance reviewed
✓ Tests cover critical path
✓ Regression tests exist where needed
✓ context.md updated
```

---

# 160. Frozen Data-Flow Invariants

```text
1. Flutter never becomes the backend source of truth.
2. Backend never trusts client authorization claims blindly.
3. Authentication always precedes protected business operations.
4. Authorization is explicit.
5. Validation happens before mutation.
6. Domain rules happen before persistence.
7. Repositories own database access.
8. Provider adapters own external API details.
9. Scheduler owns schedule generation.
10. Rescheduler reuses scheduler logic.
11. AI outputs are untrusted until validated.
12. AI proposals do not bypass business services.
13. Slow work uses jobs where appropriate.
14. Jobs reuse existing business services.
15. PostgreSQL remains authoritative.
16. Cache is derived/temporary unless explicitly designed otherwise.
17. External failure is isolated.
18. Transactions remain bounded.
19. Retried mutations require safe semantics.
20. Server state wins over stale client state.
21. Sensitive information is minimized.
22. Important flows are observable.
23. Every architectural boundary is testable.
```

---

# 161. Final Request/Data Flow

```mermaid
flowchart TB

    USER["USER"]

    subgraph CLIENT["Flutter Client"]
        UI["UI"]
        STATE["Feature State"]
        REPO_C["Repository"]
        CACHE["Local Cache"]
    end

    subgraph EDGE["FastAPI"]
        ROUTER["Router"]
        AUTH["Authentication"]
        AUTHZ["Authorization"]
        VALIDATE["Validation"]
    end

    subgraph APP["Application"]
        SERVICE["Module Service"]
        DOMAIN["Domain Rules"]
        ORCHESTRATOR["Cross-Module Orchestration"]
    end

    subgraph INTEL["Intelligence"]
        SCHED["Scheduler"]
        RESCHED["Rescheduler"]
        AI["AI"]
    end

    subgraph DATA["Persistence"]
        REPO["Repository"]
        DB[("PostgreSQL")]
        STORAGE["Object Storage"]
    end

    subgraph ASYNC["Async"]
        DISPATCH["Job Dispatcher"]
        WORKER["Worker"]
    end

    subgraph EXT["External Providers"]
        GOOGLE["Google"]
        GITHUB["GitHub"]
        NOTION["Notion"]
        YOUTUBE["YouTube"]
        LLM["AI Provider"]
        FCM["FCM"]
    end

    USER --> UI
    UI --> STATE
    STATE --> REPO_C
    REPO_C --> CACHE
    REPO_C --> ROUTER

    ROUTER --> AUTH
    AUTH --> AUTHZ
    AUTHZ --> VALIDATE
    VALIDATE --> SERVICE

    SERVICE --> DOMAIN
    SERVICE --> ORCHESTRATOR
    ORCHESTRATOR --> SCHED
    ORCHESTRATOR --> RESCHED
    ORCHESTRATOR --> AI

    SERVICE --> REPO
    REPO --> DB
    REPO --> STORAGE

    SERVICE --> DISPATCH
    DISPATCH --> WORKER
    WORKER --> SERVICE

    AI --> LLM

    SERVICE --> GOOGLE
    SERVICE --> GITHUB
    SERVICE --> NOTION
    SERVICE --> YOUTUBE

    SERVICE --> FCM

    DB --> REPO
    REPO --> SERVICE
    SERVICE --> ROUTER
    ROUTER --> REPO_C
    REPO_C --> STATE
    STATE --> UI
```

---

# 162. Final Architecture Principle

> **Every request must cross explicit boundaries, every mutation must have a clear owner, every external dependency must be isolated, and every authoritative state change must be validated before it becomes persistent truth.**

The complete operational model is:

```text
USER INTENT
    ↓
FLUTTER
    ↓
HTTPS
    ↓
AUTHENTICATE
    ↓
AUTHORIZE
    ↓
VALIDATE
    ↓
CORRECT MODULE
    ↓
SERVICE
    ↓
DOMAIN
    ↓
REPOSITORY / ADAPTER
    ↓
POSTGRESQL / EXTERNAL PROVIDER
    ↓
VALIDATE RESULT
    ↓
AUDIT / OBSERVE
    ↓
RESPONSE
    ↓
FLUTTER STATE
    ↓
UI
```

For complex operations:

```text
REQUEST
    ↓
APPLICATION ORCHESTRATOR
    ↓
MULTIPLE OWNED MODULES
    ↓
TRANSACTION / JOB / EVENT
    ↓
VALIDATED RESULT
```

For planning:

```text
CURRENT STATE
    ↓
PLANNING CONTEXT
    ↓
SCHEDULER
    ↓
VALIDATOR
    ↓
PERSIST
    ↓
DISPLAY
```

For AI:

```text
USER INTENT
    ↓
MINIMAL AUTHORIZED CONTEXT
    ↓
AI
    ↓
STRUCTURED OUTPUT
    ↓
VALIDATION
    ↓
PROPOSAL
    ↓
USER CONFIRMATION
    ↓
BUSINESS SERVICE
    ↓
PERSIST
```

This request/data-flow specification becomes the reference for subsequent async-job, deployment, database, UML, security, and implementation documents.
