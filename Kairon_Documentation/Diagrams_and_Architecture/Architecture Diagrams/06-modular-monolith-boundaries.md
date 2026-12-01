# 06 — Modular Monolith Boundaries

## Adaptive Personal Planning System

**Document type:** Architecture — Module Boundaries, Dependency Rules, Internal Contracts  
**Diagram ID:** A06  
**Status:** Baseline boundary specification  
**Depends on:** `01-system-context.md`, `02-high-level-system-architecture.md`, `03-low-level-backend-architecture.md`, `04-flutter-architecture.md`, `05-backend-module-architecture.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`  
**Purpose:** Define strict internal boundaries for the FastAPI modular monolith so that each module has one responsibility, dependencies remain intentional, circular coupling is prevented, and future agents can safely extend the backend without creating architectural drift.

---

# 1. Purpose

A modular monolith only provides architectural value when its modules have real boundaries.

This document defines:

```text
what a module owns
what a module may access
what a module may expose
what a module must not access
how modules communicate
when to use direct calls
when to use events
when to use jobs
how shared code is handled
how database access is isolated
how circular dependencies are prevented
how agents must validate boundaries
```

The core principle is:

> **Modules may collaborate, but they must not silently become responsible for each other's state.**

---

# 2. Modular Monolith Definition

The backend is:

```text
ONE DEPLOYABLE APPLICATION
+
MANY LOGICAL MODULES
+
EXPLICIT INTERNAL CONTRACTS
+
SHARED DATABASE
+
CONTROLLED DEPENDENCIES
```

It is **not**:

```text
20 microservices
20 databases
20 deployment pipelines
20 network APIs
```

The modular-monolith design intentionally keeps deployment and local development simple while preserving strong architectural boundaries.

---

# 3. Boundary Model

Every module consists conceptually of:

```text
Public Application Interface
        │
        ▼
Application Service
        │
        ▼
Domain Logic
        │
        ├──────────► Repository
        │
        └──────────► External Adapter where required
```

The following remain private:

```text
ORM implementation details
private helpers
internal query functions
provider SDK types
module-specific validators
module-specific state machines
```

Other modules should consume the public module interface rather than reaching into internals.

---

# 4. Backend Module Map

```mermaid
flowchart TB

    subgraph FOUNDATION["Foundation / Cross-Cutting"]
        AUTH["Authentication"]
        AUTHZ["Authorization"]
        CONFIG["Configuration"]
        ERRORS["Error Handling"]
        OBS["Observability"]
        AUDIT["Audit"]
        JOBS["Jobs"]
    end

    subgraph CORE["Core Domain Modules"]
        PROFILE["Profile"]
        GOALS["Goals"]
        ROADMAPS["Roadmaps"]
        RESOURCES["Resources"]
        TASKS["Tasks"]
        AVAIL["Availability"]
        CALENDAR["Calendar"]
        TARGETS["Weekly Targets"]
        PROGRESS["Progress"]
        NOTIFICATIONS["Notifications"]
    end

    subgraph INTELLIGENCE["Planning / Intelligence"]
        SCHEDULER["Scheduler"]
        RESCHEDULER["Dynamic Rescheduler"]
        AI["AI"]
    end

    subgraph SUPPORT["Supporting Modules"]
        FILES["Files"]
        TIMETABLE["Timetable Import"]
        INTEGRATIONS["Integrations"]
        DASHBOARD["Dashboard"]
    end

    DB[("PostgreSQL")]
    STORAGE["Object Storage"]
    PROVIDERS["External Providers"]

    AUTH --> AUTHZ

    PROFILE --> GOALS
    PROFILE --> AVAIL
    PROFILE --> CALENDAR

    GOALS --> ROADMAPS
    ROADMAPS --> RESOURCES
    ROADMAPS --> TASKS

    TASKS --> PROGRESS

    AVAIL --> SCHEDULER
    CALENDAR --> SCHEDULER
    TASKS --> SCHEDULER
    TARGETS --> SCHEDULER
    GOALS --> SCHEDULER

    SCHEDULER --> RESCHEDULER

    TASKS --> RESCHEDULER
    PROGRESS --> RESCHEDULER
    AVAIL --> RESCHEDULER
    CALENDAR --> RESCHEDULER
    TARGETS --> RESCHEDULER

    AI -. proposal .-> GOALS
    AI -. proposal .-> ROADMAPS
    AI -. proposal .-> TASKS
    AI -. assistance .-> SCHEDULER

    FILES --> TIMETABLE
    TIMETABLE --> CALENDAR
    INTEGRATIONS --> CALENDAR
    INTEGRATIONS --> PROFILE

    DASHBOARD --> GOALS
    DASHBOARD --> ROADMAPS
    DASHBOARD --> TASKS
    DASHBOARD --> PROGRESS
    DASHBOARD --> TARGETS
    DASHBOARD --> SCHEDULER

    JOBS --> AI
    JOBS --> TIMETABLE
    JOBS --> INTEGRATIONS
    JOBS --> NOTIFICATIONS

    CORE["Core Domain"] --> DB
    INTELLIGENCE["Planning / Intelligence"] --> DB
    SUPPORT["Supporting Modules"] --> DB

    FILES --> STORAGE
    INTEGRATIONS --> PROVIDERS
    AI --> PROVIDERS

    AUDIT -. records .-> DB
```

Dashed relationships indicate assistance/observation rather than ownership transfer.

---

# 5. Boundary Vocabulary

Use these terms consistently.

## Owner

The module responsible for authoritative state and rules.

## Consumer

A module that reads or uses another module's public capability.

## Collaborator

A module involved in completing a business operation without owning the entire operation.

## Orchestrator

A service that coordinates multiple modules while keeping each module's ownership intact.

## Adapter

A boundary around an external provider.

## Shared Kernel

Small, stable, genuinely cross-cutting code that does not belong to one domain.

---

# 6. Ownership Rule

For every persistent business entity:

```text
ONE OWNER
```

Example:

```text
Task
→ Tasks module

Goal
→ Goals module

Schedule Block
→ Scheduling module

Calendar Event
→ Calendar module
```

Other modules may reference these entities.

They must not silently become alternate owners.

---

# 7. State Ownership Matrix

