# 05 — Backend Module Architecture

## Adaptive Personal Planning System

**Document type:** Architecture — Backend Module Boundaries  
**Diagram ID:** A05  
**Status:** Baseline backend module architecture  
**Depends on:** `01-system-context.md`, `02-high-level-system-architecture.md`, `03-low-level-backend-architecture.md`, `04-flutter-architecture.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`  
**Purpose:** Define the business-module boundaries of the FastAPI modular monolith, ownership of responsibilities, allowed dependencies, cross-module communication, transaction boundaries, domain rules, scheduler authority, AI boundaries, integration boundaries, and production-grade implementation rules.

---

# 1. Purpose

This document answers:

> **Which backend module owns which responsibility, how do modules communicate, and how do we prevent the modular monolith from becoming a tightly coupled codebase?**

The backend is intentionally a:

> **Modular monolith with explicit business boundaries.**

It is one deployable FastAPI application, but internally it behaves like a collection of well-defined modules.

The goal is:

```text
One deployment
+
Clear ownership
+
Controlled dependencies
+
Independent testing
+
Explicit data access
+
Future extraction capability
```

This architecture does **not** mean each module becomes a microservice.

---

# 2. Backend Architectural Model

```text
HTTP Request
    ↓
API Router
    ↓
Authentication
    ↓
Authorization
    ↓
Request Validation
    ↓
Application Service
    ↓
Domain Logic
    ↓
Repository / Provider Adapter
    ↓
Database / External Provider
```

The business module sits primarily around:

```text
Application Service
+
Domain Rules
+
Repository
+
Schemas
```

---

# 3. Module Inventory

The backend baseline contains these modules:

```text
1. Profile
2. Goals
3. Roadmaps
4. Resources
5. Tasks
6. Availability
7. Calendar
8. Weekly Targets
9. Progress
10. Notifications
11. Scheduling
12. Dynamic Rescheduling
13. AI
14. Timetable Import
15. Files
16. Integrations
17. Dashboard
18. Audit
19. Background Jobs
20. Platform / Health
```

Some modules are closely related but remain logically distinct because their responsibilities differ.

---

# 4. Module Ownership Matrix

| Module | Owns | Must Not Own |
|---|---|---|
| Profile | User profile/preferences | Authentication identity |
| Goals | Goal lifecycle and goal state | Scheduling |
| Roadmaps | Roadmap structure/items | Actual schedule |
| Resources | Learning/resource metadata | User progress interpretation |
| Tasks | Task lifecycle and effort | Schedule generation |
| Availability | Availability rules | Task prioritization |
| Calendar | Calendar events and fixed commitments | Scheduling algorithm |
| Weekly Targets | Weekly target definitions | Final daily schedule |
| Progress | Completion/progress records | Goal creation |
| Notifications | Notification intent/delivery state | Core business decisions |
| Scheduling | Schedule generation | AI interpretation |
| Rescheduling | Recalculation after change | Raw task CRUD |
| AI | AI orchestration/proposals | Direct authoritative mutation |
| Timetable Import | Timetable extraction/validation workflow | General calendar ownership |
| Files | Secure file lifecycle | Business interpretation |
| Integrations | External provider connections | Core product state ownership |
| Dashboard | Read-oriented aggregation | Owning source entities |
| Audit | Audit records | Business decisions |
| Jobs | Background execution | Domain ownership |
| Platform | Cross-cutting infrastructure | Feature business rules |

---

# 5. Module Boundary Principle

Every responsibility should have one obvious owner.

If a rule could reasonably belong to:

```text
Task module
or
Scheduler module
```

the architecture must explicitly decide which module owns it.

Do not implement the same rule in both.

---

# 6. Source-of-Truth Ownership

```mermaid
flowchart TB

    PROFILE["Profile Module"]
    GOALS["Goals Module"]
    ROADMAPS["Roadmaps Module"]
    RESOURCES["Resources Module"]
    TASKS["Tasks Module"]
    AVAIL["Availability Module"]
    CALENDAR["Calendar Module"]
    TARGETS["Weekly Targets Module"]
    PROGRESS["Progress Module"]

    SCHED["Scheduling Module"]
    RESCHED["Dynamic Rescheduling"]

    AI["AI Module"]

    DB[("PostgreSQL")]

    PROFILE --> DB
    GOALS --> DB
    ROADMAPS --> DB
    RESOURCES --> DB
    TASKS --> DB
    AVAIL --> DB
    CALENDAR --> DB
    TARGETS --> DB
    PROGRESS --> DB

    SCHED --> DB
    RESCHED --> SCHED

    AI -. "proposals / extraction" .-> GOALS
    AI -. "proposals / extraction" .-> ROADMAPS
    AI -. "assistance" .-> TASKS
```

The database stores authoritative product state.

The scheduler owns schedule decisions.

AI does not become the source of truth.

---

# 7. Modular Monolith

The backend is deployed as one application:

```text
FastAPI Application
│
├── Profile
├── Goals
├── Roadmaps
├── Resources
├── Tasks
├── Availability
├── Calendar
├── Weekly Targets
├── Progress
├── Notifications
├── Scheduling
├── Rescheduling
├── AI
├── Timetable Import
├── Files
├── Integrations
├── Dashboard
├── Audit
└── Jobs
```

This gives the team:

```text
simple deployment
simple local development
shared transaction capability
low operational complexity
strong module boundaries
```

without prematurely introducing distributed-system complexity.

---

# 8. Internal Module Structure

Each business module should normally contain:

```text
module/
├── router.py
├── schemas.py
├── service.py
├── domain.py
├── repository.py
├── models.py
└── tests/
```

Not every module needs every file.

Do not create empty layers merely to satisfy a template.

---

# 9. Module Dependency Model

```mermaid
flowchart LR

    PROFILE["Profile"]
    GOALS["Goals"]
    ROADMAPS["Roadmaps"]
    RESOURCES["Resources"]
    TASKS["Tasks"]
    AVAIL["Availability"]
    CAL["Calendar"]
    TARGETS["Weekly Targets"]
    PROGRESS["Progress"]

    SCHED["Scheduling"]
    RESCHED["Rescheduling"]

    AI["AI"]
    IMPORT["Timetable Import"]
    FILES["Files"]
    INTEGRATIONS["Integrations"]
    NOTIFY["Notifications"]
    DASH["Dashboard"]
    AUDIT["Audit"]
    JOBS["Jobs"]

    PROFILE --> GOALS
    PROFILE --> TASKS
    PROFILE --> AVAIL
    PROFILE --> CAL

    GOALS --> ROADMAPS
    ROADMAPS --> RESOURCES
    ROADMAPS --> TASKS

    TASKS --> PROGRESS
    GOALS --> PROGRESS
    ROADMAPS --> PROGRESS

    AVAIL --> SCHED
    CAL --> SCHED
    TASKS --> SCHED
    TARGETS --> SCHED
    GOALS --> SCHED
    PROGRESS --> RESCHED

    TASKS --> RESCHED
    CAL --> RESCHED
    AVAIL --> RESCHED
    TARGETS --> RESCHED

    SCHED --> RESCHED

    AI --> GOALS
    AI --> ROADMAPS
    AI --> TASKS
    AI --> SCHED

    IMPORT --> CAL
    IMPORT --> AVAIL

    FILES --> IMPORT
    INTEGRATIONS --> CAL
    INTEGRATIONS --> PROFILE

    JOBS --> AI
    JOBS --> IMPORT
    JOBS --> INTEGRATIONS
    JOBS --> NOTIFY

    DASH --> GOALS
    DASH --> TASKS
    DASH --> ROADMAPS
    DASH --> PROGRESS
    DASH --> SCHED

    AUDIT -.-> PROFILE
    AUDIT -.-> GOALS
    AUDIT -.-> TASKS
    AUDIT -.-> SCHED
```

