# 12 — Core Business Workflows and End-to-End Sequence Diagrams

## Adaptive Personal Planning System

**Document type:** Business workflows, end-to-end sequence diagrams, state transitions, orchestration flows, acceptance flows  
**Diagram ID:** A12  
**Status:** Baseline workflow specification  
**Depends on:** `01-system-context.md` through `11-domain-model-and-uml-architecture.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`  
**Purpose:** Define how major user and system workflows move through Flutter, FastAPI, domain modules, PostgreSQL, scheduler, AI, workers, integrations, notifications, and external providers.

---

# 1. Workflow Purpose

This document describes:

```text
what happens
in what order
which component owns each step
what is synchronous
what is asynchronous
what can fail
what state becomes authoritative
what the user sees
```

The workflows are implementation references, not UI mockups.

---

# 2. Canonical System Loop

The product operates around:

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

This loop is the central behavior of the system.

---

# 3. Core Loop Diagram

```mermaid
flowchart LR

    PLAN["PLAN"]

    EXECUTE["EXECUTE"]

    OBSERVE["OBSERVE"]

    COMPARE["COMPARE"]

    RECALCULATE["RECALCULATE"]

    PLAN_AGAIN["PLAN AGAIN"]

    PLAN --> EXECUTE
    EXECUTE --> OBSERVE
    OBSERVE --> COMPARE
    COMPARE --> RECALCULATE
    RECALCULATE --> PLAN_AGAIN
    PLAN_AGAIN --> EXECUTE
```

---

# 4. Workflow Ownership

| Workflow | Primary Owner |
|---|---|
| Authentication | Auth/Profile |
| Goal creation | Goals |
| Roadmap creation | Roadmaps |
| Task creation | Tasks |
| Task completion | Tasks |
| Progress calculation | Progress |
| Schedule generation | Scheduling |
| Dynamic rescheduling | Scheduling |
| Calendar synchronization | Integrations/Calendar |
| Timetable import | Timetable/Calendar |
| Voice understanding | AI |
| AI roadmap extraction | AI/Roadmaps |
| Notifications | Notifications |
| Background execution | Background Jobs |
| Dashboard aggregation | Dashboard |
| Audit | Audit |

---

# 5. Synchronous vs Asynchronous

## Synchronous

Use synchronous execution when the operation is:

```text
small
fast
deterministic
required immediately for the response
```

Examples:

```text
CRUD
simple task completion
simple goal update
small schedule validation
simple dashboard query
```

## Asynchronous

Use asynchronous execution for:

```text
AI
OCR/Vision
large file processing
external synchronization
bulk imports
notifications
long schedule recalculation
analytics
retryable provider operations
```

---

# 6. Canonical Request Flow

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant AUTH as Auth/AuthZ
    participant S as Application Service
    participant D as Domain
    participant R as Repository
    participant DB as PostgreSQL

    U->>F: User action
    F->>API: HTTPS request
    API->>AUTH: Authenticate + authorize
    AUTH-->>API: Authorized
    API->>S: Validated command
    S->>D: Apply domain rules
    D-->>S: Domain result
    S->>R: Persist
    R->>DB: Transaction
    DB-->>R: Commit/result
    R-->>S: Persisted state
    S-->>API: Response DTO
    API-->>F: Response
    F-->>U: Updated UI
```

---

# 7. Authentication Workflow

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant AUTH as Supabase Auth
    participant API as FastAPI
    participant DB as PostgreSQL

    U->>F: Enter credentials
    F->>AUTH: Authenticate
    AUTH-->>F: Session/JWT
    F->>API: Authenticated request
    API->>AUTH: Validate token
    AUTH-->>API: Identity
    API->>DB: Load profile
    DB-->>API: Profile
    API-->>F: Authenticated application state
```

---

# 8. Session Expiration

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant AUTH as Auth
    participant U as User

    F->>API: Request
    API->>AUTH: Validate token
    AUTH-->>API: Expired
    API-->>F: 401
    F->>F: Attempt refresh if allowed
    F->>API: Retry request
    API-->>F: Result
    F-->>U: Continue

    alt Refresh fails
        F-->>U: Sign-in required
    end
```

---

# 9. Profile Creation

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant P as ProfileService
    participant DB as PostgreSQL

    F->>API: Create/initialize profile
    API->>P: Initialize profile
    P->>DB: Check existing profile
    DB-->>P: Result

    alt Profile missing
        P->>DB: Insert profile
        DB-->>P: Created
    else Profile exists
        P-->>API: Existing profile
    end

    API-->>F: Profile state
```

---

# 10. Goal Creation

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant G as GoalService
    participant D as GoalDomain
    participant DB as PostgreSQL

    F->>API: Create goal
    API->>G: Validated command
    G->>D: Create Goal
    D-->>G: Valid Goal
    G->>DB: Insert goal
    DB-->>G: Persisted
    G-->>API: Goal DTO
    API-->>F: Created goal
```

---

# 11. Goal Update

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant G as GoalService
    participant DB as PostgreSQL

    F->>API: Update goal
    API->>G: Authorized update
    G->>DB: Load goal
    DB-->>G: Current state
    G->>G: Validate version/state
    G->>DB: Update
    DB-->>G: Updated
    G-->>API: Result
    API-->>F: Updated goal
```

---

# 12. Roadmap Creation Manually

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant R as RoadmapService
    participant G as GoalService
    participant DB as PostgreSQL

    U->>F: Create roadmap
    F->>API: Roadmap command
    API->>R: Validate + authorize
    R->>G: Validate optional goal
    G-->>R: Goal valid
    R->>DB: Create roadmap
    DB-->>R: Persisted
    R-->>API: Roadmap
    API-->>F: Roadmap
```

---

# 13. Roadmap Item Creation

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant R as RoadmapService
    participant DB as PostgreSQL

    F->>API: Add roadmap item
    API->>R: Command
    R->>DB: Load roadmap
    DB-->>R: Roadmap
    R->>R: Validate parent + sequence
    R->>DB: Insert item
    DB-->>R: Item
    R-->>API: Item DTO
    API-->>F: Updated roadmap
```