| State | Owner | Consumers |
|---|---|---|
| User profile | Profile | Most modules |
| Goal | Goals | Roadmaps, Scheduling, Progress, Dashboard, AI |
| Roadmap | Roadmaps | Resources, Tasks, Progress, Dashboard, AI |
| Resource | Resources | Roadmaps, Tasks, Dashboard |
| Task | Tasks | Progress, Scheduling, Rescheduling, Dashboard |
| Availability | Availability | Scheduling, Rescheduling |
| Calendar event | Calendar | Scheduling, Rescheduling, Dashboard |
| Weekly target | Weekly Targets | Scheduling, Dashboard |
| Progress record | Progress | Dashboard, Rescheduling, Analytics |
| Schedule block | Scheduling | Dashboard, Notifications, Flutter |
| Notification | Notifications | Flutter, Jobs |
| AI interaction | AI | Audit/observability |
| Integration state | Integrations | Related domain modules |
| File metadata | Files | Timetable Import, AI, Resources |
| Audit record | Audit | Security/operations |

---

# 8. Dependency Direction

The preferred direction is:

```text
Profile
   ↓
Goals
   ↓
Roadmaps
   ↓
Tasks
   ↓
Progress

Tasks + Goals + Availability + Calendar + Targets
   ↓
Scheduler
   ↓
Rescheduler
```

This is a logical dependency graph, not a requirement that every operation import every preceding module.

---

# 9. No Circular Dependencies

Never allow:

```text
A → B
B → A
```

or:

```text
A → B
B → C
C → A
```

Circular dependencies create:

```text
unclear ownership
hard testing
fragile imports
hidden coupling
difficult refactoring
agent confusion
```

---

# 10. Resolving Circular Dependencies

If a cycle appears, use one of:

```text
1. Application-level orchestration
2. Shared stable abstraction
3. Domain event
4. Read-only query interface
5. Dedicated query/read model
```

Do not solve architectural cycles by:

```text
global variables
late imports
random helper modules
copying logic
```

---

# 11. Direct Call Rule

Use a direct module service call when:

```text
result is required immediately
operation is deterministic
operation is reasonably fast
same request needs the result
transactional coordination is useful
```

Example:

```text
TaskService
    ↓
ProgressService
```

for immediate progress recording.

---

# 12. Event Rule

Use an event when:

```text
producer should not wait
consumer can process independently
operation is naturally asynchronous
multiple consumers may eventually exist
```

Example:

```text
TaskCompleted
    ↓
Notification handler
Analytics handler
```

Do not introduce events merely to appear sophisticated.

---

# 13. Job Rule

Use a background job when work is:

```text
slow
expensive
retryable
external
CPU-heavy
AI-related
file-processing related
```

Examples:

```text
OCR
vision extraction
AI processing
large integration synchronization
notification delivery
```

---

# 14. Transaction Rule

Use a single transaction when multiple authoritative state changes must be atomic.

Example:

```text
Complete Task
 ↓
Update Task
 ↓
Record Progress
 ↓
Persist Schedule Change
 ↓
Commit
```

If one step fails, the transaction should roll back where atomicity is required.

---

# 15. Do Not Hold Transactions Across Slow External Calls

Never intentionally create:

```text
BEGIN
 ↓
AI provider
 ↓
Google API
 ↓
OCR
 ↓
10-second wait
 ↓
COMMIT
```

Instead:

```text
local validation
 ↓
short transaction
 ↓
commit
 ↓
external processing
 ↓
reconciliation
```

or use:

```text
job
+
outbox/event
+
idempotent consumer
```

where appropriate.

---

# 16. Public Module Interface

Each module should expose only deliberate application capabilities.

Example:

```python
class TaskService:
    create_task(...)
    update_task(...)
    complete_task(...)
    get_task(...)
    list_tasks(...)
```

Other modules should not depend on:

```python
_task_repository._internal_query(...)
```

or:

```python
_task_private_validator(...)
```

---

# 17. Public Interface vs Internal Implementation

```mermaid
flowchart TB

    OTHER["Other Module"]

    PUBLIC["Public Module Interface"]

    SERVICE["Application Service"]

    DOMAIN["Domain Rules"]

    REPOSITORY["Repository"]

    ORM["ORM / Database Implementation"]

    OTHER --> PUBLIC
    PUBLIC --> SERVICE
    SERVICE --> DOMAIN
    SERVICE --> REPOSITORY
    REPOSITORY --> ORM

    OTHER -. forbidden .-> DOMAIN
    OTHER -. forbidden .-> REPOSITORY
    OTHER -. forbidden .-> ORM
```

The exact language-level enforcement can evolve, but the architectural rule remains.

---

# 18. Module API Types

A module interface may expose:

```text
command
query
result
domain event
```

Examples:

```text
complete_task(command)
get_task(query)
ScheduleResult
TaskCompleted
```

Prefer explicit contracts over generic dictionaries.

---

# 19. Typed Contracts

Cross-module calls should use explicit types.

Avoid:

```python
service.execute({"foo": ..., "bar": ...})
```

when the operation is important enough to deserve a structured contract.

Prefer:

```text
CompleteTaskCommand
TaskResult
ScheduleImpact
```

This improves:

```text
validation
IDE support
testing
agent understanding
refactoring safety
```

---

# 20. Module Contract Stability

Once another module depends on a public interface:

```text
changing it becomes an architectural change
```

Therefore:

```text
small interface
stable semantics
explicit versioning where needed
```

are preferred.

---

# 21. Profile Boundary

## Owns

```text
profile
preferences
timezone
user-facing settings
```

## May consume

```text
Auth identity
```

## Must not own

```text
goals
tasks
schedule
OAuth tokens for unrelated providers
```

---

# 22. Goals Boundary

## Owns

```text
goal lifecycle
goal metadata
goal state
goal deadlines
goal priority
```

## May consume

```text
Profile
AI proposals
Progress
```

## Must not own

```text
roadmap item internals
task state
schedule blocks
```

---

# 23. Roadmaps Boundary

## Owns

```text
roadmap
roadmap items
ordering
milestones
roadmap dependencies
```

## May consume

```text
Goals
AI
Resources
```

## Must not own

```text
calendar events
schedule generation
task execution state
```

---

# 24. Resources Boundary

## Owns

```text
resource metadata
resource type
resource source
resource URL
resource association
```

## May consume

```text
Roadmaps
YouTube integration
Notion integration where applicable
```

## Must not own

```text
external OAuth
task scheduling
progress calculation
```

---

# 25. Tasks Boundary

## Owns

```text
task state
task effort
task priority
task deadline
task dependencies
task lifecycle
```

## May consume

```text
Goals
Roadmaps
Progress
AI
```

## Must not own

```text
schedule algorithm
calendar event state
availability rules
```