The graph represents logical ownership/dependency, not necessarily direct Python imports.

---

# 10. Dependency Direction

A module may depend on another module only for a justified business capability.

Preferred:

```text
Tasks → Roadmaps
Tasks → Goals
Scheduling → Tasks
Scheduling → Availability
Scheduling → Calendar
```

Avoid circular dependencies:

```text
A → B
B → A
```

If a cycle appears, introduce:

```text
shared domain abstraction
application-level orchestration
domain event
read model
```

instead of allowing uncontrolled imports.

---

# 11. Profile Module

## Responsibility

The Profile module owns user-facing profile/application preferences.

Examples:

```text
display name
timezone
locale
planning preferences
notification preferences
focus preferences
personal settings
```

Authentication identity remains owned by Supabase Auth.

---

# 12. Profile Boundaries

Profile may expose:

```text
get profile
update profile
get preferences
update preferences
```

Profile must not:

```text
create schedules
modify tasks
perform OAuth
manage Supabase service credentials
```

---

# 13. Goals Module

The Goals module owns:

```text
goal creation
goal update
goal deletion
goal lifecycle
goal metadata
goal status
goal deadlines
goal relationships
```

A goal describes:

> **What the user wants to achieve.**

A goal does not directly define the daily schedule.

---

# 14. Goal Lifecycle

Example:

```text
Draft
 ↓
Active
 ↓
Paused
 ↓
Completed
```

Additional states may be introduced if required.

State transitions must be explicit.

---

# 15. Goals and Scheduling

The Goals module provides scheduling-relevant information such as:

```text
priority
deadline
importance
estimated scope
```

The Scheduling module decides how that information affects actual schedule generation.

This separation prevents goal CRUD code from becoming a scheduler.

---

# 16. Roadmaps Module

The Roadmaps module owns:

```text
roadmap
roadmap items
ordering
dependencies
milestones
completion state
roadmap structure
```

A roadmap describes:

> **What needs to happen to achieve a larger objective.**

It is not the calendar.

---

# 17. Roadmap Hierarchy

Conceptually:

```text
Goal
 ↓
Roadmap
 ↓
Roadmap Item
 ↓
Task
```

Not every roadmap item must immediately become a task.

The transformation must be deliberate.

---

# 18. Resources Module

Resources represent learning/support material.

Examples:

```text
YouTube video
article
documentation
course
PDF
GitHub repository
book
external URL
```

The module owns resource metadata.

It does not own:

```text
YouTube authentication
task scheduling
learning progress
```

---

# 19. Tasks Module

The Tasks module owns task lifecycle.

Task data may include:

```text
title
description
goal_id
roadmap_item_id
priority
original_estimate
remaining_effort
deadline
status
metadata
```

Task state is authoritative in PostgreSQL.

---

# 20. Task Responsibilities

Tasks module handles:

```text
create
read
update
delete
complete
pause
resume
skip
effort update
deadline update
priority update
```

It does not generate schedules.

---

# 21. Task Effort Model

The architecture distinguishes:

```text
original estimate
remaining effort
actual effort
```

This enables adaptive planning.

Example:

```text
Original estimate = 120 minutes
Actual completed = 45 minutes
Remaining = 75 minutes
```

The scheduler consumes the remaining effort rather than blindly trusting the original estimate.

---

# 22. Availability Module

Availability defines when the user can reasonably work.

Examples:

```text
available hours
blocked hours
recurring availability
preferred study windows
focus windows
```

Availability is not itself a schedule.

---

# 23. Hard vs Soft Availability

The module must distinguish:

```text
Hard constraints
```

from:

```text
Soft preferences
```

Example:

```text
Class 10:00–12:00
= hard constraint

Prefer studying after 7 PM
= soft preference
```

The scheduler interprets these constraints.

---

# 24. Calendar Module

Calendar owns:

```text
calendar events
fixed commitments
internal calendar representation
external-calendar synchronization representation
```

Examples:

```text
class
meeting
appointment
exam
event
```

A calendar event can be a hard scheduling constraint.

---

# 25. Calendar vs Schedule

These must remain distinct.

```text
Calendar Event
= commitment / event

Schedule Block
= planned work allocation
```

Example:

```text
Calendar:
10:00–12:00 Class

Schedule:
14:00–15:00 Data Structures
15:15–16:00 ML Practice
```

---

# 26. Weekly Targets Module

Weekly targets define intended weekly output.

Examples:

```text
complete 5 tasks
study 8 hours
finish roadmap milestone
complete 3 lessons
```

Targets are planning inputs.

They are not necessarily direct schedule blocks.

---

# 27. Progress Module

Progress records actual behavior.

Examples:

```text
task completion
partial completion
actual effort
streak/activity information
weekly completion
goal progress
roadmap progress
```

Progress should represent observed behavior rather than assumptions.

---

# 28. Progress and Personalization

Progress can become input for adaptive planning.

Example:

```text
Expected effort: 60 min
Actual effort: 95 min
```

The system may learn that future similar work requires more capacity.

The adjustment mechanism must remain explainable.

---

# 29. Notification Module

The Notification module owns:

```text
notification intent
notification records
delivery state
read/unread state
notification preferences integration
```

It does not decide:

```text
whether a task should exist
whether a goal should change
how the schedule should be calculated
```

---

# 30. Scheduling Module

Scheduling is one of the core intelligence modules.

It owns:

```text
planning context
constraint evaluation
task prioritization
slot suitability
allocation
schedule generation
schedule validation
schedule explanations
```

The scheduler produces:

```text
Schedule Blocks
```

---

# 31. Scheduler Inputs

The scheduler may consume:

```text
profile/timezone
goals
roadmaps
tasks
remaining effort
deadlines
priorities
availability
calendar events
weekly targets
existing schedule state
progress-derived information
```

---

# 32. Scheduler Output

The scheduler produces:

```text
schedule blocks
```

with information such as:

```text
task
start
end
duration
reason/context
planning metadata
```

The generated schedule must be validated before becoming authoritative.

---

# 33. Scheduler Pipeline