---

# 14. Task Creation

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant T as TaskService
    participant R as RoadmapService
    participant DB as PostgreSQL

    F->>API: Create task
    API->>T: Validated command
    T->>R: Validate roadmap item
    R-->>T: Valid
    T->>DB: Insert task
    DB-->>T: Task
    T-->>API: Task DTO
    API-->>F: Created task
```

---

# 15. Task Completion

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant T as TaskService
    participant P as ProgressService
    participant W as WeeklyTargetService
    participant DB as PostgreSQL
    participant J as JobDispatcher

    U->>F: Complete task
    F->>API: Complete task
    API->>T: Authorized command

    T->>DB: BEGIN
    T->>DB: Update task = completed
    T->>P: Record progress
    P->>DB: Insert progress
    T->>W: Update target state
    W->>DB: Persist target
    T->>DB: Commit

    T->>J: Dispatch optional replan/notification
    J-->>T: Job accepted

    T-->>API: Completed task
    API-->>F: Updated state
    F-->>U: Completion reflected
```

---

# 16. Partial Task Completion

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant T as TaskService
    participant P as ProgressService
    participant DB as PostgreSQL

    F->>API: Record partial work
    API->>T: Command
    T->>DB: Load current task
    DB-->>T: Task

    T->>T: Calculate remaining effort

    T->>DB: BEGIN
    T->>DB: Update remaining effort
    T->>P: Create progress record
    P->>DB: Insert progress
    T->>DB: Commit

    T-->>API: Updated task
    API-->>F: Updated progress
```

---

# 17. Missed Schedule Block

```mermaid
sequenceDiagram

    participant SYS as System
    participant API as Backend
    participant S as Scheduling
    participant DB as PostgreSQL
    participant J as JobDispatcher

    SYS->>API: Detect missed block
    API->>S: Mark block missed
    S->>DB: Persist missed status
    S->>J: Request dynamic replan
    J-->>S: Job queued
```

---

# 18. Dynamic Rescheduling

```mermaid
sequenceDiagram

    participant J as Worker
    participant S as Rescheduler
    participant C as PlanningContext
    participant SCH as Scheduler
    participant V as Validator
    participant DB as PostgreSQL

    J->>S: Process replan
    S->>C: Build current context
    C-->>S: Current state

    S->>SCH: Generate candidate schedule
    SCH-->>S: Candidate

    S->>V: Validate candidate
    V-->>S: Valid

    S->>DB: BEGIN
    S->>DB: Create schedule version
    S->>DB: Insert blocks
    S->>DB: Supersede old version
    S->>DB: COMMIT

    S-->>J: Replan completed
```

---

# 19. Stale Schedule Protection

```mermaid
sequenceDiagram

    participant J as Worker
    participant DB as PostgreSQL
    participant S as Scheduler

    J->>DB: Load input state version
    DB-->>J: Version 4

    Note over J: Another operation changes state

    J->>DB: Check current state
    DB-->>J: Version 5

    J->>S: Detect stale planning context
    S-->>J: Abort/rebuild

    J->>DB: No stale overwrite
```

---

# 20. Schedule Generation

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant S as SchedulingService
    participant C as PlanningContextBuilder
    participant SCH as Scheduler
    participant V as Validator
    participant DB as PostgreSQL

    F->>API: Generate schedule
    API->>S: Request planning
    S->>C: Build context
    C->>DB: Read planning state
    DB-->>C: State
    C-->>S: PlanningContext

    S->>SCH: Generate
    SCH-->>S: Candidate
    S->>V: Validate
    V-->>S: Valid

    S->>DB: Persist version + blocks
    DB-->>S: Committed

    S-->>API: Schedule
    API-->>F: Schedule
```

---

# 21. Schedule Conflict

```mermaid
sequenceDiagram

    participant API as API
    participant S as Scheduler
    participant V as Validator
    participant F as Flutter

    API->>S: Generate schedule
    S->>V: Validate candidate
    V-->>S: Conflict detected
    S-->>API: Schedule conflict result
    API-->>F: Explain conflict
```

The system should not silently persist an invalid schedule.

---

# 22. Availability Change

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant A as AvailabilityService
    participant DB as PostgreSQL
    participant J as JobDispatcher

    F->>API: Update availability
    API->>A: Validate
    A->>DB: Persist
    DB-->>A: Updated
    A->>J: Request schedule recalculation
    J-->>A: Queued
    A-->>API: Availability updated
    API-->>F: Updated availability
```

---

# 23. Calendar Event Creation

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant C as CalendarService
    participant DB as PostgreSQL

    F->>API: Create event
    API->>C: Validate event
    C->>C: Validate time range
    C->>DB: Persist
    DB-->>C: Event
    C-->>API: Event
    API-->>F: Event
```

---

# 24. Google Calendar Sync

```mermaid
sequenceDiagram

    participant J as Worker
    participant I as IntegrationService
    participant G as GoogleAdapter
    participant DB as PostgreSQL

    J->>I: Start calendar sync
    I->>DB: Load integration
    DB-->>I: Integration

    I->>G: Fetch changes
    G-->>I: External events

    I->>I: Normalize + validate

    I->>DB: BEGIN
    I->>DB: Upsert normalized events
    I->>DB: Update sync cursor
    I->>DB: COMMIT

    I-->>J: Sync completed
```

---

# 25. Calendar Sync Failure

```mermaid
flowchart TB

    START["Sync Job"]

    AUTH["Check Integration"]

    CALL["Provider Request"]

    RESULT{"Provider Result"}

    SUCCESS["Persist Sync"]

    RETRY["Retry with Backoff"]

    REAUTH["Mark Reauthorization Required"]

    FAIL["Record Failure"]

    START --> AUTH
    AUTH --> CALL
    CALL --> RESULT

    RESULT -->|success| SUCCESS
    RESULT -->|transient| RETRY
    RESULT -->|expired credential| REAUTH
    RESULT -->|permanent| FAIL
```

---

# 26. GitHub Activity Import