---

# 26. Availability Boundary

## Owns

```text
availability rules
blocked windows
preferred windows
recurring availability
```

## May consume

```text
Profile timezone/preferences
```

## Must not own

```text
tasks
calendar events
schedule blocks
```

---

# 27. Calendar Boundary

## Owns

```text
calendar events
fixed commitments
calendar synchronization state where applicable
```

## May consume

```text
Google Calendar integration
Profile timezone
```

## Must not own

```text
task scheduling algorithm
task completion
weekly target calculation
```

---

# 28. Weekly Targets Boundary

## Owns

```text
weekly targets
target progress interpretation
target lifecycle
```

## May consume

```text
Goals
Roadmaps
Progress
```

## Must not own

```text
daily schedule generation
calendar events
task CRUD
```

---

# 29. Progress Boundary

## Owns

```text
progress records
actual effort
completion observations
progress aggregation
```

## May consume

```text
Tasks
Goals
Roadmaps
```

## Must not own

```text
task lifecycle
goal creation
schedule generation
```

---

# 30. Scheduling Boundary

## Owns

```text
planning context
constraint evaluation
prioritization
candidate slots
effort allocation
schedule validation
schedule blocks
schedule explanations
```

## May consume

```text
Tasks
Goals
Roadmaps
Availability
Calendar
Weekly Targets
Progress-derived signals
Profile timezone
```

## Must not own

```text
task CRUD
calendar event CRUD
goal CRUD
AI prompt construction
external OAuth
```

---

# 31. Rescheduling Boundary

## Owns

```text
schedule invalidation
change-impact detection
replanning orchestration
recalculation triggers
```

## May consume

```text
Tasks
Progress
Calendar
Availability
Weekly Targets
Scheduling
```

## Must not own

```text
independent scheduling algorithm
task CRUD
calendar CRUD
```

---

# 32. AI Boundary

## Owns

```text
provider orchestration
prompt/context assembly
structured extraction
output validation
AI interaction records
proposal generation
```

## May consume

```text
minimal domain context
Files
Goals
Roadmaps
Tasks
Scheduling explanations
```

## Must not own

```text
direct SQL
direct schedule persistence
authorization decisions
critical state mutation without explicit business validation
```

---

# 33. Files Boundary

## Owns

```text
upload
storage metadata
access control
signed access
processing state
deletion
```

## May consume

```text
Auth context
```

## Must not own

```text
timetable semantics
AI interpretation
resource semantics
```

---

# 34. Timetable Import Boundary

## Owns

```text
timetable extraction
candidate event parsing
candidate validation
preview generation
confirmation workflow
```

## May consume

```text
Files
Vision/OCR
Calendar
Availability
```

## Must not own

```text
permanent calendar state
general file storage
scheduler algorithm
```

---

# 35. Integrations Boundary

## Owns

```text
provider adapters
OAuth state
token lifecycle
sync state
connection lifecycle
```

## May consume

```text
Profile
Calendar
Resources
```

## Must not own

```text
core task state
core goal state
schedule authority
```

---

# 36. Dashboard Boundary

## Owns

```text
dashboard aggregation
read-oriented summaries
dashboard-specific projections
```

## May consume

```text
Goals
Roadmaps
Tasks
Progress
Targets
Schedule
Notifications
```

## Must not own

```text
source entities
business mutations for unrelated modules
```

---

# 37. Notifications Boundary

## Owns

```text
notification records
delivery state
read state
notification preferences integration
```

## May consume

```text
schedule events
task events
deadline events
system events
```

## Must not own:

```text
planning decisions
task state
schedule state
```

---

# 38. Audit Boundary

Audit is cross-cutting but must remain intentionally narrow.

It records:

```text
who
what
when
target
request context
result/context where safe
```

It should not become a second event store or business database.

---

# 39. Background Jobs Boundary

Jobs own:

```text
execution
retry
backoff
job state
worker coordination
```

Jobs invoke module services.

Jobs do not become alternate module implementations.

---

# 40. Shared Kernel

A shared kernel is allowed only for genuinely cross-cutting primitives.

Examples:

```text
UUID types
timezone utilities
pagination contracts
request context
common error primitives
base value objects
safe date/time utilities
```

Avoid placing business logic into shared kernel.

---

# 41. Shared Kernel Rule

If code belongs clearly to:

```text
Tasks
Goals
Scheduling
```

it should not be placed into:

```text
common/
utils/
helpers/
```

merely to make imports easier.

Shared code must have stable semantics.

---

# 42. The `utils.py` Problem

Avoid a giant:

```text
utils.py
```

containing:

```text
scheduler helper
date formatter
AI parser
task validator
Google helper
DB query
```

This destroys boundaries.

Prefer:

```text
core/time.py
scheduling/constraints.py
tasks/validation.py
integrations/google/adapter.py
```

---

# 43. Shared Domain Types

Small shared domain types are acceptable when multiple modules truly require the same semantic definition.

Examples:

```text
Timezone
DateRange
Pagination
Money if ever introduced
UserId
GoalId
TaskId
```

Do not share entire ORM models across modules.

---

# 44. ORM Model Boundary

ORM models are persistence representations.

Other modules should not directly manipulate another module's ORM objects.

Bad:

```python
scheduler.task_model.status = ...
```

Preferred:

```text
TaskService / Task interface
```

performs the mutation.

---

# 45. Repository Boundary

Repositories should remain module-local.

Example:

```text
tasks/repository.py
```

should own task persistence queries.

A scheduler should not execute arbitrary task SQL directly.

---

# 46. Query Interface for Scheduler

The scheduler may need a large planning dataset.

Instead of:

```text
Scheduler → every repository's private query methods
```

use a dedicated planning-context builder:

```text
Scheduler
    ↓
PlanningContextBuilder
    ↓
well-defined repository/query interfaces
```

This provides a stable planning boundary.

---

# 47. Planning Context

```mermaid
flowchart TB

    BUILDER["PlanningContextBuilder"]

    PROFILE["Profile Query"]
    GOALS["Goals Query"]
    TASKS["Tasks Query"]
    ROADMAPS["Roadmap Query"]
    AVAIL["Availability Query"]
    CAL["Calendar Query"]
    TARGETS["Weekly Target Query"]
    PROGRESS["Relevant Progress Query"]

    CONTEXT["PlanningContext"]

    SCHED["Scheduler"]

    BUILDER --> PROFILE
    BUILDER --> GOALS
    BUILDER --> TASKS
    BUILDER --> ROADMAPS
    BUILDER --> AVAIL
    BUILDER --> CAL
    BUILDER --> TARGETS
    BUILDER --> PROGRESS

    PROFILE --> CONTEXT
    GOALS --> CONTEXT
    TASKS --> CONTEXT
    ROADMAPS --> CONTEXT
    AVAIL --> CONTEXT
    CAL --> CONTEXT
    TARGETS --> CONTEXT
    PROGRESS --> CONTEXT

    CONTEXT --> SCHED
```