```mermaid
flowchart TB

    CONTEXT["Planning Context"]

    HARD["Hard Constraint Validation"]

    PRIORITY["Task Prioritization"]

    SLOTS["Candidate Slot Generation"]

    SUITABILITY["Slot Suitability"]

    ALLOCATOR["Effort Allocation"]

    VALIDATOR["Schedule Validator"]

    EXPLAIN["Explanation Builder"]

    OUTPUT["Validated Schedule"]

    CONTEXT --> HARD
    HARD --> PRIORITY
    PRIORITY --> SLOTS
    SLOTS --> SUITABILITY
    SUITABILITY --> ALLOCATOR
    ALLOCATOR --> VALIDATOR

    VALIDATOR -->|Valid| EXPLAIN
    VALIDATOR -->|Invalid| SLOTS

    EXPLAIN --> OUTPUT
```

---

# 34. Hard Constraint Rules

The scheduler must never intentionally violate hard constraints.

Examples:

```text
fixed calendar event
blocked availability
invalid date/time
task dependency violation
deadline impossibility
locked schedule block where applicable
```

If no valid schedule exists:

```text
Do not silently violate constraints.
```

Instead:

```text
return conflict / partial-plan explanation
```

---

# 35. Scheduling Authority

The authoritative scheduling flow is:

```text
Backend Scheduler
      ↓
Validate
      ↓
Persist
      ↓
Flutter displays
```

Not:

```text
Flutter calculates
      ↓
Backend trusts
```

---

# 36. Dynamic Rescheduling Module

Dynamic Rescheduling owns recalculation triggered by changes.

Triggers may include:

```text
missed task
partial completion
new task
deadline change
availability change
calendar conflict
task cancellation
priority change
schedule disruption
```

---

# 37. Rescheduling Pipeline

```mermaid
flowchart TB

    EVENT["Planning Change"]

    DETECT["Change Detection"]

    SNAPSHOT["Current Planning State"]

    INVALIDATE["Invalidate Affected Schedule"]

    RECALCULATE["Scheduler Recalculation"]

    VALIDATE["Schedule Validation"]

    PERSIST["Persist New Schedule"]

    NOTIFY["Notification / Explanation"]

    EVENT --> DETECT
    DETECT --> SNAPSHOT
    SNAPSHOT --> INVALIDATE
    INVALIDATE --> RECALCULATE
    RECALCULATE --> VALIDATE
    VALIDATE --> PERSIST
    PERSIST --> NOTIFY
```

---

# 38. Rescheduling Does Not Duplicate Scheduling

Dynamic Rescheduling must reuse the Scheduling module.

Bad:

```text
Scheduling algorithm
+
different rescheduling algorithm
```

Preferred:

```text
Rescheduler
    ↓
build changed context
    ↓
Scheduling engine
    ↓
validate
    ↓
persist
```

---

# 39. AI Module

The AI module owns:

```text
AI provider orchestration
prompt/context preparation
structured extraction
proposal generation
AI output validation
AI explanation
AI interaction records
```

AI does not own authoritative application state.

---

# 40. AI Boundary

AI may propose:

```text
goal structure
roadmap
task decomposition
resource suggestions
planning explanations
schedule explanation
```

AI must not bypass:

```text
validation
authorization
business rules
scheduler authority
user confirmation
```

where confirmation is required.

---

# 41. AI Output Pipeline

```mermaid
flowchart LR

    USER["User Request"]

    CONTEXT["Minimal Relevant Context"]

    AI["AI Provider"]

    PARSE["Structured Output Parsing"]

    VALIDATE["Schema + Business Validation"]

    PROPOSAL["Validated Proposal"]

    CONFIRM["User Confirmation"]

    MUTATION["Authorized Backend Mutation"]

    DB[("PostgreSQL")]

    USER --> CONTEXT
    CONTEXT --> AI
    AI --> PARSE
    PARSE --> VALIDATE
    VALIDATE --> PROPOSAL
    PROPOSAL --> CONFIRM
    CONFIRM --> MUTATION
    MUTATION --> DB
```

---

# 42. Timetable Import Module

Timetable import owns the workflow:

```text
file received
 ↓
file validation
 ↓
OCR / vision extraction
 ↓
structured timetable
 ↓
schema validation
 ↓
conflict validation
 ↓
user confirmation
 ↓
calendar/availability mutation
```

It does not become the permanent owner of calendar events.

---

# 43. Files Module

The Files module owns:

```text
upload lifecycle
metadata
storage paths
file access authorization
signed access
deletion
processing status
```

Files may be used by:

```text
AI
Timetable Import
Resources
```

but those modules should not independently implement storage security.

---

# 44. Integration Module

The Integrations module owns external connections.

Examples:

```text
Google Calendar
GitHub
Notion
YouTube
```

Responsibilities:

```text
OAuth flow coordination
token references
provider adapters
connection state
sync state
disconnect
reconnect
```

---

# 45. Integration Boundary

External provider data must be translated into internal models.

Do not spread provider-specific SDK types throughout the domain.

Preferred:

```text
Provider Adapter
    ↓
Internal DTO
    ↓
Application Service
    ↓
Domain
```

---

# 46. GitHub Integration

GitHub activity may provide evidence of activity.

It must not automatically be interpreted as:

```text
learning completed
task completed
goal completed
```

without an explicit product rule.

---

# 47. Notion Integration

Notion remains optional.

The backend source of truth remains PostgreSQL.

Notion must not become an uncontrolled alternate database.

---

# 48. YouTube Integration

YouTube integration may provide:

```text
video metadata
resource discovery
resource references
```

It does not own resource state.

---

# 49. Google Calendar Integration

Google Calendar synchronization should map external events into the internal calendar representation.

Conceptually:

```text
Google Calendar
      ↓
Provider Adapter
      ↓
Normalized Event
      ↓
Calendar Module
      ↓
PostgreSQL
```

The internal calendar model remains the application's scheduling input.

---

# 50. Dashboard Module

Dashboard is primarily a read-oriented aggregation module.

It may compose:

```text
goals
tasks
roadmaps
progress
weekly targets
schedule
notifications
```

It should not become the owner of these entities.

---

# 51. Dashboard Architecture

```mermaid
flowchart TB

    DASH["Dashboard Service"]

    GOALS["Goals Repository"]
    TASKS["Tasks Repository"]
    ROADMAPS["Roadmaps Repository"]
    PROGRESS["Progress Repository"]
    TARGETS["Targets Repository"]
    SCHEDULE["Schedule Repository"]

    VIEW["Dashboard Read Model / Response"]

    DASH --> GOALS
    DASH --> TASKS
    DASH --> ROADMAPS
    DASH --> PROGRESS
    DASH --> TARGETS
    DASH --> SCHEDULE

    GOALS --> VIEW
    TASKS --> VIEW
    ROADMAPS --> VIEW
    PROGRESS --> VIEW
    TARGETS --> VIEW
    SCHEDULE --> VIEW
```