```mermaid
sequenceDiagram

    participant J as Worker
    participant I as IntegrationService
    participant G as GitHubAdapter
    participant P as ProgressService
    participant DB as PostgreSQL

    J->>I: Sync GitHub activity
    I->>G: Fetch activity
    G-->>I: External activity
    I->>I: Normalize + deduplicate
    I->>P: Record activity
    P->>DB: Persist activity
    I-->>J: Sync complete
```

GitHub activity remains evidence and does not automatically mark learning tasks completed.

---

# 27. Notion Synchronization

```mermaid
sequenceDiagram

    participant J as Worker
    participant I as IntegrationService
    participant N as NotionAdapter
    participant DB as PostgreSQL

    J->>I: Sync Notion
    I->>N: Fetch changes
    N-->>I: External data
    I->>I: Normalize
    I->>DB: Persist allowed data
    DB-->>I: Success
    I-->>J: Completed
```

---

# 28. YouTube Resource Discovery

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant R as ResourceService
    participant Y as YouTubeAdapter
    participant DB as PostgreSQL

    U->>F: Search learning resource
    F->>API: Search request
    API->>R: Resource query
    R->>Y: Provider search
    Y-->>R: Results
    R->>R: Normalize
    R-->>API: Resource candidates
    API-->>F: Results
```

External search results need not become owned resources until the user saves them.

---

# 29. Voice Planning Workflow

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant J as JobDispatcher
    participant W as Worker
    participant STT as SpeechToText
    participant AI as AIService
    participant DB as PostgreSQL

    U->>F: Record voice
    F->>API: Upload audio
    API->>DB: Create file metadata
    API->>J: Queue voice processing
    J-->>F: Processing accepted

    W->>STT: Transcribe audio
    STT-->>W: Transcript

    W->>AI: Interpret intent
    AI-->>W: Structured proposal

    W->>DB: Persist AI interaction/proposal

    W-->>F: Proposal available
    F-->>U: Show proposal
```

---

# 30. Voice Proposal Confirmation

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant AI as AIService
    participant DOMAIN as OwningService
    participant DB as PostgreSQL

    U->>F: Review proposal
    U->>F: Confirm
    F->>API: Accept proposal
    API->>AI: Validate proposal state
    AI-->>API: Valid

    API->>DOMAIN: Apply structured command
    DOMAIN->>DB: Persist authoritative state
    DB-->>DOMAIN: Success

    DOMAIN-->>API: Applied
    API-->>F: Updated state
    F-->>U: Result
```

---

# 31. AI Roadmap Extraction

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant J as JobDispatcher
    participant W as Worker
    participant AI as AIProvider
    participant V as AIValidator
    participant DB as PostgreSQL

    U->>F: Request roadmap extraction
    F->>API: Input
    API->>J: Create AI job
    J-->>F: Job ID

    W->>AI: Minimal authorized context
    AI-->>W: Structured output

    W->>V: Validate schema + domain
    V-->>W: Valid proposal

    W->>DB: Save interaction + proposal

    W-->>F: Proposal ready
    F-->>U: Review
```

---

# 32. Invalid AI Output

```mermaid
flowchart TB

    AI["AI Provider"]

    OUTPUT["Model Output"]

    SCHEMA["Schema Validation"]

    DOMAIN["Domain Validation"]

    PROPOSAL["Proposal"]

    FAILURE["AI Validation Failure"]

    AI --> OUTPUT
    OUTPUT --> SCHEMA

    SCHEMA -->|invalid| FAILURE
    SCHEMA -->|valid| DOMAIN

    DOMAIN -->|invalid| FAILURE
    DOMAIN -->|valid| PROPOSAL
```

Invalid output must never directly enter authoritative tables.

---

# 33. Timetable Import

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant FILE as FileService
    participant J as JobDispatcher
    participant W as Worker
    participant OCR as OCR/Vision
    participant CAL as CalendarService
    participant DB as PostgreSQL

    U->>F: Select timetable
    F->>API: Upload file
    API->>FILE: Validate file
    FILE->>DB: Store metadata
    API->>J: Queue processing

    W->>OCR: Extract timetable
    OCR-->>W: Candidate events

    W->>W: Validate candidates
    W->>DB: Save proposal

    W-->>F: Proposal ready
    F-->>U: Review

    U->>F: Confirm
    F->>API: Confirm timetable
    API->>CAL: Create calendar events
    CAL->>DB: Persist events
    DB-->>CAL: Success
    CAL-->>API: Created
    API-->>F: Timetable imported
```

---

# 34. Timetable Conflict

```mermaid
flowchart TB

    EVENTS["Extracted Events"]

    VALIDATE["Calendar Validation"]

    CONFLICT{"Conflict?"}

    PROPOSAL["Show Conflict / Proposal"]

    CONFIRM["User Decision"]

    PERSIST["Persist Confirmed Events"]

    EVENTS --> VALIDATE
    VALIDATE --> CONFLICT

    CONFLICT -->|yes| PROPOSAL
    PROPOSAL --> CONFIRM
    CONFIRM --> PERSIST

    CONFLICT -->|no| PERSIST
```

---

# 35. File Processing Failure

```mermaid
sequenceDiagram

    participant J as Worker
    participant FILE as FileService
    participant STORAGE as Object Storage
    participant DB as PostgreSQL

    J->>FILE: Process file
    FILE->>STORAGE: Read object
    STORAGE-->>FILE: File

    alt Processing succeeds
        FILE->>DB: Mark processed
    else Unsupported file
        FILE->>DB: Mark rejected
    else Processing failure
        FILE->>DB: Mark failed
        FILE-->>J: Retryable/permanent error
    end
```

---

# 36. Notification Workflow

Notifications follow:

```text
business event
 ↓
notification intent
 ↓
persist notification
 ↓
queue delivery
 ↓
provider/local delivery
 ↓
delivery status
```

---

# 37. Notification Sequence

```mermaid
sequenceDiagram

    participant DOMAIN as Domain/Application
    participant DB as PostgreSQL
    participant J as JobDispatcher
    participant W as Worker
    participant FCM as FCM/Notification Provider
    participant F as Flutter

    DOMAIN->>DB: Create notification
    DOMAIN->>J: Queue delivery
    J-->>W: Job
    W->>FCM: Send
    FCM-->>W: Delivery result
    W->>DB: Update notification status
    FCM-->>F: Notification