---

# 48. Scheduler Must Not Query the Database Directly

The scheduler algorithm should receive data.

It should not contain:

```text
SQLAlchemy queries
database sessions
HTTP requests
OAuth calls
```

This allows:

```text
unit tests
deterministic simulation
future algorithm replacement
performance testing
```

---

# 49. AI Must Not Query the Database Directly

The AI orchestration layer receives only the context needed for the operation.

Preferred:

```text
AIService
 ↓
Context Builder
 ↓
minimal structured context
 ↓
AI Provider
```

Avoid sending the entire database state into prompts.

---

# 50. AI Context Boundary

```mermaid
flowchart LR

    REQUEST["AI Request"]

    CONTEXT["Context Builder"]

    FILTER["Relevant Data Only"]

    REDACT["Sensitive Data Filtering"]

    PROMPT["Structured AI Input"]

    PROVIDER["AI Provider"]

    VALIDATE["Output Validation"]

    REQUEST --> CONTEXT
    CONTEXT --> FILTER
    FILTER --> REDACT
    REDACT --> PROMPT
    PROMPT --> PROVIDER
    PROVIDER --> VALIDATE
```

---

# 51. External Provider Boundary

All external providers must sit behind adapters.

Examples:

```text
GoogleCalendarAdapter
GitHubAdapter
NotionAdapter
YouTubeAdapter
AIProviderAdapter
FCMAdapter
```

The domain must not depend on provider-specific SDK classes.

---

# 52. Adapter Interface

Conceptually:

```python
class CalendarProvider:
    async def list_events(...): ...
    async def create_event(...): ...
    async def update_event(...): ...
```

Then:

```text
Google Calendar Adapter
```

implements the provider interface.

This keeps external vendor details isolated.

---

# 53. Provider Failure

A provider adapter should translate external errors into internal error types.

Example:

```text
Google 401
 ↓
ExternalAuthenticationExpired

Google 429
 ↓
ExternalRateLimited

Google timeout
 ↓
ExternalUnavailable
```

The domain should not need to understand raw Google SDK exceptions.

---

# 54. Integration Boundary Diagram

```mermaid
flowchart LR

    DOMAIN["Internal Domain"]

    PORT["Provider Interface"]

    ADAPTER["Provider Adapter"]

    SDK["Provider SDK / HTTP"]

    EXTERNAL["External Provider"]

    DOMAIN --> PORT
    PORT --> ADAPTER
    ADAPTER --> SDK
    SDK --> EXTERNAL

    EXTERNAL --> SDK
    SDK --> ADAPTER
    ADAPTER --> PORT
    PORT --> DOMAIN
```

---

# 55. API Router Boundary

Routers are outside the domain.

They translate:

```text
HTTP
```

into:

```text
application commands/queries
```

and translate results back into:

```text
HTTP responses
```

Routers should not know internal implementation details.

---

# 56. Router Dependency Rule

A router may depend on:

```text
authentication dependency
authorization dependency
schema
application service
response mapper
```

It should not depend directly on:

```text
ORM session
raw SQL
AI provider
scheduler internals
```

---

# 57. Application Service Boundary

Application services coordinate business operations.

They may call:

```text
domain functions
repositories
provider adapters
other module public interfaces
```

They should not become:

```text
unstructured business dumping grounds
```

---

# 58. Domain Service Boundary

Domain services contain business logic that:

```text
is deterministic
does not require HTTP
does not require framework state
can be unit tested
```

Examples:

```text
TaskStateMachine
ScheduleValidator
PriorityCalculator
ConstraintEvaluator
GoalStateTransition
```

---

# 59. Repository Boundary

Repositories translate:

```text
application/domain needs
```

into:

```text
database operations
```

Repositories should not decide:

```text
whether a task is important
whether a goal should be completed
whether AI is trustworthy
```

Those are business concerns.

---

# 60. Transaction Coordinator

For multi-module atomic operations, use an application-level coordinator.

Example:

```text
CompleteTaskUseCase
    ↓
transaction
    ├── TaskService operation
    ├── ProgressService operation
    └── Schedule persistence
```

The coordinator should remain focused on the business operation.

---

# 61. Transaction Ownership Diagram

```mermaid
sequenceDiagram

    participant API
    participant UseCase
    participant Task
    participant Progress
    participant Scheduler
    participant DB

    API->>UseCase: CompleteTask
    UseCase->>DB: Begin transaction
    UseCase->>Task: Validate/update
    UseCase->>Progress: Record progress
    UseCase->>Scheduler: Calculate impact
    Scheduler-->>UseCase: Validated schedule
    UseCase->>DB: Persist schedule
    UseCase->>DB: Commit
    DB-->>UseCase: Success
    UseCase-->>API: Result
```

For long-running work, split the operation and use durable jobs/events instead of holding the transaction.

---

# 62. Domain Events

Domain events represent meaningful state changes.

Examples:

```text
GoalCreated
TaskCreated
TaskCompleted
TaskUpdated
DeadlineChanged
AvailabilityChanged
CalendarEventChanged
ScheduleRecalculated
IntegrationConnected
```

Events should contain enough information for consumers without exposing internal ORM state.

---

# 63. Event Ownership

The module that owns the state publishes the event.

Example:

```text
Tasks
 ↓
TaskCompleted
```

not:

```text
Notifications
 ↓
TaskCompleted
```

The consumer does not invent the event.

---

# 64. Event Flow

```mermaid
flowchart LR

    TASK["Tasks Module"]

    EVENT["TaskCompleted"]

    NOTIFY["Notifications"]

    ANALYTICS["Analytics / Progress"]

    RESCHED["Rescheduler"]

    TASK --> EVENT

    EVENT --> NOTIFY
    EVENT --> ANALYTICS
    EVENT --> RESCHED
```

Consumers remain independent of the task module's internal implementation.

---

# 65. Event Reliability

For important persistent events, consider an outbox pattern:

```text
Business transaction
 ↓
state mutation
 +
outbox event
 ↓
commit
 ↓
worker publishes/processes event
```