Dashboard should avoid creating unnecessary duplicate persistent state.

---

# 52. Audit Module

Audit records security- and business-relevant actions.

Examples:

```text
authentication-related events where appropriate
critical mutations
integration connection changes
schedule overrides
AI-approved mutations
administrative actions
```

Audit records should be append-oriented.

Do not use audit logs as the main product database.

---

# 53. Background Jobs Module

Background jobs own execution infrastructure.

Examples:

```text
AI extraction
file processing
integration sync
notification delivery
analytics aggregation
cleanup
scheduled maintenance
```

Jobs execute business capabilities owned by other modules.

They do not steal ownership.

---

# 54. Job Ownership

Bad:

```text
JobService contains all business logic.
```

Preferred:

```text
Job Dispatcher
    ↓
Job Handler
    ↓
Correct Module Service
```

Example:

```text
Timetable Job
 ↓
TimetableImportService
```

not:

```text
Timetable Job
 ↓
custom database logic
 ↓
custom OCR logic
 ↓
custom calendar mutation
```

---

# 55. Cross-Module Orchestration

When one user action requires multiple modules, orchestration belongs at the application-service/use-case level.

Example:

```text
Complete Task
 ↓
Task Service
 ↓
Progress Service
 ↓
Rescheduling Service
 ↓
Notification Service
```

Each module retains its own responsibility.

---

# 56. Transaction Boundaries

A transaction should be as small as practical.

If one user action changes multiple authoritative records:

```text
begin transaction
 ↓
validate
 ↓
perform required mutations
 ↓
commit
```

External API calls should generally not remain open inside long database transactions.

---

# 57. External Calls and Transactions

Avoid:

```text
BEGIN DB TRANSACTION
 ↓
call Google API
 ↓
call AI provider
 ↓
wait 10 seconds
 ↓
UPDATE DB
 ↓
COMMIT
```

Prefer:

```text
validate local state
 ↓
short DB transaction
 ↓
commit local state
 ↓
external operation
 ↓
reconcile result
```

or use a deliberate job/outbox pattern where appropriate.

---

# 58. Concurrency

Critical schedule/task mutations should account for concurrent requests.

Examples:

```text
two devices completing the same task
schedule recalculated twice
two schedule blocks moved simultaneously
deadline changed during recalculation
```

Use:

```text
transactions
optimistic concurrency
version fields
row locking
idempotency
```

where appropriate.

---

# 59. Module-Level Authorization

Every module must enforce ownership/authorization.

Never assume:

```text
authenticated = authorized
```

The backend must verify that the authenticated user can access the requested resource.

---

# 60. IDOR / BOLA Prevention

Every resource access must be scoped to the authenticated tenant/user.

Bad:

```text
GET /tasks/{task_id}
```

with only:

```text
task_id exists
```

Preferred:

```text
task_id
+
authenticated user ownership
```

The exact authorization mechanism must align with Supabase RLS and backend authorization.

---

# 61. Database Access

Modules access PostgreSQL through repositories.

Preferred:

```text
Service
 ↓
Repository
 ↓
SQLAlchemy
 ↓
PostgreSQL
```

Avoid:

```text
Router
 ↓
raw SQL
```

and:

```text
Flutter
 ↓
database
```

---

# 62. Repository Ownership

A repository should primarily query its module's data.

Example:

```text
TaskRepository
= task queries

GoalRepository
= goal queries
```

A repository may support carefully defined cross-module read requirements, but this should not become uncontrolled database access.

---

# 63. Cross-Module Queries

For complex read aggregation:

```text
Dashboard
Analytics
Scheduler context
```

use:

```text
dedicated query service
read model
composed repositories
optimized query
```

Do not force one business repository to become a universal data-access layer.

---

# 64. Scheduler Planning Context

The scheduler should receive a deliberate planning context rather than querying the database indiscriminately.

Conceptually:

```text
PlanningContext
├── User settings
├── Timezone
├── Goals
├── Tasks
├── Dependencies
├── Availability
├── Calendar events
├── Weekly targets
├── Existing schedule
└── Relevant progress
```

The context should contain only data needed for the planning operation.

---

# 65. Planning Context Builder

A dedicated builder/service may assemble:

```text
PlanningContext
```

from repositories.

This keeps the scheduler algorithm independent from raw database access.

---

# 66. Scheduler Isolation

The scheduling algorithm should be isolated behind an interface.

Conceptually:

```text
SchedulerInterface
       ↑
       │
 ┌─────┴─────────┐
 │               │
Heuristic V1   OR-Tools Later
```

This allows the scheduling engine to evolve without rewriting API/business modules.

---

# 67. Scheduler Versioning

If scheduler behavior changes materially, consider tracking:

```text
algorithm version
planning timestamp
input snapshot/reference
```

when required for debugging and reproducibility.

---

# 68. Schedule Persistence

Generated schedules should be persisted only after validation.

```text
Generate
 ↓
Validate
 ↓
Conflict Check
 ↓
Persist
```

Never:

```text
Generate
 ↓
Persist immediately
 ↓
discover conflict
```

---

# 69. Schedule Explainability

The scheduler should be able to provide safe explanations such as:

```text
Scheduled before deadline
Prioritized because of higher urgency
Placed in available focus window
Moved because a calendar event conflicted
```

Do not expose internal implementation details that are meaningless to users.

---

# 70. Module Events

When asynchronous decoupling becomes useful, modules may emit domain/application events.

Examples:

```text
TaskCompleted
TaskUpdated
DeadlineChanged
AvailabilityChanged
CalendarEventChanged
ScheduleInvalidated
IntegrationConnected
```

Events should be explicit and versionable.

---

# 71. Event Rule

Do not introduce an event bus for every operation.

Use direct service calls when:

```text
operation is local
transactional
simple
synchronous
```

Use events/jobs when:

```text
work is asynchronous
slow
retryable
loosely coupled
```

---

# 72. Notification Trigger Example

```mermaid
sequenceDiagram

    participant User
    participant Task as Task Service
    participant Progress as Progress Service
    participant Reschedule as Rescheduling Service
    participant Jobs as Job Dispatcher
    participant Notification as Notification Service
    participant FCM

    User->>Task: Complete task
    Task->>Progress: Record completion
    Progress-->>Task: Progress updated
    Task->>Reschedule: Recalculate affected schedule
    Reschedule-->>Task: Schedule result
    Task->>Jobs: Enqueue notification if required
    Jobs->>Notification: Process notification
    Notification->>FCM: Deliver push
```

---

# 73. AI + Module Interaction

AI should communicate with business modules through explicit interfaces.

Example:

```text
AI extracts roadmap
 ↓
Validated Roadmap Proposal
 ↓
Roadmap Service
 ↓
Business validation
 ↓
User confirmation
 ↓
Persistence
```

Not:

```text
AI
 ↓
raw SQL
```

---

# 74. AI and Scheduler Interaction

AI may assist with:

```text
explanation
task decomposition
planning suggestions
user intent interpretation
```