```

---

# 38. Minimum Viable Day

Minimum Viable Day protects against total plan collapse.

Concept:

```text
full plan
 ↓
capacity reduction
 ↓
select critical work
 ↓
minimum viable workload
```

---

# 39. Minimum Viable Day Flow

```mermaid
flowchart TB

    PLAN["Daily Plan"]

    CHANGE["Capacity Loss"]

    REASSESS["Assess Remaining Capacity"]

    CRITICAL["Identify Critical Tasks"]

    MVP["Minimum Viable Day"]

    SCHEDULE["Rebuild Schedule"]

    PLAN --> CHANGE
    CHANGE --> REASSESS
    REASSESS --> CRITICAL
    CRITICAL --> MVP
    MVP --> SCHEDULE
```

---

# 40. Deadline Change

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant T as TaskService
    participant J as JobDispatcher
    participant S as Scheduler

    U->>F: Change deadline
    F->>API: Update deadline
    API->>T: Validate
    T-->>API: Updated
    API-->>F: Deadline saved

    API->>J: Replanning job
    J->>S: Recalculate
```

---

# 41. New Task Impact

```mermaid
flowchart TB

    NEW["New Task"]

    VALIDATE["Validate Task"]

    PERSIST["Persist"]

    IMPACT["Assess Schedule Impact"]

    REPLAN["Replan if Necessary"]

    NEW --> VALIDATE
    VALIDATE --> PERSIST
    PERSIST --> IMPACT
    IMPACT --> REPLAN
```

---

# 42. Task Cancellation

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant T as TaskService
    participant S as SchedulingService
    participant DB as PostgreSQL

    F->>API: Cancel task
    API->>T: Cancel
    T->>DB: Update task
    DB-->>T: Success
    T->>S: Remove/recalculate schedule impact
    S->>DB: Persist new schedule state
    T-->>API: Cancelled
    API-->>F: Updated state
```

---

# 43. Goal Completion Impact

```mermaid
flowchart TB

    COMPLETE["Complete Goal"]

    VALIDATE["Validate Goal"]

    ROADMAP["Assess Related Roadmaps"]

    TASKS["Assess Active Tasks"]

    SCHEDULE["Assess Schedule Blocks"]

    PROGRESS["Finalize Progress"]

    AUDIT["Audit"]

    COMPLETE --> VALIDATE
    VALIDATE --> ROADMAP
    ROADMAP --> TASKS
    TASKS --> SCHEDULE
    SCHEDULE --> PROGRESS
    PROGRESS --> AUDIT
```

Exact cancellation/archive behavior must follow explicit product policy.

---

# 44. Weekly Review

The weekly review compares:

```text
planned work
actual work
completion
missed work
remaining effort
goal progress
```

---

# 45. Weekly Review Flow

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant D as Dashboard
    participant P as Progress
    participant S as Scheduling
    participant DB as PostgreSQL

    U->>F: Open weekly review
    F->>API: Request weekly summary

    API->>D: Build summary
    D->>P: Query progress
    D->>S: Query schedule
    D->>DB: Query targets/tasks

    DB-->>D: Data
    P-->>D: Progress
    S-->>D: Planning data

    D-->>API: Weekly review
    API-->>F: Summary
    F-->>U: Review
```

---

# 46. Weekly Review Recalculation

```mermaid
flowchart LR

    PLAN["Planned"]

    ACTUAL["Actual"]

    GAP["Gap"]

    LEARN["Observed Behavior"]

    ADJUST["Adjust Planning Inputs"]

    NEXT["Next Schedule"]

    PLAN --> GAP
    ACTUAL --> GAP
    GAP --> LEARN
    LEARN --> ADJUST
    ADJUST --> NEXT
```

---

# 47. Dashboard Workflow

Dashboard is a composition layer.

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant D as DashboardService
    participant G as GoalService
    participant T as TaskService
    participant S as SchedulingService
    participant P as ProgressService

    F->>API: Dashboard request
    API->>D: Build dashboard

    D->>G: Get goal summary
    D->>T: Get task summary
    D->>S: Get today's schedule
    D->>P: Get progress summary

    G-->>D: Goals
    T-->>D: Tasks
    S-->>D: Schedule
    P-->>D: Progress

    D-->>API: Dashboard DTO
    API-->>F: Dashboard
```

---

# 48. Dashboard Rule

Dashboard does not:

```text
own tasks
own goals
own schedule
own progress
```

It only composes them.

---

# 49. Offline Workflow

Flutter may cache safe application data locally.

```mermaid
sequenceDiagram

    participant F as Flutter
    participant CACHE as Local Cache
    participant API as FastAPI
    participant DB as PostgreSQL

    F->>CACHE: Read cached state
    CACHE-->>F: Cached state
    F-->>F: Render

    F->>API: Sync request
    API->>DB: Query authoritative state
    DB-->>API: State
    API-->>F: Fresh state
    F->>CACHE: Update cache
```

---

# 50. Offline Mutation

Only explicitly supported operations should be queued offline.

```mermaid
flowchart TB

    ACTION["User Mutation"]

    ONLINE{"Online?"}

    API["Send API Request"]

    QUEUE["Local Pending Mutation"]

    SYNC["Sync When Online"]

    CONFLICT["Conflict Resolution"]

    ACTION --> ONLINE

    ONLINE -->|yes| API
    ONLINE -->|no| QUEUE
    QUEUE --> SYNC
    SYNC --> API
    API --> CONFLICT
```

---

# 51. Offline Conflict

Server state remains authoritative.

Conflict handling may use:

```text
version
last-known state
operation semantics
user confirmation
```

Do not blindly overwrite server state.

---

# 52. Integration Disconnect

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant I as IntegrationService
    participant DB as PostgreSQL
    participant J as JobDispatcher

    U->>F: Disconnect integration
    F->>API: Disconnect
    API->>I: Disconnect
    I->>DB: Mark disconnected
    I->>J: Cancel/revoke pending sync jobs where applicable
    I-->>API: Disconnected
    API-->>F: Updated integration
```