This prevents:

```text
DB committed
but event lost
```

where reliable asynchronous processing is required.

---

# 66. Outbox Rule

Do not implement a full event platform unless the product actually needs one.

Start with:

```text
direct service calls
+
background jobs
```

and introduce durable events where reliability/decoupling justifies them.

---

# 67. Cross-Module Read Access

A module may request read-only data from another module through:

```text
public query interface
```

Example:

```text
Dashboard
 ↓
TaskQueryService
```

rather than:

```text
Dashboard
 ↓
TaskRepository private SQL
```

---

# 68. Cross-Module Write Access

A module must use the owning module's public mutation interface.

Example:

```text
Timetable Import
 ↓
CalendarService.create_events()
```

not:

```text
Timetable Import
 ↓
INSERT INTO calendar_events
```

---

# 69. Direct Database Access Rule

No business module may bypass the repository boundary to write another module's tables.

Forbidden:

```text
AI → raw SQL → goals
```

Preferred:

```text
AI proposal
 ↓
GoalService
 ↓
GoalRepository
```

---

# 70. Dashboard Write Restriction

Dashboard should generally be read-oriented.

If a dashboard button creates or modifies state:

```text
Dashboard
 ↓
correct domain module
```

Example:

```text
Dashboard → TaskService.complete_task()
```

not:

```text
DashboardService.complete_task()
```

unless the operation is genuinely dashboard-specific.

---

# 71. Notification Write Restriction

Other modules should request notification behavior through:

```text
NotificationService
```

rather than directly inserting notification rows.

Example:

```text
Schedule change
 ↓
NotificationService
 ↓
Notification Repository
```

---

# 72. Audit Write Restriction

Business modules may emit audit events through a controlled audit interface.

Avoid direct scattered:

```sql
INSERT INTO audit_logs
```

throughout the codebase.

Use:

```text
AuditService / AuditRecorder
```

so audit structure remains consistent.

---

# 73. Authentication Boundary

Authentication identity is external to business modules.

Conceptually:

```text
Supabase Auth
      ↓
Authenticated Principal
      ↓
FastAPI
      ↓
Authorization Context
      ↓
Business Module
```

Business modules should consume the authenticated principal rather than implement authentication themselves.

---

# 74. Authorization Boundary

Authorization may be implemented through:

```text
FastAPI authorization dependencies
+
service-level ownership checks
+
Supabase RLS
```

The exact combination depends on the operation.

Defense in depth is required.

---

# 75. User Ownership Context

A request should carry a trusted authenticated identity:

```text
current_user
```

The module derives ownership from that identity.

Do not trust arbitrary:

```text
user_id
```

from request body for authorization.

---

# 76. Multi-Tenant Boundary

All tenant-owned data must be scoped.

Conceptually:

```text
Authenticated User
        ↓
Tenant/User Scope
        ↓
Module Repository
        ↓
Query Filter / RLS
```

This must be automatic and difficult to accidentally bypass.

---

# 77. RLS Boundary

Supabase PostgreSQL RLS provides database-level defense in depth.

However:

```text
RLS ≠ excuse to remove application authorization.
```

The backend still validates:

```text
operation
resource ownership
business authorization
```

---

# 78. Service Role Boundary

Service-role database access is privileged.

If used:

```text
backend only
```

and never:

```text
Flutter
client
AI prompt
logs
external provider
```

---

# 79. Module Test Isolation

A module's unit tests should be able to run without:

```text
Flutter
Google API
real AI provider
production database
```

Use:

```text
mock/fake adapters
test database
deterministic fixtures
```

where appropriate.

---

# 80. Contract Tests

Cross-module contracts require tests such as:

```text
TaskService.complete_task()
 → expected Progress input

Scheduler
 → expected Task representation

Calendar
 → expected event representation

AI
 → expected proposal schema
```

This protects module boundaries during refactoring.

---

# 81. Boundary Test Categories

For each module test:

```text
1. Happy path
2. Validation failure
3. Authorization failure
4. Not found
5. Conflict
6. Dependency failure
7. Transaction rollback
8. Concurrency where relevant
9. Idempotency where relevant
10. Regression cases
```

---

# 82. Security Boundary Tests

Test:

```text
user A cannot access user B's resource
```

for every important module.

Examples:

```text
Goal
Task
Roadmap
Resource
Calendar Event
Schedule Block
Notification
Integration
File
Progress
```

---

# 83. Performance Boundary Tests

Test expensive modules separately.

Especially:

```text
Scheduler
Rescheduler
AI
Timetable Import
Dashboard aggregation
large task/resource lists
```

Measure:

```text
latency
query count
memory
CPU
external-call count
```

---

# 84. N+1 Boundary Rule

If a module calls another module once per database row:

```text
STOP
```

Review whether:

```text
batch query
join
read model
preloaded context
```

is more appropriate.

---

# 85. Large Dataset Boundary

All list interfaces must define:

```text
pagination
ordering
maximum page size
filter behavior
```

No module should expose unbounded collection retrieval to production API clients.

---

# 86. Caching Boundary

A module may cache its own derived data.

It must not cache another module's authoritative state as a second source of truth.

If shared caching is required:

```text
cache contract
TTL
invalidation
staleness
ownership
```

must be explicit.

---

# 87. Cache Invalidation Principle

Before adding cache, answer:

```text
When does this become stale?
Who invalidates it?
What happens if invalidation fails?
Can stale data harm a decision?
```

If those answers are unclear, do not cache.

---

# 88. Scheduler Cache Restriction

Do not use stale cached planning inputs for authoritative scheduling unless the system explicitly guarantees freshness.

Scheduler decisions should be based on current authoritative state.

---

# 89. AI Cache Restriction

AI responses may be cached only when:

```text
same context
same user authorization
acceptable staleness
no sensitive leakage
```

The cache must not accidentally expose one user's AI result to another user.

---

# 90. External API Boundary

External API calls must have:

```text
timeout
retry policy
backoff
rate-limit handling
error mapping
logging
```

Retries must be safe.

---

# 91. External Retry Rule

Retry:

```text
transient timeout
temporary provider failure
429 with appropriate backoff
```

Do not retry blindly:

```text
400
401
403
validation errors
permanent not-found
```

unless provider semantics explicitly justify it.

---

# 92. Idempotency Boundary

Any retryable operation that can create external or persistent state should define an idempotency strategy.

Examples:

```text
calendar event creation
notification sending
integration synchronization
file processing
AI job submission
```