The scheduler remains authoritative for:

```text
actual schedule generation
constraint validation
schedule persistence
```

---

# 75. Timetable Import + Calendar Interaction

```mermaid
sequenceDiagram

    actor User
    participant API as FastAPI
    participant Files as File Service
    participant Import as Timetable Import
    participant Vision as OCR / Vision
    participant Validator as Validator
    participant Calendar as Calendar Service
    participant DB as PostgreSQL

    User->>API: Upload timetable
    API->>Files: Validate/store file
    Files-->>API: File reference
    API->>Import: Start extraction
    Import->>Vision: Extract timetable
    Vision-->>Import: Structured candidates
    Import->>Validator: Validate candidates
    Validator-->>Import: Validated preview
    Import-->>API: Preview
    API-->>User: Show preview
    User->>API: Confirm
    API->>Calendar: Create/update events
    Calendar->>DB: Persist events
    DB-->>Calendar: Saved
    Calendar-->>API: Result
    API-->>User: Confirmed timetable
```

---

# 76. Integration Sync Flow

```mermaid
flowchart TB

    PROVIDER["External Provider"]

    ADAPTER["Provider Adapter"]

    NORMALIZE["Normalization"]

    SERVICE["Integration Service"]

    DOMAIN["Domain Module"]

    DB[("PostgreSQL")]

    JOB["Background Job"]

    JOB --> ADAPTER
    ADAPTER --> PROVIDER
    PROVIDER --> ADAPTER
    ADAPTER --> NORMALIZE
    NORMALIZE --> SERVICE
    SERVICE --> DOMAIN
    DOMAIN --> DB
```

---

# 77. Module Error Ownership

A module should raise meaningful domain/application errors.

Examples:

```text
TaskNotFound
TaskConflict
InvalidTaskState
GoalNotFound
ScheduleConflict
AvailabilityConflict
IntegrationExpired
AIValidationError
FileTooLarge
UnsupportedFileType
```

The API layer maps these into the standard API error format.

---

# 78. Error Flow

```mermaid
flowchart LR

    ROUTER["API Router"]

    SERVICE["Module Service"]

    DOMAIN["Domain Rule"]

    ERROR["Domain / Application Error"]

    HANDLER["Central Error Handler"]

    RESPONSE["Standard API Error"]

    ROUTER --> SERVICE
    SERVICE --> DOMAIN
    DOMAIN --> ERROR
    ERROR --> HANDLER
    HANDLER --> RESPONSE
```

Business modules should not repeatedly construct HTTP responses.

---

# 79. Security Boundary

```text
Flutter
  │
  │ HTTPS
  ▼
FastAPI
  │
  ├── Authentication
  ├── Authorization
  ├── Validation
  ├── Rate Limiting
  └── Audit
  │
  ▼
Module Services
  │
  ▼
Repositories
  │
  ▼
PostgreSQL + RLS
```

Security must be defense in depth.

---

# 80. Service Role Protection

The Supabase service-role credential must never be exposed to:

```text
Flutter
client bundle
logs
AI prompts
user input
public configuration
```

It belongs only in trusted backend infrastructure where required.

---

# 81. Input Validation

Every module validates incoming data using appropriate Pydantic schemas.

Validation should include:

```text
type
format
length
range
enum
ownership context
business constraints
```

---

# 82. Business Validation

Schema validation is not business validation.

Example:

```text
duration = 60
```

may be schema-valid.

But:

```text
task dependency creates impossible schedule
```

is a business rule.

Both must be checked.

---

# 83. Security-Critical Module Operations

Extra scrutiny is required for:

```text
authentication-related flows
authorization
file uploads
OAuth
schedule overrides
AI-driven mutations
integration disconnect
account deletion
critical settings
```

---

# 84. File Security Boundary

File handling must enforce:

```text
size limits
MIME validation
extension validation
safe storage paths
private access
signed URLs
authorization
malware scanning where appropriate
processing timeouts
```

Never trust the filename supplied by a client.

---

# 85. SSRF Protection

Any module that accepts external URLs must prevent SSRF.

This applies especially to:

```text
resource imports
URL previews
integration callbacks
AI retrieval features
external content ingestion
```

Use allowlists or strict URL validation where appropriate.

Never let arbitrary user-controlled URLs reach privileged internal services.

---

# 86. AI Security Boundary

AI inputs are untrusted.

The backend must protect against:

```text
prompt injection
malicious instructions in documents
untrusted timetable text
oversized prompts
sensitive-context leakage
unsafe tool calls
```

AI output must never automatically become trusted system state.

---

# 87. Integration Security

OAuth integrations must use:

```text
least privilege
secure callback validation
state/CSRF protection
encrypted or protected token storage
token refresh handling
disconnect/revocation
provider error handling
```

Provider tokens must not be returned unnecessarily to Flutter.

---

# 88. Rate Limiting

Rate limits should be applied according to operation cost.

Higher-cost operations may need stricter limits:

```text
AI requests
file processing
timetable extraction
integration sync
```

Normal read endpoints may use different limits.

---

# 89. Performance Boundaries

Each module should avoid:

```text
N+1 queries
unbounded queries
large response payloads
long DB transactions
repeated provider calls
unnecessary serialization
```

Use:

```text
pagination
selective fields
batch queries
indexes
caching where justified
background jobs
```

---

# 90. Caching Boundary

Caching is allowed for:

```text
stable reference data
expensive derived reads
temporary provider data
AI results where safe
```

Do not blindly cache:

```text
mutable authoritative schedule state
security decisions
authorization results without careful invalidation
rapidly changing task state
```

PostgreSQL remains the source of truth.

---

# 91. Redis Boundary

Redis is optional.

Use it only when a measurable need exists.

Possible uses:

```text
rate limiting
short-lived cache
distributed locks where justified
job coordination
temporary state
```

Do not introduce Redis merely because it is common in backend architectures.

---

# 92. Background Processing Boundary

Use background jobs for:

```text
AI calls
OCR/vision
large file processing
integration synchronization
notification delivery
analytics
cleanup
```

Do not move ordinary fast CRUD requests into jobs unnecessarily.

---

# 93. Idempotency

Operations involving external systems or retryable mutations should define idempotency semantics.

Examples:

```text
calendar synchronization
notification dispatch
OAuth callback processing
file processing
AI job submission
```

Retries must not create duplicate records.

---

# 94. Observability

Every module should produce structured logs where useful.

Important fields may include:

```text
request_id
user_id
module
operation
duration
result
error_type
```

Do not log sensitive payloads.

---

# 95. Auditability

Critical operations should be traceable.

Example:

```text
User
 ↓
Request ID
 ↓
Module
 ↓
Mutation
 ↓
Audit Record
```

This is especially important for:

```text
schedule changes
AI-approved mutations
integrations
account/security changes
```

---

# 96. Testing by Module

Each module should have:

```text
unit tests
service tests
repository tests
API tests
authorization tests
regression tests
```

High-risk modules additionally require:

```text
concurrency tests
integration tests
performance tests
```

---

# 97. Scheduler Test Matrix

Scheduling requires extensive scenario testing:

```text
no tasks
one task
many tasks
deadline today
deadline tomorrow
no availability
partial availability
fixed calendar conflict
task dependency
overlapping commitments
insufficient capacity
partial completion
missed task
new task
priority change
availability change
timezone change
DST boundary where relevant
```

---

# 98. Module Contract Tests

Cross-module contracts should be tested.

Examples:

```text
Task → Scheduler
Goal → Roadmap
Roadmap → Task
Progress → Rescheduler
Calendar → Scheduler
AI → Goal
AI → Roadmap
Timetable Import → Calendar
Integration → Calendar
```

The goal is to catch changes that compile but break module assumptions.

---

# 99. Circular Dependency Detection

A module dependency graph should be periodically reviewed.

If:

```text
Goals → Roadmaps
Roadmaps → Goals
```

appears, stop and determine whether:

```text
a shared abstraction
or
application-level orchestration
```

is more appropriate.

Do not resolve architectural cycles with random imports or global state.

---

# 100. Module API Rules

Each module should expose a small public application interface.

For example:

```text
TaskService
    create_task()
    update_task()
    complete_task()
    get_task()
```

Internal helpers should not become accidental cross-module APIs.

---

# 101. Internal vs Public Interfaces

```text
Public module interface
= deliberately supported

Internal helper
= module-private
```

Other modules should not depend on:

```text
private repository methods
internal ORM structures
implementation-specific helper functions
```

unless explicitly justified.

---

# 102. Data Model Coupling

Modules may share database tables only where the domain requires it.

Avoid creating:

```text
one giant user_state table
```

containing unrelated feature state.

Use normalized entities with clear ownership.

---

# 103. Shared Tables

Some tables are naturally referenced across modules.

Example:

```text
users
goals
tasks
calendar_events
schedule_blocks
```

Referencing another module's entity is acceptable.

Owning another module's state is not.

---

# 104. Soft Deletion

Soft deletion should be used only where there is a real requirement such as:

```text
auditability
recovery
historical references
```

Do not add `deleted_at` to every table automatically.

If soft deletion exists, repository queries must consistently account for it.

---

# 105. Time Handling

The backend is timezone-aware.

The Profile module stores the user's relevant timezone.

Calendar and Scheduling consume it.

Do not perform planning using server-local time accidentally.

Conceptually:

```text
User Timezone
 ↓
Planning Context
 ↓
Scheduler
 ↓
UTC/storage-safe representation
 ↓
Flutter local rendering
```

---

# 106. Date/Time Rules

Use timezone-aware datetimes.

Avoid:

```text
naive datetime
```

for user-facing scheduling decisions.

Be explicit about:

```text
timezone
date
local time
UTC storage
recurrence
DST
```

---

# 107. Transaction Ownership

The service layer owns transaction boundaries.

Repositories should not independently commit arbitrary transactions in the middle of a larger business operation.

Preferred:

```text
Service
 ↓
transaction
 ├── repository mutation
 ├── repository mutation
 └── repository mutation
 ↓
commit
```

---

# 108. Repository Rule

Repositories should not:

```text
send push notifications
call AI
perform scheduling
modify unrelated domains
```

Repositories are data-access boundaries.

---

# 109. Service Rule

Services own:

```text
business orchestration
authorization context
transaction boundaries
domain invocation
external adapter coordination
```

Services should not become giant utility classes.

---

# 110. Domain Rule

Domain logic should contain deterministic business rules.

Good candidates:

```text
task state transition
constraint evaluation
priority calculation
schedule validation
goal status transition
roadmap consistency
```

Pure logic should be testable without FastAPI or PostgreSQL.

---

# 111. Router Rule

Routers should remain thin.

Router responsibilities:

```text
parse request
authenticate
authorize via dependencies/service
call service
return response
```

Do not place:

```text
SQL
complex business logic
AI prompting
scheduler logic
```

inside routers.

---

# 112. API Module Mapping

Conceptually:

```text
/api/v1/profile       → Profile
/api/v1/goals         → Goals
/api/v1/roadmaps      → Roadmaps
/api/v1/resources     → Resources
/api/v1/tasks         → Tasks
/api/v1/availability  → Availability
/api/v1/calendar      → Calendar
/api/v1/targets       → Weekly Targets
/api/v1/progress      → Progress
/api/v1/schedule      → Scheduling
/api/v1/notifications → Notifications
/api/v1/ai            → AI
/api/v1/import        → Timetable Import
/api/v1/files         → Files
/api/v1/integrations  → Integrations
/api/v1/dashboard     → Dashboard
```

The exact endpoint contract is defined in `API_SPECIFICATION.md`.

---

# 113. Module-to-Database Concept

```mermaid
flowchart TB

    subgraph MODULES["Backend Modules"]
        PROFILE["Profile"]
        GOALS["Goals"]
        ROADMAPS["Roadmaps"]
        RESOURCES["Resources"]
        TASKS["Tasks"]
        AVAIL["Availability"]
        CAL["Calendar"]
        TARGETS["Weekly Targets"]
        PROGRESS["Progress"]
        SCHEDULE["Scheduling"]
        NOTIFY["Notifications"]
        AI["AI"]
        INTEGRATIONS["Integrations"]
        AUDIT["Audit"]
    end

    subgraph DATA["PostgreSQL"]
        USER_T["users / profiles"]
        GOAL_T["goals"]
        ROADMAP_T["roadmaps / roadmap_items"]
        RESOURCE_T["resources"]
        TASK_T["tasks / dependencies"]
        AVAIL_T["availability_rules"]
        CAL_T["calendar_events"]
        TARGET_T["weekly_targets"]
        PROGRESS_T["progress_records"]
        SCHEDULE_T["schedule_blocks"]
        NOTIFY_T["notifications"]
        AI_T["ai_interactions"]
        INT_T["integration_tokens / states"]
        AUDIT_T["audit_logs"]
    end

    PROFILE --> USER_T
    GOALS --> GOAL_T
    ROADMAPS --> ROADMAP_T
    RESOURCES --> RESOURCE_T
    TASKS --> TASK_T
    AVAIL --> AVAIL_T
    CAL --> CAL_T
    TARGETS --> TARGET_T
    PROGRESS --> PROGRESS_T
    SCHEDULE --> SCHEDULE_T
    NOTIFY --> NOTIFY_T
    AI --> AI_T
    INTEGRATIONS --> INT_T
    AUDIT --> AUDIT_T
```

---

# 114. Read vs Write Responsibilities

Some modules may provide both reads and writes.

However:

```text
Source module
= authoritative write owner

Aggregation module
= read composition
```

Example:

```text
Dashboard
= reads tasks

Tasks
= writes tasks
```

---

# 115. Domain Events vs Direct Calls

Decision rule:

```text
Need immediate result?
        ↓
Direct service call

Can happen asynchronously?
        ↓
Job/event

Needs retry?
        ↓
Job

Must be atomic with current mutation?
        ↓
Same transaction/service orchestration
```

---

# 116. Example — Completing a Task

```mermaid
sequenceDiagram

    actor User
    participant API
    participant TaskService
    participant TaskDomain
    participant ProgressService
    participant Rescheduler
    participant DB

    User->>API: Complete task
    API->>TaskService: complete_task()
    TaskService->>TaskDomain: validate transition
    TaskDomain-->>TaskService: valid
    TaskService->>DB: Update task
    TaskService->>ProgressService: Record completion
    ProgressService->>DB: Persist progress
    TaskService->>Rescheduler: Evaluate schedule impact
    Rescheduler->>DB: Read planning state
    Rescheduler-->>TaskService: Recalculation result
    TaskService->>DB: Persist affected schedule
    DB-->>TaskService: Commit
    TaskService-->>API: Result
    API-->>User: Updated task/schedule
```

For long-running or non-critical follow-up work, the operation can instead enqueue jobs/events after the authoritative transaction.

---

# 117. Example — New Goal

```text
POST /goals
 ↓
Goal Router
 ↓
Goal Service
 ↓
Authorization
 ↓
Goal Domain Validation
 ↓
Goal Repository
 ↓
PostgreSQL
 ↓
Audit
 ↓
Response
```

If the user requests AI assistance:

```text
AI proposal
 ↓
User confirmation
 ↓
Goal Service
```

---

# 118. Example — New Task Affecting Schedule

```text
Create Task
 ↓
Task Service
 ↓
Task Repository
 ↓
PostgreSQL
 ↓
Schedule impact detected
 ↓
Rescheduler
 ↓
Scheduler
 ↓
Validation
 ↓
Schedule persistence
```

The Task module does not contain the scheduler algorithm.

---

# 119. Example — Availability Change

```text
Availability Update
 ↓
Availability Service
 ↓
Persist availability
 ↓
Invalidate affected schedule
 ↓
Rescheduler
 ↓
Scheduler
 ↓
Validate
 ↓
Persist schedule
```

---

# 120. Example — Calendar Conflict

```text
Calendar Event Added
 ↓
Calendar Service
 ↓
Persist event
 ↓
Detect schedule overlap
 ↓
Rescheduler
 ↓
Scheduler
 ↓
New validated schedule
```

---

# 121. Example — Deadline Change

```text
Task Deadline Changed
 ↓
Task Service
 ↓
Persist deadline
 ↓
Scheduling Impact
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

# 122. Cross-Module Security

A module must not trust another module merely because it is internal.

Authorization context should remain explicit.

For example:

```text
GoalService
```

should not blindly accept a `user_id` supplied by another caller if the operation originated from untrusted input.

The authenticated principal and ownership context must remain traceable.

---

# 123. Cross-Module Input Validation

Data passed between modules should satisfy defined contracts.

For example:

```text
Task → Scheduler
```

must provide a valid task representation.

The scheduler should not assume missing values are valid.

---

# 124. Production Error Isolation

External provider failure should not automatically corrupt core product state.

Examples:

```text
Google Calendar unavailable
```

should not delete the internal calendar.

```text
AI provider unavailable
```

should not prevent ordinary task CRUD.

```text
GitHub unavailable
```

should not break scheduling.

External dependencies should fail gracefully.

---

# 125. Integration Failure Model

```mermaid
flowchart TB

    CORE["Core Product State"]

    GOOGLE["Google Calendar"]
    GITHUB["GitHub"]
    NOTION["Notion"]
    YOUTUBE["YouTube"]
    AI["AI Provider"]

    CORE --> GOOGLE
    CORE --> GITHUB
    CORE --> NOTION
    CORE --> YOUTUBE
    CORE --> AI

    GOOGLE -. failure .-> CORE
    GITHUB -. failure .-> CORE
    NOTION -. failure .-> CORE
    YOUTUBE -. failure .-> CORE
    AI -. failure .-> CORE

    FALLBACK["Graceful Degradation"]

    CORE --> FALLBACK
```

Failure handling must be designed per integration.

---

# 126. Module Performance Budget

Module performance should be measured rather than guessed.

Observe:

```text
request latency
DB query duration
external API latency
serialization time
job duration
error rate
cache hit rate
```

Focus optimization on measured bottlenecks.

---

# 127. N+1 Prevention

Common risk:

```text
load 100 tasks
 ↓
query goal for each task
 ↓
101 queries
```

Prefer:

```text
batch loading
joins
select-in loading
optimized query
```

where appropriate.

---

# 128. Pagination Boundary

Repositories should enforce bounded queries.

Example:

```text
tasks?page=...
```

must not accidentally query millions of rows.

API pagination limits should have safe maximums.

---

# 129. Large Payload Protection

Modules should avoid returning unnecessary data.

Example:

```text
Task list
```

does not necessarily need:

```text
full roadmap
all resources
all audit records
all progress history
```

Use dedicated response schemas.

---

# 130. Caching Rules

Cache only when:

```text
benefit is measurable
invalidation is understood
data is safe to cache
staleness is acceptable
```

Do not introduce cache complexity for trivial queries.

---

# 131. Database Index Ownership

Indexes should support actual access patterns.

Important candidate areas include:

```text
user_id
goal_id
roadmap_id
task status
deadline
calendar start/end
schedule date
notification status
integration provider
```

Exact indexes are frozen during database-schema design.

---

# 132. Migration Discipline

Database changes must be:

```text
migration-based
reviewed
repeatable
backward-aware where needed
tested
```

Never rely on manual production database edits.

---

# 133. Backward Compatibility

API/module changes should consider:

```text
mobile clients still in use
staged deployment
old data
migration order
rollback
```

Do not make breaking API changes casually.

---

# 134. API Versioning

Current baseline:

```text
/api/v1
```

Future breaking changes should use an intentional versioning strategy.

Do not silently change the meaning of an existing field.

---

# 135. Testing Module Boundaries

A module integration test should verify:

```text
correct module called
correct authorization
correct transaction behavior
correct data mutation
correct side effects
correct error behavior
```

---

# 136. Contract Freeze Rule

Before implementing a module:

```text
Requirement
 ↓
Module ownership
 ↓
API contract
 ↓
Database contract
 ↓
Service interface
 ↓
Tests
 ↓