Historical normalized data should not be deleted blindly.

---

# 53. OAuth Connection

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant P as Provider
    participant I as IntegrationService
    participant DB as PostgreSQL

    F->>API: Start OAuth
    API-->>F: Authorization URL
    F->>P: Authorization
    P-->>F: Callback/deep link
    F->>API: Exchange authorization result
    API->>P: Exchange securely
    P-->>API: Tokens
    API->>I: Create integration
    I->>DB: Persist protected integration metadata
    API-->>F: Connected
```

---

# 54. Job Creation

```mermaid
sequenceDiagram

    participant S as Application Service
    participant DB as PostgreSQL
    participant O as Outbox
    participant Q as Queue
    participant W as Worker

    S->>DB: BEGIN
    S->>DB: Create job
    S->>O: Create outbox event
    S->>DB: COMMIT

    O->>Q: Publish job ID
    Q->>W: Deliver
    W->>DB: Claim job
```

The exact outbox use depends on whether job creation must be atomic with the initiating business mutation.

---

# 55. Worker Execution

```mermaid
sequenceDiagram

    participant Q as Queue
    participant W as Worker
    participant J as JobRepository
    participant S as ApplicationService
    participant DB as PostgreSQL

    Q->>W: Job ID
    W->>J: Claim job
    J->>DB: Atomic claim
    DB-->>J: Claimed

    W->>S: Execute capability
    S->>DB: Persist result

    alt Success
        W->>J: Mark succeeded
    else Retryable
        W->>J: Mark retrying
    else Permanent failure
        W->>J: Mark failed
    end
```

---

# 56. Job Duplicate Delivery

Queue delivery may be at-least-once.

```mermaid
flowchart TB

    DELIVER["Job Delivered"]

    CLAIM["Attempt Claim"]

    IDEMPOTENCY["Check Idempotency"]

    EXECUTE["Execute"]

    RESULT["Persist Result"]

    DELIVER --> CLAIM
    CLAIM --> IDEMPOTENCY
    IDEMPOTENCY -->|new| EXECUTE
    IDEMPOTENCY -->|already applied| RESULT
    EXECUTE --> RESULT
```

Business operations must be safe under duplicate execution.

---

# 57. Retry Workflow

```mermaid
flowchart TB

    ERROR["Job Error"]

    CLASSIFY{"Retryable?"}

    PERMANENT["Permanent Failure"]

    ATTEMPTS{"Attempts Remaining?"}

    BACKOFF["Backoff + Jitter"]

    QUEUE["Requeue"]

    ERROR --> CLASSIFY
    CLASSIFY -->|no| PERMANENT
    CLASSIFY -->|yes| ATTEMPTS
    ATTEMPTS -->|yes| BACKOFF
    BACKOFF --> QUEUE
    ATTEMPTS -->|no| PERMANENT
```

---

# 58. Dead-Letter Workflow

```mermaid
flowchart LR

    JOB["Repeated Failure"]

    DLQ["Dead-Letter / Failed State"]

    ALERT["Operational Alert"]

    INSPECT["Operator Inspection"]

    REPLAY["Safe Replay"]

    JOB --> DLQ
    DLQ --> ALERT
    ALERT --> INSPECT
    INSPECT --> REPLAY
```

Replay must be idempotent and reviewed before re-execution.

---

# 59. AI Job Failure

```mermaid
flowchart TB

    REQUEST["AI Job"]

    PROVIDER["AI Provider"]

    TIMEOUT["Timeout"]

    INVALID["Invalid Output"]

    RATE["Rate Limit"]

    RETRY["Retry"]

    FAIL["Failed"]

    PROPOSAL["Validated Proposal"]

    REQUEST --> PROVIDER

    PROVIDER --> TIMEOUT
    PROVIDER --> INVALID
    PROVIDER --> RATE
    PROVIDER --> PROPOSAL

    TIMEOUT --> RETRY
    RATE --> RETRY
    INVALID --> FAIL

    RETRY --> PROVIDER
```

Invalid semantic output should not necessarily be retried indefinitely.

---

# 60. Security-Sensitive Workflow

Every user mutation follows:

```mermaid
flowchart LR

    REQUEST["Request"]

    AUTH["Authenticate"]

    OWNER["Authorize Ownership"]

    VALIDATE["Validate Input"]

    DOMAIN["Apply Domain Rules"]

    PERSIST["Persist"]

    AUDIT["Audit if Required"]

    RESPONSE["Response"]

    REQUEST --> AUTH
    AUTH --> OWNER
    OWNER --> VALIDATE
    VALIDATE --> DOMAIN
    DOMAIN --> PERSIST
    PERSIST --> AUDIT
    AUDIT --> RESPONSE
```

---

# 61. Unauthorized Access

```mermaid
flowchart TB

    REQUEST["Request"]

    AUTH{"Authenticated?"}

    OWNER{"Authorized?"}

    PROCESS["Process"]

    UNAUTH["401"]

    FORBIDDEN["403 / Safe Not-Found"]

    REQUEST --> AUTH
    AUTH -->|no| UNAUTH
    AUTH -->|yes| OWNER
    OWNER -->|no| FORBIDDEN
    OWNER -->|yes| PROCESS
```

The exact 403 vs not-found policy must follow API security conventions.

---

# 62. Rate-Limited Request

```mermaid
flowchart TB

    REQUEST["Request"]

    LIMITER["Rate Limiter"]

    ALLOWED{"Allowed?"}

    SERVICE["Service"]

    RETRY["429 Response"]

    REQUEST --> LIMITER
    LIMITER --> ALLOWED
    ALLOWED -->|yes| SERVICE
    ALLOWED -->|no| RETRY
```

---

# 63. Error Response Workflow

```mermaid
flowchart TB

    ERROR["Internal Error"]

    CLASSIFY["Central Error Handler"]

    SAFE["Safe Public Error"]

    LOG["Structured Log"]

    TRACE["Request / Correlation ID"]

    CLIENT["Client Response"]

    ERROR --> CLASSIFY
    CLASSIFY --> SAFE
    CLASSIFY --> LOG
    LOG --> TRACE
    SAFE --> CLIENT