---

# 93. File Processing Boundary

File processing should be:

```text
authenticated
authorized
size-limited
type-validated
time-bounded
isolated
observable
```

Potential flow:

```text
Upload
 ↓
File Validation
 ↓
Private Storage
 ↓
Processing Job
 ↓
Parser / OCR / Vision
 ↓
Validated Structured Result
 ↓
Business Module
```

---

# 94. AI Tool Boundary

If AI later receives tools, tools must be explicit.

Bad:

```text
LLM → arbitrary Python
```

Preferred:

```text
LLM
 ↓
structured tool request
 ↓
allowlisted tool
 ↓
authorization
 ↓
validation
 ↓
business service
```

No arbitrary code execution.

---

# 95. Prompt Injection Boundary

Treat all AI-readable content as untrusted.

Examples:

```text
PDF
YouTube metadata
web content
Notion content
timetable text
user-provided notes
```

Untrusted content must not override system-level instructions or security policies.

---

# 96. AI Mutation Boundary

The strongest boundary is:

```text
AI
 ↓
Proposal
 ↓
Validator
 ↓
User confirmation where required
 ↓
Business service
 ↓
Database
```

Never:

```text
AI
 ↓
raw database mutation
```

---

# 97. Module Versioning

Internal module interfaces do not need HTTP versioning.

However, breaking changes should still be treated deliberately.

When changing:

```text
public service method
event schema
shared type
provider interface
```

search all consumers before modifying it.

---

# 98. Agent Search Rule

Before changing a public module interface, an agent must search the entire repository for:

```text
interface name
method name
event name
schema name
repository method
```

Do not rely on assumptions.

---

# 99. Agent Dependency Rule

Before importing another module:

```text
1. Confirm the dependency is allowed.
2. Identify the public interface.
3. Check for an existing abstraction.
4. Check whether the dependency creates a cycle.
5. Add tests for the interaction.
```

---

# 100. Agent Database Rule

An agent must never infer:

```text
table exists
column exists
relationship exists
index exists
```

from memory.

It must inspect:

```text
database models
migrations
schema documentation
existing queries
```

before implementation.

---

# 101. Agent API Rule

An agent must never invent an endpoint.

It must inspect:

```text
API_SPECIFICATION.md
existing router
schemas
tests
```

and update the contract when introducing a new endpoint.

---

# 102. Agent Module Placement Rule

When adding code, ask:

```text
Which module owns this responsibility?
```

If the answer is:

```text
multiple modules
```

stop and identify the actual owner/orchestrator.

---

# 103. Agent Shared Utility Rule

Before creating:

```text
utils.py
helpers.py
common.py
```

search for an existing equivalent.

If the new function is domain-specific, keep it inside the owning module.

---

# 104. Agent Refactor Rule

If the requested feature exposes a boundary violation:

```text
Do not silently add another workaround.
```

Instead:

```text
document issue
identify correct owner
make smallest safe refactor
add regression test
continue
```

---

# 105. Forbidden Dependency Examples

These are architectural violations:

```text
Flutter → PostgreSQL
Flutter → Scheduler internals
Router → SQLAlchemy queries
Router → AI SDK
Task Repository → Google API
Goal Repository → OpenAI/Groq/etc.
Dashboard → raw writes to task table
AI → raw SQL
Scheduler → HTTP request
Scheduler → ORM session
Notifications → task mutation
Integration Adapter → business state mutation without module service
```

---

# 106. Allowed Dependency Examples

These are acceptable:

```text
Router → Service
Service → Domain
Service → Repository
Service → Public module interface
Repository → ORM
Integration Service → Provider Adapter
Timetable Import → CalendarService
Rescheduler → Scheduler
Dashboard → Query interfaces
Jobs → Module Services
AI → validated context
```

---

# 107. Boundary Violation Example

Bad:

```python
# dashboard/service.py

task = session.query(Task).filter(...).first()
task.status = "completed"
session.commit()
```

Why bad:

```text
Dashboard becomes task owner.
Task rules are bypassed.
Audit may be skipped.
Progress may not update.
Rescheduling may not happen.
```

Preferred:

```text
Dashboard
 ↓
TaskService.complete_task()
 ↓
Task domain rules
 ↓
Progress
 ↓
Rescheduler
 ↓
Persistence
```

---

# 108. Another Boundary Violation

Bad:

```text
AI Service
 ↓
UPDATE tasks
```

Why bad:

```text
AI bypasses task rules
authorization context becomes unclear
audit can be bypassed
AI becomes state authority
```

Preferred:

```text
AI
 ↓
Task Proposal
 ↓
Validation
 ↓
TaskService
 ↓
TaskRepository
```

---

# 109. Scheduler Boundary Violation

Bad:

```text
Scheduler
 ↓
TaskRepository.update_status()
```

The scheduler should generally calculate planning outcomes.

Task lifecycle mutations belong to Tasks.

Preferred:

```text
Scheduler
 ↓
Schedule Result
 ↓
Application Orchestrator
 ↓
Task / Schedule services as needed
```

---

# 110. Calendar Boundary Violation

Bad:

```text
Google Adapter
 ↓
direct calendar_events INSERT
```

Preferred:

```text
Google Adapter
 ↓
Normalized Event
 ↓
CalendarService
 ↓
CalendarRepository
```

---

# 111. Integration Boundary Violation

Bad:

```text
TaskService
 ↓
Google SDK
```

Preferred:

```text
TaskService
 ↓
Integration Service / Provider Port
 ↓
Google Adapter
```

Only if the business operation genuinely requires the integration.

---

# 112. Shared Kernel Boundary Diagram

```mermaid
flowchart TB

    subgraph SHARED["Small Shared Kernel"]
        TYPES["IDs / Value Types"]
        TIME["Time Utilities"]
        PAGINATION["Pagination"]
        ERRORS["Common Error Primitives"]
        CONTEXT["Request Context"]
    end

    GOALS["Goals"]
    TASKS["Tasks"]
    SCHEDULE["Scheduling"]
    AI["AI"]
    CAL["Calendar"]

    SHARED --> GOALS
    SHARED --> TASKS
    SHARED --> SCHEDULE
    SHARED --> AI
    SHARED --> CAL

    GOALS -. forbidden business logic .-> SHARED
    TASKS -. forbidden business logic .-> SHARED
    SCHEDULE -. forbidden business logic .-> SHARED
```

The shared kernel must remain small.

---

# 113. Module Boundary Review