Implementation
```

Do not code first and decide ownership later.

---

# 137. Agent Module-Discovery Procedure

When an agent receives a backend task:

```text
1. Identify entity.
2. Identify source-of-truth module.
3. Identify whether request is read/write.
4. Identify required cross-module dependencies.
5. Inspect existing module implementation.
6. Inspect API contract.
7. Inspect database schema.
8. Identify authorization requirements.
9. Identify transaction boundary.
10. Implement smallest correct change.
```

---

# 138. Agent Anti-Duplication Rule

Before adding logic, search for:

```text
existing service
existing domain function
existing repository query
existing validator
existing adapter
existing schema
existing utility
```

Reuse existing logic when semantics match.

Do not create:

```text
TaskService2
ScheduleHelperNew
UniversalValidator
CommonService
```

to avoid understanding existing architecture.

---

# 139. Agent Cross-Module Rule

If a task appears to require:

```text
module A
+
module B
+
module C
```

do not move all logic into module A.

Instead:

```text
A owns A
B owns B
C owns C
orchestration coordinates them
```

---

# 140. Agent Refactoring Rule

If an implementation reveals that a module owns too much:

```text
Stop
Identify responsibility
Extract clean boundary
Add tests
Refactor
Continue
```

Do not bury architectural debt under more code.

---

# 141. Backend Module Definition of Done

A module is ready when:

```text
✓ Responsibility is explicit
✓ Source of truth is explicit
✓ API contract is defined
✓ Database ownership is understood
✓ Authorization is enforced
✓ Validation is present
✓ Service boundary is clear
✓ Repository boundary is clear
✓ Cross-module dependencies are intentional
✓ No circular dependency
✓ Transactions are correct
✓ External calls are bounded
✓ Errors are standardized
✓ Tests exist
✓ Security tested
✓ Performance reviewed
✓ Logging is appropriate
✓ Audit requirements handled
✓ Context updated
✓ Git workflow followed
```

---

# 142. Module Extraction Readiness

The architecture should allow future extraction if a module becomes independently scalable.

Potential future candidates:

```text
AI
Integrations
Notification delivery
File processing
Scheduler
```

But extraction is not required for V1.

The current target remains:

> **modular monolith first.**

---

# 143. What Must Not Become a Microservice Yet

Do not split ordinary CRUD modules merely for architectural appearance.

Avoid premature services such as:

```text
Goal Microservice
Task Microservice
Resource Microservice
Profile Microservice
```

unless real scale/organizational/operational requirements justify it.

---

# 144. Backend Module Architecture — Final Graph

```mermaid
flowchart TB

    CLIENT["Flutter Client"]

    API["FastAPI API Layer"]

    subgraph CORE["Core Business Modules"]
        PROFILE["Profile"]
        GOALS["Goals"]
        ROADMAPS["Roadmaps"]
        RESOURCES["Resources"]
        TASKS["Tasks"]
        AVAIL["Availability"]
        CALENDAR["Calendar"]
        TARGETS["Weekly Targets"]
        PROGRESS["Progress"]
        NOTIFY["Notifications"]
    end

    subgraph INTEL["Planning & Intelligence"]
        SCHED["Scheduling"]
        RESCHED["Dynamic Rescheduling"]
        AI["AI"]
    end

    subgraph SUPPORT["Supporting Modules"]
        FILES["Files"]
        IMPORT["Timetable Import"]
        INTEGRATIONS["Integrations"]
        DASH["Dashboard"]
        AUDIT["Audit"]
        JOBS["Background Jobs"]
    end

    DB[("Supabase PostgreSQL")]
    STORAGE["Supabase Storage"]

    PROVIDERS["External Providers"]

    CLIENT --> API

    API --> CORE
    API --> INTEL
    API --> SUPPORT

    GOALS --> ROADMAPS
    ROADMAPS --> TASKS
    TASKS --> PROGRESS

    PROFILE --> AVAIL
    CALENDAR --> SCHED
    AVAIL --> SCHED
    TASKS --> SCHED
    TARGETS --> SCHED
    GOALS --> SCHED

    SCHED --> RESCHED
    PROGRESS --> RESCHED
    TASKS --> RESCHED
    CALENDAR --> RESCHED
    AVAIL --> RESCHED

    AI --> GOALS
    AI --> ROADMAPS
    AI --> TASKS
    AI --> SCHED

    IMPORT --> CALENDAR
    FILES --> IMPORT
    INTEGRATIONS --> CALENDAR
    INTEGRATIONS --> PROFILE

    DASH --> GOALS
    DASH --> TASKS
    DASH --> ROADMAPS
    DASH --> PROGRESS
    DASH --> SCHED

    JOBS --> AI
    JOBS --> IMPORT
    JOBS --> INTEGRATIONS
    JOBS --> NOTIFY

    CORE --> DB
    INTEL --> DB
    SUPPORT --> DB

    FILES --> STORAGE
    INTEGRATIONS --> PROVIDERS
    AI --> PROVIDERS
```

---

# 145. Architectural Invariants

The following rules are frozen unless the architecture is deliberately revised:

```text
1. FastAPI is the backend application boundary.
2. Backend is a modular monolith.
3. Each business responsibility has one owner.
4. PostgreSQL is the authoritative product-state store.
5. Flutter never directly accesses PostgreSQL.
6. Routers remain thin.
7. Services own business orchestration.
8. Repositories own database access.
9. Domain logic remains independently testable.
10. Scheduler owns schedule generation.
11. Rescheduler reuses the scheduler.
12. AI proposes/extracts/assists; it does not become authoritative state.
13. External integrations are isolated behind adapters.
14. Dashboard aggregates; it does not own source entities.
15. Background jobs execute module capabilities; they do not replace modules.
16. Authorization is enforced server-side.
17. RLS remains defense in depth.
18. External failures must not unnecessarily corrupt core state.
19. Transactions remain short and intentional.
20. No circular module dependencies.
21. No duplicate business rules.
22. No premature microservices.
23. No unnecessary Redis/cache dependency.
24. All expensive work is asynchronous where appropriate.
25. Every module is testable independently.
```

---

# 146. Final Principle

> **A modular monolith is only modular if ownership is explicit.**

The backend should therefore be treated as:

```text
ONE APPLICATION
     +
CLEAR MODULE OWNERSHIP
     +
CONTROLLED DEPENDENCIES
     +
EXPLICIT CONTRACTS
     +
CENTRALIZED SECURITY
     +
TESTABLE DOMAIN LOGIC
     +
SCHEDULER AUTHORITY
     +
AI AS ASSISTANCE
     +
POSTGRESQL AS SOURCE OF TRUTH
```

The target is not maximum separation.

The target is **clear responsibility with minimum unnecessary complexity**.

---

# 147. Architecture North Star

```text
REQUEST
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
DOMAIN RULES
  ↓
REPOSITORY / ADAPTER
  ↓
DATABASE / PROVIDER
  ↓
VALIDATED RESULT
  ↓
AUDIT / OBSERVE
  ↓
RESPONSE
```

For planning operations:

```text
TASK / GOAL / AVAILABILITY / CALENDAR CHANGE
                  ↓
             RESCHEDULER
                  ↓
              SCHEDULER
                  ↓
               VALIDATE
                  ↓
               PERSIST
                  ↓
              NOTIFY
                  ↓
               FLUTTER
```

For AI-assisted operations:

```text
USER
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
CORRECT BUSINESS MODULE
 ↓
PERSIST
```

This is the backend module architecture that subsequent database, UML, workflow, security, and implementation documents must preserve.