```

Never expose stack traces or secrets to clients.

---

# 64. Observability Workflow

```mermaid
flowchart LR

    REQUEST["Request"]

    LOG["Structured Logs"]

    METRIC["Metrics"]

    TRACE["Tracing"]

    AUDIT["Audit"]

    OBS["Observability Platform"]

    REQUEST --> LOG
    REQUEST --> METRIC
    REQUEST --> TRACE
    REQUEST --> AUDIT

    LOG --> OBS
    METRIC --> OBS
    TRACE --> OBS
```

---

# 65. Important Correlation Identifiers

Where applicable:

```text
request_id
correlation_id
job_id
entity_id
schedule_version_id
integration_id
```

These allow multi-step workflows to be reconstructed.

---

# 66. End-to-End New User Flow

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant AUTH as Supabase Auth
    participant API as FastAPI
    participant P as Profile
    participant G as Goals
    participant R as Roadmaps
    participant T as Tasks
    participant S as Scheduler
    participant DB as PostgreSQL

    U->>F: Sign up
    F->>AUTH: Create account
    AUTH-->>F: Session

    F->>API: Initialize profile
    API->>P: Create profile
    P->>DB: Persist
    DB-->>P: Created

    U->>F: Create goal
    F->>API: Goal
    API->>G: Create
    G->>DB: Persist

    U->>F: Create roadmap
    F->>API: Roadmap
    API->>R: Create
    R->>DB: Persist

    U->>F: Create tasks
    F->>API: Tasks
    API->>T: Create
    T->>DB: Persist

    U->>F: Generate schedule
    F->>API: Schedule request
    API->>S: Plan
    S->>DB: Read planning context
    S->>DB: Persist schedule

    API-->>F: Initial plan
    F-->>U: Show plan
```

---

# 67. End-to-End Daily Execution

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant T as TaskService
    participant P as ProgressService
    participant S as Scheduling
    participant DB as PostgreSQL
    participant J as Jobs

    U->>F: Start scheduled task
    F->>API: Start task
    API->>T: Start
    T->>DB: Update status
    API-->>F: Started

    U->>F: Record work
    F->>API: Partial progress
    API->>T: Record progress
    T->>P: Record
    P->>DB: Persist

    U->>F: Complete task
    F->>API: Complete
    API->>T: Complete
    T->>DB: Persist

    T->>J: Optional replan
    J->>S: Recalculate

    S->>DB: Persist updated schedule
    API-->>F: Current state
```

---

# 68. End-to-End Adaptive Loop

```mermaid
flowchart TB

    PLAN["Schedule"]

    WORK["User Executes"]

    DATA["Completion / Activity / Missed Work"]

    OBSERVE["Observe"]

    COMPARE["Compare Planned vs Actual"]

    DECISION["Planning Impact"]

    REPLAN["Dynamic Rescheduler"]

    VALIDATE["Validate"]

    NEWPLAN["New Schedule"]

    PLAN --> WORK
    WORK --> DATA
    DATA --> OBSERVE
    OBSERVE --> COMPARE
    COMPARE --> DECISION
    DECISION --> REPLAN
    REPLAN --> VALIDATE
    VALIDATE --> NEWPLAN
    NEWPLAN --> WORK
```

---

# 69. Plan vs Reality

The system must distinguish:

```text
planned
actual
remaining
```

Example:

```text
planned = 120 min
actual = 60 min
remaining = 60 min
```

The next plan uses remaining work rather than pretending the original plan was completed.

---

# 70. Deadline Pressure Flow

```mermaid
flowchart TB

    DEADLINE["Deadline Approaches"]

    CONTEXT["Current Planning Context"]

    URGENCY["Calculate Urgency"]

    CAPACITY["Assess Available Capacity"]

    PRIORITIZE["Prioritize Work"]

    SCHEDULE["Generate Schedule"]

    VALIDATE["Validate Feasibility"]

    DEADLINE --> CONTEXT
    CONTEXT --> URGENCY
    URGENCY --> CAPACITY
    CAPACITY --> PRIORITIZE
    PRIORITIZE --> SCHEDULE
    SCHEDULE --> VALIDATE
```

---

# 71. Impossible Schedule

When requirements exceed available capacity:

```text
do not fabricate a feasible plan
```

Instead:

```text
identify infeasibility
show affected work
show constraints
provide alternatives
allow user decision
```

---

# 72. Infeasibility Workflow

```mermaid
flowchart TB

    INPUT["Planning Inputs"]

    SCHED["Scheduler"]

    CHECK["Feasibility Check"]

    FEASIBLE{"Feasible?"}

    PERSIST["Persist Schedule"]

    EXPLAIN["Explain Infeasibility"]

    OPTIONS["Generate Safe Alternatives"]

    USER["User Decision"]

    INPUT --> SCHED
    SCHED --> CHECK
    CHECK --> FEASIBLE

    FEASIBLE -->|yes| PERSIST
    FEASIBLE -->|no| EXPLAIN
    EXPLAIN --> OPTIONS
    OPTIONS --> USER
```

---

# 73. User Decision on Infeasibility

Possible actions:

```text
reduce scope
change deadline
increase availability
change priority
remove task
keep unscheduled
```

The system must not silently perform these critical changes.

---

# 74. Planning Preferences

Preferences are soft constraints.

```mermaid
flowchart LR

    HARD["Hard Constraints"]

    SOFT["Soft Preferences"]

    SCHED["Scheduler"]

    HARD --> SCHED
    SOFT --> SCHED

    SCHED --> PLAN["Plan"]
```

---

# 75. Preference Conflict

If:

```text
preferred evening
```

conflicts with:

```text
deadline feasibility
```

the scheduler may use another valid period.

The explanation should identify the actual reason.

---

# 76. Manual Schedule Override

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant S as Scheduling
    participant DB as PostgreSQL

    U->>F: Move schedule block
    F->>API: Override request
    API->>S: Validate override
    S->>S: Check hard constraints

    alt Valid
        S->>DB: Persist manual adjustment
        DB-->>S: Success
        S-->>API: Updated block
        API-->>F: Updated schedule
    else Invalid
        S-->>API: Conflict
        API-->>F: Explain conflict
    end
```