Every architecture review should ask:

```text
Who owns this state?
Who owns this rule?
Who owns this mutation?
Who owns this query?
Who owns this external provider?
Who owns this transaction?
Who owns this event?
```

If answers differ between engineers/agents, the boundary is not clear enough.

---

# 114. Boundary Decision Matrix

| Situation | Preferred Mechanism |
|---|---|
| Simple synchronous business dependency | Direct service call |
| Atomic multi-module operation | Application orchestration + transaction |
| Slow independent operation | Background job |
| Multiple asynchronous consumers | Domain/application event |
| External provider | Adapter/port |
| Read aggregation | Query service/read model |
| Planning data | Planning context builder |
| AI suggestion | AI proposal interface |
| Critical mutation | Owning domain service |
| Shared primitive | Small shared kernel |
| Repeated duplicate rule | Move to actual owner |

---

# 115. Boundary Stability

The following boundaries should remain stable even as implementation changes:

```text
HTTP
 ↓
Application
 ↓
Domain
 ↓
Persistence / Provider
```

and:

```text
Feature Ownership
 ↓
Public Interface
 ↓
Controlled Collaboration
```

Packages and frameworks may change.

Responsibilities should not drift casually.

---

# 116. Future Microservice Extraction

A module becomes a realistic extraction candidate only if there is evidence such as:

```text
independent scaling requirement
independent deployment requirement
different operational profile
strong team ownership
high resource isolation requirement
clear data ownership
stable API boundary
```

Potential candidates:

```text
AI
Scheduler
File Processing
Integration Sync
Notification Delivery
```

Extraction is not a goal by itself.

---

# 117. Extraction-Ready Boundary

A module is easier to extract when:

```text
public interface is explicit
dependencies are directional
provider adapters are isolated
database ownership is known
events are explicit
tests are comprehensive
no internal ORM objects leak
```

This is a future benefit, not a V1 requirement.

---

# 118. Anti-Corruption Rule

When integrating a foreign system:

```text
External Representation
        ↓
Adapter
        ↓
Internal Representation
```

Do not allow provider-specific concepts to leak into core domain logic unless the product explicitly needs them.

---

# 119. External Model Example

Bad:

```text
Goal domain stores raw Google Calendar Event object.
```

Preferred:

```text
Google Event
 ↓
GoogleCalendarAdapter
 ↓
CalendarEventDTO
 ↓
CalendarService
 ↓
CalendarEvent domain model
```

---

# 120. Boundary Ownership of Validation

Validation has levels:

```text
API Schema Validation
        ↓
Domain Validation
        ↓
Database Constraints
```

Each layer has a purpose.

Do not rely on only one layer.

---

# 121. Validation Ownership

| Validation | Owner |
|---|---|
| JSON type/format | Pydantic/API |
| Request shape | API |
| Resource ownership | Authorization/Application |
| Task state transition | Tasks domain |
| Schedule conflict | Scheduling domain |
| Calendar consistency | Calendar domain |
| File size/type | Files |
| AI output schema | AI |
| Database uniqueness/FK | PostgreSQL |

---

# 122. Database Constraints as Final Guard

Application validation is not sufficient.

Database should enforce appropriate:

```text
foreign keys
unique constraints
not-null constraints
check constraints where practical
```

This prevents invalid states even if an application path is accidentally wrong.

---

# 123. Boundary Observability

Logs should identify:

```text
module
operation
request_id
user scope
duration
outcome
```

Example:

```text
module=scheduling
operation=recalculate
request_id=...
duration_ms=...
result=success
```

Do not log:

```text
password
token
private prompt
sensitive file content
```

---

# 124. Boundary Metrics

Recommended module metrics:

```text
request count
success/error count
latency
DB query duration
external call duration
job duration
retry count
cache hit/miss
```

Scheduler additionally:

```text
planning duration
tasks considered
slots considered
conflicts
unscheduled effort
```

AI additionally:

```text
request count
provider latency
validation failures
token/cost metrics where available and safe
```

---

# 125. Boundary Failure Isolation

A failure in one module should affect the smallest reasonable surface.

Example:

```text
YouTube unavailable
```

must not prevent:

```text
Task creation
Goal editing
Schedule viewing
```

Similarly:

```text
AI unavailable
```

must not disable:

```text
ordinary CRUD
```

---

# 126. Graceful Degradation

The architecture should degrade in this order:

```text
Optional intelligence/integration failure
        ↓
Feature-specific degraded behavior
        ↓
Core product continues
```

rather than:

```text
One provider failure
        ↓
Entire backend unavailable
```

---

# 127. Module Health

Health endpoints should distinguish:

```text
application alive
```

from:

```text
dependency ready
```

Use:

```text
/health
/ready
```

as defined in `API_SPECIFICATION.md`.

Do not make liveness fail merely because an optional provider is down.

---

# 128. Background Worker Boundary

Workers should share module code with the API process.

Preferred:

```text
FastAPI
   ↓
Application Services
   ↑
Worker
```

Both invoke the same business modules.

Avoid duplicating business logic:

```text
API implementation
+
worker implementation
```

for the same operation.

---

# 129. Job Retry Boundary

Jobs should distinguish:

```text
retryable
non-retryable
```

errors.

Examples:

```text
network timeout → retry
provider 429 → retry with backoff
invalid file → fail
invalid AI schema after bounded retries → fail
authorization revoked → stop and notify
```

---

# 130. Module Migration Strategy

When changing a module's schema:

```text
1. Migration
2. Update repository
3. Update service
4. Update API
5. Update tests
6. Update clients
7. Validate compatibility
```

Do not modify production schema manually.

---

# 131. Boundary Documentation

Every significant architectural change must update:

```text
context.md
```

If the same boundary mistake repeatedly occurs:

```text
repeated bugs.md
```

must capture:

```text
pattern
root cause
correct boundary
prevention
```

---

# 132. Context Example

```text
## [DATE] — Scheduler Boundary

Changed: Scheduler now receives PlanningContext instead of querying repositories directly.
Issue / Root Cause: Scheduling logic was becoming coupled to persistence.
Resolution: Added PlanningContextBuilder and explicit query interfaces.
Affected: Scheduling, Rescheduling, tests.
```

---

# 133. Repeated Bug Example

```text
## Cross-Module Direct Database Mutation

Pattern:
A feature directly updates another module's table.

Root Cause:
Module ownership was bypassed for convenience.

Prevention:
All cross-module mutations must use the owning module's public service interface.
```

---