---

# 77. User Control Principle

The system may adapt automatically within safe rules, but critical user-owned decisions remain explicit.

Especially:

```text
deadline changes
goal deletion
roadmap deletion
major scope changes
integration connection
AI proposal acceptance
destructive actions
```

---

# 78. Audit Workflow

```mermaid
sequenceDiagram

    participant S as Service
    participant DB as PostgreSQL
    participant A as AuditService

    S->>DB: Commit business mutation
    S->>A: Record important action
    A->>DB: Append audit record
```

For operations requiring atomic audit persistence, audit insertion should participate in the same transaction where appropriate.

---

# 79. Data Consistency Workflow

```mermaid
flowchart TB

    COMMAND["Command"]

    VALIDATE["Validation"]

    TRANSACTION["Transaction"]

    STATE["Authoritative State"]

    EVENT["Event / Outbox"]

    ASYNC["Async Side Effects"]

    COMMAND --> VALIDATE
    VALIDATE --> TRANSACTION
    TRANSACTION --> STATE
    STATE --> EVENT
    EVENT --> ASYNC
```

---

# 80. External Provider Failure

External failure should not corrupt authoritative state.

```mermaid
flowchart TB

    REQUEST["Application Operation"]

    PROVIDER["External Provider"]

    FAILURE{"Failure?"}

    STATE["Keep / Commit Safe Local State"]

    RETRY["Retry Async"]

    USER["Inform User"]

    REQUEST --> PROVIDER
    PROVIDER --> FAILURE

    FAILURE -->|no| STATE
    FAILURE -->|yes| RETRY
    RETRY --> USER
```

---

# 81. Provider Timeout

```text
provider timeout
 ↓
bounded retry if safe
 ↓
otherwise mark operation pending/failed
 ↓
do not hold database transaction
 ↓
notify user only when useful
```

---

# 82. Provider Rate Limit

```text
429 / rate limit
 ↓
respect provider retry guidance
 ↓
backoff
 ↓
queue
 ↓
retry within limits
```

---

# 83. Integration Reconciliation

Periodic reconciliation may compare:

```text
local normalized state
vs
external provider state
```

and resolve differences through explicit integration rules.

---

# 84. Reconciliation Flow

```mermaid
flowchart LR

    LOCAL["Local State"]

    EXTERNAL["External State"]

    COMPARE["Compare"]

    DIFFERENCE["Difference"]

    RESOLVE["Resolution Policy"]

    PERSIST["Persist"]

    LOCAL --> COMPARE
    EXTERNAL --> COMPARE
    COMPARE --> DIFFERENCE
    DIFFERENCE --> RESOLVE
    RESOLVE --> PERSIST
```

---

# 85. System Restart

The system must recover from:

```text
API restart
worker restart
queue interruption
network failure
provider outage
```

Durable state remains in:

```text
PostgreSQL
object storage
provider state
```

---

# 86. Worker Restart

```mermaid
flowchart TB

    RUNNING["Job Running"]

    CRASH["Worker Crash"]

    LEASE["Lease Expires"]

    RECOVER["Recovery Worker"]

    RETRY["Retry / Resume"]

    RUNNING --> CRASH
    CRASH --> LEASE
    LEASE --> RECOVER
    RECOVER --> RETRY
```

---

# 87. API Restart

Requests in progress may fail.

Client behavior:

```text
retry safe requests
refresh state
avoid duplicate non-idempotent mutation
```

---

# 88. Mobile App Restart

Flutter should restore:

```text
session
safe cached state
pending supported mutations
navigation state where appropriate
```

and reconcile with backend.

---

# 89. Deployment During Jobs

Deployments must account for:

```text
running workers
queued jobs
schema compatibility
job payload versions
provider callbacks
```

Old and new workers may temporarily coexist during rolling deployment.

---

# 90. Job Payload Versioning

Jobs should include:

```text
payload_version
```

when payload schema may evolve.

Workers must either:

```text
support old version
```

or:

```text
migrate/reject safely
```

---

# 91. API Versioning

External API contracts use:

```text
/api/v1
```

Changes should preserve compatibility unless a deliberate breaking version is introduced.

---

# 92. Workflow Acceptance Criteria

A workflow is complete only when:

```text
happy path works
validation works
authorization works
failure path works
retry behavior works where relevant
state is persisted correctly
UI receives correct result
audit/observability exists where required
```

---

# 93. Workflow Test Categories

```text
happy path
validation failure
authorization failure
database failure
provider failure
timeout
duplicate request
duplicate job
stale state
concurrency
offline
retry
rollback/recovery
```

---

# 94. Workflow Test Matrix

| Workflow | Happy | Failure | Security | Retry | Concurrency |
|---|---:|---:|---:|---:|---:|
| Goal creation | ✓ | ✓ | ✓ | — | ✓ |
| Task completion | ✓ | ✓ | ✓ | ✓ | ✓ |
| Schedule generation | ✓ | ✓ | ✓ | ✓ | ✓ |
| Dynamic reschedule | ✓ | ✓ | ✓ | ✓ | ✓ |
| Calendar sync | ✓ | ✓ | ✓ | ✓ | ✓ |
| AI extraction | ✓ | ✓ | ✓ | ✓ | ✓ |
| Timetable import | ✓ | ✓ | ✓ | ✓ | ✓ |
| Notifications | ✓ | ✓ | ✓ | ✓ | ✓ |
| GitHub sync | ✓ | ✓ | ✓ | ✓ | ✓ |
| OAuth | ✓ | ✓ | ✓ | ✓ | ✓ |

---

# 95. Agent Workflow Implementation Rules

Before implementing a workflow:

```text
1. Read IDEA.md.
2. Read PLANNING.md.
3. Read relevant architecture documents.
4. Identify owning module.
5. Identify source of truth.
6. Identify synchronous/asynchronous boundary.
7. Identify transaction boundary.
8. Identify authorization requirement.
9. Identify failure states.
10. Identify retry/idempotency requirement.
11. Implement smallest correct flow.
12. Test happy path.
13. Test failure path.
14. Test security.
15. Test concurrency.
16. Review performance.
17. Review consistency.
18. Update context.md.
19. Update repeated bugs.md if recurring.
20. Commit and follow Git workflow.
```

---

# 96. Agent Rule — Do Not Skip Ownership

Every mutation must answer:

```text
Which module owns this state?
```

If unclear:

```text
stop
resolve ownership
then implement
```

---

# 97. Agent Rule — Do Not Mix Orchestration

Application services orchestrate.

Domain services calculate.

Repositories persist.

Adapters communicate externally.

Workers execute asynchronously.

Do not combine all responsibilities into one function.

---

# 98. Agent Rule — No Hidden Side Effects

A simple CRUD operation should not unexpectedly:

```text
call AI
call Google
send notifications
rebuild entire schedule
```

unless the behavior is explicitly part of the workflow.

Side effects should be:

```text
documented
observable
testable
```

---

# 99. Agent Rule — Async for Expensive Work

Do not put:

```text
OCR
AI
large imports
long synchronization
```

inside a normal request if it can exceed safe request latency.

---

# 100. Agent Rule — Preserve User State

Never silently discard:

```text
user edits
manual schedule overrides
accepted proposals
historical progress
```

during automatic recalculation.

---

# 101. Agent Rule — Explain Adaptation

When automatic planning changes materially:

```text
reason
```

should be available from actual inputs.

Examples:

```text
missed task
new deadline
reduced availability
higher priority task
calendar conflict
```

---

# 102. Agent Rule — Validate Before Persistence

Especially for:

```text
AI output
OCR output
external provider data
client-provided scheduling data
```

---

# 103. Agent Rule — Never Assume External Success

External API response must be:

```text
validated
normalized
persisted only after required checks
```

---

# 104. Agent Rule — No Infinite Retry

Every retryable operation needs:

```text
max attempts
backoff
jitter where appropriate
terminal failure
observability
```

---

# 105. Agent Rule — Idempotency

Any workflow that may be retried must answer:

```text
What happens if this runs twice?
```

If the answer is:

```text
duplicate state
```

the workflow is incomplete.

---

# 106. Agent Rule — Stale State

Before replacing important state:

```text
check current version/state
```

especially for:

```text
schedule
task completion
integration synchronization
offline mutations
```

---

# 107. Agent Rule — No Direct AI Persistence

AI must never directly perform:

```text
INSERT task
UPDATE schedule
DELETE goal
```

without passing through the owning application/domain service.

---

# 108. Agent Rule — Scheduler Authority

No other component may create authoritative schedule blocks by bypassing SchedulingService.

---

# 109. Agent Rule — Database Source of Truth

Do not treat:

```text
Flutter cache
Redis
job payload
AI response
n8n execution data
```

as authoritative application state.

---

# 110. Agent Rule — UI Is a Projection

Flutter should render:

```text
authoritative backend state
+
safe local state
```

rather than implementing its own conflicting business rules.

---

# 111. Workflow Observability

Each important workflow should expose enough telemetry to answer:

```text
What happened?
When?
For whom?
Which request?
Which job?
Which entity?
Which provider?
Why did it fail?
Was it retried?
```

---

# 112. Workflow Performance

Track:

```text
API latency
database latency
scheduler duration
AI latency
provider latency
job queue delay
worker execution time
notification delivery time
```

Use:

```text
p50
p95
p99
```

for meaningful operations.

---

# 113. Workflow Security

Sensitive workflows require:

```text
authentication
authorization
input validation
ownership validation
rate limits
audit where required
safe error handling
secret protection
```

---

# 114. Workflow Definition of Done

```text
✓ Trigger defined
✓ Actor defined
✓ Owning module defined
✓ State transitions defined
✓ Data flow defined
✓ Sync/async boundary defined
✓ Transaction boundary defined
✓ Failure paths defined
✓ Retry strategy defined
✓ Idempotency defined
✓ Authorization defined
✓ Observability defined
✓ User-visible result defined
✓ Tests defined
✓ Agent rules defined
```

---

# 115. Frozen Workflow Invariants

```text
1. PLAN → EXECUTE → OBSERVE → COMPARE → RECALCULATE → PLAN AGAIN is the central adaptive loop.
2. PostgreSQL remains authoritative for durable product state.
3. Every mutation has one owning module.
4. Authentication precedes authorization.
5. Authorization precedes business mutation.
6. Validation precedes persistence.
7. Domain rules precede infrastructure persistence.
8. Expensive AI/file/provider work is asynchronous when appropriate.
9. Workers invoke existing application capabilities.
10. Jobs do not duplicate business logic.
11. Queue delivery is treated as at-least-once.
12. Retryable operations must be idempotent.
13. External calls do not hold unnecessary database transactions.
14. AI output is untrusted.
15. AI proposals are validated before application.
16. Critical AI changes require confirmation where defined.
17. Scheduler is authoritative for generated schedules.
18. Scheduler works from PlanningContext.
19. Scheduler never directly queries PostgreSQL.
20. Hard constraints cannot be silently violated.
21. Infeasible plans are surfaced rather than fabricated.
22. Schedule versions prevent blind stale overwrites.
23. Task state and schedule block state remain distinct.
24. Planned effort and actual effort remain distinguishable.
25. Activity evidence does not automatically equal mastery.
26. External provider data is normalized before persistence.
27. Integration failures do not corrupt local authoritative state.
28. Historical data is not deleted casually.
29. Dashboard is a projection/composition layer.
30. Flutter cache is not authoritative.
31. n8n is not the core business workflow engine.
32. Important state changes are observable.
33. Errors exposed to users are safe and actionable.
34. Automatic adaptation must preserve explicit user control over critical decisions.
35. Every workflow must have a tested failure path.
36. Every asynchronous workflow must have recovery behavior.
37. Every cross-module mutation follows module ownership.
38. Every production workflow must be testable independently of UI.
39. No workflow may introduce a second source of truth.
40. Workflow complexity must remain proportional to the business requirement.