# 134. Agent Boundary Checklist

Before creating a new backend file:

```text
[ ] Which module owns it?
[ ] Is the responsibility already implemented?
[ ] Does it belong in service/domain/repository/router?
[ ] Does it create a dependency?
[ ] Is that dependency allowed?
[ ] Could it create a cycle?
[ ] Does another module need a public interface?
[ ] Is a shared abstraction actually necessary?
```

---

# 135. Agent Final Boundary Review

Before committing:

```text
[ ] No direct cross-module ORM mutation
[ ] No raw SQL outside repository/data boundary
[ ] No provider SDK inside domain
[ ] No AI direct database mutation
[ ] No scheduler DB access
[ ] No duplicate business rule
[ ] No circular dependency
[ ] No giant utils/common module
[ ] Public interfaces are explicit
[ ] Tests cover module interaction
[ ] Authorization is preserved
[ ] Transactions are correct
```

---

# 136. Definition of Done

A modular-monolith change is architecturally complete only when:

```text
✓ Ownership is explicit
✓ Dependency is justified
✓ Public interface is clear
✓ No circular dependency
✓ No cross-module table mutation
✓ Domain rules remain in owning module
✓ External provider is isolated
✓ Transaction boundary is intentional
✓ Authorization is preserved
✓ Errors are mapped correctly
✓ Tests cover the boundary
✓ Performance impact reviewed
✓ Security impact reviewed
✓ Observability exists where needed
✓ context.md updated
✓ repeated bugs.md updated if applicable
✓ final diff reviewed
✓ Git workflow followed
```

---

# 137. Frozen Architectural Rules

The following rules are considered baseline invariants:

```text
1. One authoritative owner per business state.
2. Modules collaborate through explicit interfaces.
3. Cross-module writes go through the owning module.
4. Cross-module reads use public query interfaces where practical.
5. Routers never own business logic.
6. Repositories never own business decisions.
7. Domain logic never depends on HTTP.
8. Domain logic never depends directly on provider SDKs.
9. Scheduler never directly queries PostgreSQL.
10. AI never directly mutates authoritative state.
11. Dashboard never becomes a hidden business owner.
12. Integration adapters never bypass domain services.
13. Jobs invoke existing application capabilities.
14. Shared kernel stays small.
15. No circular module dependencies.
16. No arbitrary global state.
17. No giant utility modules.
18. No provider-specific types in core domain.
19. No long-running external calls inside DB transactions.
20. PostgreSQL remains the persistent source of truth.
```

---

# 138. Final Boundary Diagram

```mermaid
flowchart TB

    CLIENT["Flutter"]

    subgraph EDGE["FastAPI Edge"]
        ROUTER["Routers"]
        AUTH["Auth / Authorization"]
        VALIDATE["Validation"]
    end

    subgraph MODULES["Modular Monolith"]
        subgraph DOMAIN["Domain Modules"]
            PROFILE["Profile"]
            GOALS["Goals"]
            ROADMAPS["Roadmaps"]
            RESOURCES["Resources"]
            TASKS["Tasks"]
            AVAIL["Availability"]
            CALENDAR["Calendar"]
            TARGETS["Weekly Targets"]
            PROGRESS["Progress"]
            NOTIFICATIONS["Notifications"]
        end

        subgraph PLANNING["Planning Intelligence"]
            SCHED["Scheduler"]
            RESCHED["Rescheduler"]
            AI["AI"]
        end

        subgraph SUPPORT["Support"]
            FILES["Files"]
            IMPORT["Timetable Import"]
            INTEGRATIONS["Integrations"]
            DASH["Dashboard"]
            JOBS["Jobs"]
            AUDIT["Audit"]
        end
    end

    subgraph DATA["Infrastructure"]
        REPOS["Repositories"]
        DB[("PostgreSQL")]
        STORAGE["Object Storage"]
    end

    subgraph EXTERNAL["External Providers"]
        GOOGLE["Google"]
        GITHUB["GitHub"]
        NOTION["Notion"]
        YOUTUBE["YouTube"]
        LLM["AI Provider"]
        FCM["FCM"]
    end

    CLIENT --> ROUTER
    ROUTER --> AUTH
    AUTH --> VALIDATE

    VALIDATE --> DOMAIN
    VALIDATE --> PLANNING
    VALIDATE --> SUPPORT

    DOMAIN --> REPOS
    PLANNING --> REPOS
    SUPPORT --> REPOS

    REPOS --> DB
    FILES --> STORAGE

    INTEGRATIONS --> GOOGLE
    INTEGRATIONS --> GITHUB
    INTEGRATIONS --> NOTION
    INTEGRATIONS --> YOUTUBE

    AI --> LLM
    NOTIFICATIONS --> FCM

    JOBS --> AI
    JOBS --> IMPORT
    JOBS --> INTEGRATIONS
    JOBS --> NOTIFICATIONS

    AUDIT -.-> DB
```

---

# 139. Final Architecture Principle

> **A module owns its state and rules; other modules request capabilities through explicit interfaces.**

Therefore:

```text
OWN
 ↓
EXPOSE SMALL INTERFACE
 ↓
COLLABORATE
 ↓
NEVER BYPASS OWNER
```

The backend should remain easy for a human developer and an AI agent to reason about.

When a new feature is requested, the first architectural question is:

> **Which module owns the new behavior?**

The second is:

> **Which existing module capabilities should it consume rather than reimplement?**

The third is:

> **Does the change introduce a dependency that makes the architecture less coherent?**

Only after those questions are answered should implementation begin.

---

# 140. Architecture North Star

```text
                MODULAR MONOLITH
                       │
          ┌────────────┼────────────┐
          ▼            ▼            ▼
       DOMAIN       INTELLIGENCE   SUPPORT
          │            │            │
          └────────────┼────────────┘
                       ▼
              EXPLICIT INTERFACES
                       │
          ┌────────────┼────────────┐
          ▼            ▼            ▼
      DATABASE      PROVIDERS      JOBS
          │            │            │
          └────────────┼────────────┘
                       ▼
                 OBSERVE / AUDIT
```

The target is not maximum abstraction.

The target is:

```text
CLEAR OWNERSHIP
+
LOW COUPLING
+
HIGH COHESION
+
EXPLICIT CONTRACTS
+
SECURE BOUNDARIES
+
TESTABLE MODULES
+
MINIMAL UNNECESSARY CODE
```

This boundary specification is the contract that subsequent database, UML, workflow, security, deployment, and implementation documents must preserve.
