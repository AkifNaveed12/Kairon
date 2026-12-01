# 11 — Domain Model and UML Architecture

## Adaptive Personal Planning System

**Document type:** Domain model, UML class architecture, aggregates, entities, value objects, domain services, state machines, invariants  
**Diagram ID:** A11  
**Status:** Baseline domain-model specification  
**Depends on:** `01-system-context.md`, `02-high-level-system-architecture.md`, `03-low-level-backend-architecture.md`, `05-backend-module-architecture.md`, `06-modular-monolith-boundaries.md`, `07-request-and-data-flow.md`, `08-async-background-job-architecture.md`, `09-deployment-architecture.md`, `10-database-architecture-and-data-model.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`  
**Purpose:** Define the business/domain model independently from HTTP, ORM, provider SDKs, Flutter widgets, and infrastructure details.

---

# 1. Domain Model Purpose

The domain model defines:

```text
what the system means
what entities exist
what state they own
what invariants must hold
how state changes
which domain services perform calculations
how modules interact
```

It does not define:

```text
HTTP routes
Flutter widgets
SQL queries
ORM sessions
provider SDK calls
deployment details
```

---

# 2. Domain Architecture Principle

The domain layer sits between application orchestration and infrastructure.

```text
API / Job Handler
       ↓
Application Service
       ↓
Domain Model / Domain Service
       ↓
Repository / Adapter
       ↓
Infrastructure
```

---

# 3. Domain Independence

Domain logic must not depend directly on:

```text
FastAPI
SQLAlchemy
Supabase SDK
Google SDK
GitHub SDK
Notion SDK
LLM SDK
FCM SDK
Flutter
HTTP
```

---

# 4. Domain Building Blocks

The model contains:

```text
Entities
Value Objects
Aggregates
Domain Services
Domain Policies
Domain Events
State Machines
Repositories as interfaces
```

---

# 5. Entity

An entity has:

```text
stable identity
state
lifecycle
business behavior
```

Examples:

```text
Goal
Roadmap
RoadmapItem
Task
CalendarEvent
ScheduleVersion
ScheduleBlock
WeeklyTarget
Integration
Job
AIProposal
```

---

# 6. Value Object

A value object is defined by its value rather than identity.

Examples:

```text
TimeRange
DateRange
Duration
Priority
Deadline
ScheduleSlot
Timezone
TaskEstimate
Percentage
```

Value objects should be immutable where practical.

---

# 7. Aggregate

An aggregate is a consistency boundary.

It defines:

```text
root entity
owned state
allowed mutations
invariants
transaction boundary
```

Do not treat every table as an aggregate automatically.

---

# 8. Aggregate Root Principle

External code should normally interact with:

```text
aggregate root
```

rather than mutating child entities independently.

Example:

```text
Roadmap
 ↓
RoadmapItems
```

Roadmap owns the consistency of its item hierarchy.

---

# 9. Domain Module Map

```mermaid
flowchart TB

    PROFILE["Profile Domain"]

    GOALS["Goals Domain"]

    ROADMAPS["Roadmaps Domain"]

    RESOURCES["Resources Domain"]

    TASKS["Tasks Domain"]

    AVAILABILITY["Availability Domain"]

    CALENDAR["Calendar Domain"]

    SCHEDULING["Scheduling Domain"]

    TARGETS["Weekly Targets Domain"]

    PROGRESS["Progress Domain"]

    NOTIFICATIONS["Notifications Domain"]

    INTEGRATIONS["Integrations Domain"]

    AI["AI Domain"]

    FILES["Files / Timetable Domain"]

    JOBS["Background Jobs Domain"]

    AUDIT["Audit Domain"]

    PROFILE --> GOALS
    GOALS --> ROADMAPS
    ROADMAPS --> TASKS
    RESOURCES --> TASKS

    AVAILABILITY --> SCHEDULING
    CALENDAR --> SCHEDULING
    TASKS --> SCHEDULING
    TARGETS --> SCHEDULING

    TASKS --> PROGRESS
    GOALS --> PROGRESS
    ROADMAPS --> PROGRESS

    AI --> GOALS
    AI --> ROADMAPS

    FILES --> CALENDAR

    INTEGRATIONS --> CALENDAR
    INTEGRATIONS --> PROGRESS

    JOBS --> AI
    JOBS --> FILES
    JOBS --> INTEGRATIONS
    JOBS --> NOTIFICATIONS

    AUDIT -. observes .-> PROFILE
    AUDIT -. observes .-> TASKS
    AUDIT -. observes .-> SCHEDULING
```

---

# 10. User Profile Domain

## Aggregate Root

```text
Profile
```

Responsibilities:

```text
identity-linked application profile
timezone
locale
stable preferences
notification preferences
```

Profile does not own:

```text
goals
tasks
roadmaps
```

Those remain separate aggregates.

---

# 11. Goal Aggregate

```text
Goal
```

Owns:

```text
goal identity
title
description
priority
dates
status
```

May reference:

```text
Roadmap
```

but does not directly own roadmap internals.

---

# 12. Goal Invariants

Examples:

```text
goal belongs to one user
target date cannot violate start semantics
completed goal has completion state
archived goal cannot silently receive active planning work
```

Exact rules depend on product decisions.

---

# 13. Goal State Machine

```mermaid
stateDiagram-v2

    [*] --> ACTIVE

    ACTIVE --> PAUSED
    PAUSED --> ACTIVE

    ACTIVE --> COMPLETED
    PAUSED --> COMPLETED

    ACTIVE --> ARCHIVED
    PAUSED --> ARCHIVED
    COMPLETED --> ARCHIVED

    ARCHIVED --> [*]
```

---

# 14. Roadmap Aggregate

```text
Roadmap
```

Owns:

```text
roadmap metadata
ordered roadmap items
hierarchical item relationships
roadmap lifecycle
```

---

# 15. Roadmap Item

A roadmap item represents:

```text
structured objective
learning topic
milestone
sub-goal
```

It may contain children.

---

# 16. Roadmap Hierarchy

```mermaid
flowchart TB

    ROOT["Roadmap"]

    ITEM1["Roadmap Item"]

    ITEM2["Roadmap Item"]

    ITEM3["Roadmap Item"]

    ITEM4["Roadmap Item"]

    ROOT --> ITEM1
    ROOT --> ITEM2
    ITEM1 --> ITEM3
    ITEM1 --> ITEM4
```

---

# 17. Roadmap Invariants

```text
item belongs to exactly one roadmap
parent belongs to same roadmap
item cannot parent itself
sequence is deterministic
roadmap ownership is inherited by its items
```

---

# 18. Resource Domain

Resources represent:

```text
learning/reference material
```

Examples:

```text
YouTube
documentation
article
course
book
repository
file
```

Resources may be linked to tasks and roadmap items.

---

# 19. Resource Invariants

```text
resource ownership is explicit
external URLs are validated
provider metadata is normalized
deleted resources do not silently break task semantics
```

---

# 20. Task Aggregate

Task is one of the most important execution entities.

```text
Task
```

owns:

```text
status
priority
estimate
remaining effort
deadline
planning constraints
completion state
version
```

---

# 21. Task Lifecycle

```mermaid
stateDiagram-v2

    [*] --> PENDING

    PENDING --> IN_PROGRESS
    PENDING --> BLOCKED
    PENDING --> CANCELLED

    BLOCKED --> PENDING
    BLOCKED --> CANCELLED

    IN_PROGRESS --> COMPLETED
    IN_PROGRESS --> BLOCKED
    IN_PROGRESS --> CANCELLED

    COMPLETED --> [*]
    CANCELLED --> [*]
```

---

# 22. Task Invariants

```text
remaining effort >= 0
original estimate > 0 where required
minimum block <= maximum block where both exist
completed task has completed_at
cancelled task is not scheduled as active work
version increases on protected mutations
```

---

# 23. Task Estimate Model

```text
original_estimate
        +
observed work
        ↓
remaining_effort
```

The scheduler uses current remaining effort.

It should not continuously overwrite the original estimate.

---

# 24. Task Completion

Completing a task may trigger:

```text
progress update
activity record
weekly target update
schedule recalculation
notification
audit event
```

These are application-level consequences.

The Task aggregate remains responsible for valid task state transition.

---

# 25. Partial Completion

A partial completion may update:

```text
remaining effort
progress
activity
```

without changing:

```text
original estimate
```

---

# 26. Task Dependency

Dependency represents:

```text
predecessor
        ↓
successor
```

Example:

```text
Learn Python functions
        ↓
Build ML preprocessing
```

---

# 27. Dependency Invariants

```text
predecessor != successor
same owner
no dependency cycle
valid task references
```

Cycle detection belongs to domain/application validation.

---

# 28. Dependency Graph

```mermaid
flowchart LR

    A["Task A"]

    B["Task B"]

    C["Task C"]

    D["Task D"]

    A --> B
    A --> C
    B --> D
    C --> D
```

---

# 29. Availability Domain

Availability describes when a user can work.

It is distinct from:

```text
calendar commitments
```

because:

```text
availability = possible working time
commitment = already occupied time
```

---

# 30. Availability Value Object

```text
TimeRange
```

may represent:

```text
start_time
end_time
timezone
```

---

# 31. Availability Rules

Examples:

```text
Monday 18:00–22:00 available
Tuesday 09:00–12:00 unavailable
Saturday 10:00–14:00 preferred
```

---

# 32. Calendar Event Domain

Calendar events represent:

```text
occupied time
```

They may originate from:

```text
local user input
Google Calendar
future integrations
```

---

# 33. Calendar Event Invariants

```text
end > start
event belongs to user
external identity is scoped to integration
all-day semantics are explicit
timezone semantics are preserved
```

---

# 34. Scheduling Domain

Scheduling is a dedicated domain because it contains complex business logic.

Core components:

```text
PlanningContext
ConstraintSet
TaskPriorityPolicy
SlotSuitabilityPolicy
TaskAllocator
ScheduleValidator
Scheduler
DynamicRescheduler
ScheduleExplanation
```

---

# 35. Planning Context

PlanningContext is a read-only snapshot used by the scheduler.

It may contain:

```text
tasks
dependencies
deadlines
remaining effort
availability
calendar commitments
existing schedule
preferences
weekly targets
current time
timezone
```

---

# 36. Planning Context Rule

The scheduler should operate on:

```text
PlanningContext
```

rather than directly querying PostgreSQL.

This keeps scheduling logic deterministic and testable.

---

# 37. Planning Context Diagram

```mermaid
flowchart TB

    TASKS["Tasks"]

    AVAIL["Availability"]

    CAL["Calendar"]

    TARGETS["Weekly Targets"]

    PREFS["Preferences"]

    EXISTING["Existing Schedule"]

    CONTEXT["PlanningContext"]

    TASKS --> CONTEXT
    AVAIL --> CONTEXT
    CAL --> CONTEXT
    TARGETS --> CONTEXT
    PREFS --> CONTEXT
    EXISTING --> CONTEXT
```

---

# 38. Constraint Categories

Constraints are divided into:

```text
hard constraints
soft constraints
```

---

# 39. Hard Constraints

Examples:

```text
fixed calendar event
task dependency
deadline feasibility
availability boundary
minimum block requirement
overlap prevention
```

Hard constraints cannot be violated.

---

# 40. Soft Constraints

Examples:

```text
preferred study time
preferred task order
focus-time preference
balanced workload
preferred resource
```

Soft constraints may be violated when necessary.

---

# 41. Constraint Priority

```text
hard constraint
    >
soft preference
```

The scheduler must never sacrifice a hard constraint merely to improve a preference score.

---

# 42. Schedule Slot

A `ScheduleSlot` value object represents:

```text
start
end
duration
```

It may also contain:

```text
timezone
```

---

# 43. Slot Validity

A candidate slot is valid only when:

```text
within availability
not overlapping commitment
satisfies task dependencies
satisfies task constraints
fits remaining effort
```

---

# 44. Task Priority

Priority should be represented explicitly.

Potential factors:

```text
deadline urgency
importance
remaining effort
dependency impact
weekly target
user priority
```

The exact scoring function belongs to scheduler policy.

---

# 45. Scheduler

The Scheduler transforms:

```text
PlanningContext
```

into:

```text
CandidateSchedule
```

---

# 46. Scheduler Contract

Conceptually:

```python
schedule(
    context: PlanningContext
) -> CandidateSchedule
```

The scheduler should be deterministic for the same relevant input state where practical.

---

# 47. Candidate Schedule

A candidate schedule contains:

```text
schedule version metadata
candidate blocks
warnings
unscheduled tasks
explanation metadata
```

It is not authoritative until validated and persisted.

---

# 48. Schedule Validator

Validator checks:

```text
hard constraints
overlaps
dependency order
time bounds
task allocation
version consistency
```

---

# 49. Scheduler Pipeline

```mermaid
flowchart LR

    CONTEXT["PlanningContext"]

    PRIORITY["Prioritize Tasks"]

    SLOTS["Generate Candidate Slots"]

    ALLOCATE["Allocate Tasks"]

    VALIDATE["Validate"]

    CANDIDATE["Candidate Schedule"]

    CONTEXT --> PRIORITY
    PRIORITY --> SLOTS
    SLOTS --> ALLOCATE
    ALLOCATE --> VALIDATE
    VALIDATE --> CANDIDATE
```

---

# 50. Dynamic Rescheduler

Dynamic rescheduling reacts to changes such as:

```text
missed task
partial completion
new task
deadline change
availability change
calendar change
task cancellation
```

---

# 51. Rescheduler Contract

Conceptually:

```python
recalculate(
    current_context,
    change
) -> CandidateSchedule
```

---

# 52. Dynamic Rescheduling Flow

```mermaid
flowchart TB

    CHANGE["State Change"]

    DETECT["Detect Planning Impact"]

    CONTEXT["Build Current Context"]

    REPLAN["Dynamic Rescheduler"]

    VALIDATE["Schedule Validator"]

    PERSIST["Persist New Version"]

    CHANGE --> DETECT
    DETECT --> CONTEXT
    CONTEXT --> REPLAN
    REPLAN --> VALIDATE
    VALIDATE --> PERSIST
```

---

# 53. Schedule Version Aggregate

A generated plan should have a version.

```text
ScheduleVersion
```

contains:

```text
version number
generation reason
generated time
status
```

---

# 54. Schedule Block Entity

A schedule block represents:

```text
planned occurrence
```

It may point to:

```text
Task
```

or represent another valid schedule block type.

---

# 55. Schedule Block Invariants

```text
end > start
same user
belongs to schedule version
no forbidden overlap
task reference valid
```

---

# 56. Schedule Replacement

A new schedule should not mutate old schedule history blindly.

Preferred:

```text
new schedule version
 ↓
new blocks
 ↓
old version becomes superseded
```

This improves:

```text
auditability
debugging
comparison
stale-job handling
```

---

# 57. Weekly Target Domain

Weekly targets represent:

```text
desired work for a week
```

They are not equivalent to tasks.

---

# 58. Weekly Target Invariants

```text
week_start < week_end
target values are non-negative
target belongs to user
scope is explicit
```

---

# 59. Progress Domain

Progress records are measurements/evidence.

They may reference:

```text
task
goal
roadmap
```

---

# 60. Progress Principle

Progress should be:

```text
traceable
attributable
timestamped
measurable
```

---

# 61. Progress Aggregation

Potential hierarchy:

```text
Activity
 ↓
Task progress
 ↓
Roadmap progress
 ↓
Goal progress
```

Aggregation rules must be explicit.

---

# 62. Activity Domain

Activity is evidence that something happened.

Examples:

```text
task session
GitHub commit
resource interaction
manual study session
```

---

# 63. Activity Invariants

```text
activity belongs to user
occurred_at is explicit
source is explicit
external identity is deduplicated where applicable
```

---

# 64. Notification Domain

Notification represents:

```text
user-facing message intent
```

Delivery is separate.

---

# 65. Notification State

```mermaid
stateDiagram-v2

    [*] --> PENDING

    PENDING --> SCHEDULED
    PENDING --> SENT
    SCHEDULED --> SENT

    SENT --> READ
    SENT --> FAILED

    FAILED --> RETRYING
    RETRYING --> SENT
    RETRYING --> FAILED

    READ --> [*]
    SENT --> [*]
    FAILED --> [*]
```

Exact lifecycle can be simplified for channels that do not require delivery tracking.

---

# 66. Integration Domain

Integration represents an external connection.

Examples:

```text
Google Calendar
GitHub
Notion
YouTube
```

---

# 67. Integration Invariants

```text
provider is known
ownership is explicit
scopes are recorded
credential references are protected
status is explicit
sync state is recoverable
```

---

# 68. Integration Adapter Boundary

```text
Domain
 ↓
Integration Application Service
 ↓
Provider Adapter
 ↓
External Provider
```

Provider-specific models must not leak into the core domain.

---

# 69. Background Job Domain

Job represents:

```text
asynchronous execution state
```

It does not own the business state created by the job.

---

# 70. Job State Machine

```mermaid
stateDiagram-v2

    [*] --> QUEUED

    QUEUED --> RUNNING
    RUNNING --> SUCCEEDED
    RUNNING --> RETRYING
    RUNNING --> FAILED
    RUNNING --> CANCELLED

    RETRYING --> QUEUED

    SUCCEEDED --> [*]
    FAILED --> [*]
    CANCELLED --> [*]
```

---

# 71. Job Invariants

```text
attempt_count >= 0
attempt_count <= max_attempts
terminal jobs do not return to queued
job ownership is explicit
idempotency is defined for retryable operations
```

---

# 72. AI Domain

AI is an assisting domain.

It can:

```text
understand
extract
summarize
propose
explain
```

It cannot silently become authoritative over:

```text
database state
schedule state
permissions
critical user decisions
```

---

# 73. AI Interaction

Represents:

```text
an AI-assisted operation
```

Examples:

```text
goal extraction
roadmap extraction
voice understanding
planning explanation
timetable interpretation
```

---

# 74. AI Proposal

AI Proposal is a structured candidate change.

Examples:

```text
GoalProposal
RoadmapProposal
TaskProposal
ScheduleProposal
TimetableProposal
```

A generic proposal abstraction may be used internally, while domain-specific schemas remain explicit.

---

# 75. AI Proposal Lifecycle

```mermaid
stateDiagram-v2

    [*] --> GENERATED

    GENERATED --> VALIDATED
    VALIDATED --> AWAITING_CONFIRMATION

    AWAITING_CONFIRMATION --> ACCEPTED
    AWAITING_CONFIRMATION --> REJECTED
    AWAITING_CONFIRMATION --> EXPIRED

    ACCEPTED --> APPLIED
    REJECTED --> [*]
    EXPIRED --> [*]
    APPLIED --> [*]
```

---

# 76. AI Domain Rule

The AI output path is:

```text
AI output
 ↓
schema validation
 ↓
domain validation
 ↓
proposal
 ↓
user confirmation where required
 ↓
owning service
 ↓
authoritative state
```

---

# 77. Timetable Import Domain

Timetable import converts:

```text
unstructured file
```

into:

```text
candidate calendar events
```

---

# 78. Timetable Extraction

```mermaid
flowchart LR

    FILE["File"]

    OCR["OCR / Vision"]

    STRUCTURE["Structured Candidates"]

    VALIDATE["Domain Validation"]

    PROPOSAL["Timetable Proposal"]

    CONFIRM["User Confirmation"]

    CALENDAR["Calendar Service"]

    FILE --> OCR
    OCR --> STRUCTURE
    STRUCTURE --> VALIDATE
    VALIDATE --> PROPOSAL
    PROPOSAL --> CONFIRM
    CONFIRM --> CALENDAR
```

---

# 79. Timetable Domain Invariants

```text
event start < event end
candidate belongs to user
duplicate candidates are controlled
timezone is explicit
recurring semantics are explicit
hard commitments cannot overlap incorrectly
```

---

# 80. File Domain

File object represents:

```text
stored binary metadata
```

It does not represent the business meaning extracted from the file.

---

# 81. File vs Timetable

Important distinction:

```text
File
= binary artifact

Timetable Proposal
= interpreted business data
```

---

# 82. Audit Domain

Audit captures:

```text
important actions
state changes
security-sensitive events
```

It is append-oriented.

---

# 83. Domain Event

A domain event represents:

```text
something meaningful happened
```

Examples:

```text
TaskCompleted
GoalCompleted
ScheduleGenerated
CalendarChanged
IntegrationRevoked
AIProposalAccepted
```

---

# 84. Domain Event Rule

Domain events may trigger:

```text
notifications
background jobs
analytics
integration synchronization
```

but event consumers must not bypass module ownership.

---

# 85. Domain Event Flow

```mermaid
flowchart TB

    AGGREGATE["Aggregate"]

    EVENT["Domain Event"]

    APPLICATION["Application Event Handler"]

    JOB["Background Job"]

    SERVICE["Owning / Target Service"]

    AGGREGATE --> EVENT
    EVENT --> APPLICATION
    APPLICATION --> JOB
    JOB --> SERVICE
```

---

# 86. Domain Events vs Database Events

Domain events describe:

```text
business meaning
```

Database triggers describe:

```text
database mutation
```

Do not replace domain architecture with uncontrolled database triggers.

---

# 87. Repository Interfaces

Domain/application code may depend on repository abstractions such as:

```text
TaskRepository
GoalRepository
RoadmapRepository
CalendarRepository
ScheduleRepository
ProgressRepository
IntegrationRepository
JobRepository
```

Implementations belong to infrastructure.

---

# 88. Repository Rule

Repository interface expresses:

```text
what data operation is required
```

not:

```text
how SQL is written
```

---

# 89. Domain Service

Use a domain service when logic:

```text
does not naturally belong to one entity
```

Examples:

```text
Scheduler
DynamicRescheduler
DependencyValidator
ProgressCalculator
ScheduleValidator
```

---

# 90. Domain Service Rule

Do not create:

```text
GodDomainService
```

with unrelated business operations.

Each service should have one coherent responsibility.

---

# 91. Value Object Diagram

```mermaid
classDiagram

    class TimeRange {
        +start
        +end
        +duration()
        +contains()
        +overlaps()
    }

    class DateRange {
        +start
        +end
        +contains()
    }

    class Duration {
        +minutes
        +isPositive()
    }

    class Priority {
        +value
        +compare()
    }

    class ScheduleSlot {
        +start
        +end
        +duration()
        +isValid()
    }

    class TaskEstimate {
        +originalMinutes
        +remainingMinutes
        +reduce()
    }

    class Timezone {
        +name
        +isValid()
    }
```

---

# 92. Core Domain UML

```mermaid
classDiagram

    class Goal {
        +UUID id
        +UUID userId
        +String title
        +GoalStatus status
        +Date startDate
        +Date targetDate
        +activate()
        +pause()
        +complete()
        +archive()
    }

    class Roadmap {
        +UUID id
        +UUID goalId
        +String title
        +RoadmapStatus status
        +addItem()
        +removeItem()
        +reorderItem()
    }

    class RoadmapItem {
        +UUID id
        +UUID roadmapId
        +UUID parentId
        +String title
        +int sequence
        +changeStatus()
    }

    class Task {
        +UUID id
        +UUID roadmapItemId
        +TaskStatus status
        +Priority priority
        +Duration originalEstimate
        +Duration remainingEffort
        +complete()
        +start()
        +block()
        +cancel()
        +recordPartialWork()
    }

    class TaskDependency {
        +UUID predecessorId
        +UUID successorId
        +DependencyType type
    }

    Goal "1" --> "*" Roadmap
    Roadmap "1" --> "*" RoadmapItem
    RoadmapItem "1" --> "*" RoadmapItem
    RoadmapItem "1" --> "*" Task
    Task "1" --> "*" TaskDependency
```

---

# 93. Scheduling UML

```mermaid
classDiagram

    class PlanningContext {
        +tasks
        +dependencies
        +availability
        +calendarEvents
        +existingSchedule
        +weeklyTargets
        +preferences
        +timezone
        +stateVersion
    }

    class Scheduler {
        +schedule(context) CandidateSchedule
    }

    class DynamicRescheduler {
        +recalculate(context, change) CandidateSchedule
    }

    class ScheduleValidator {
        +validate(candidate, context) ValidationResult
    }

    class CandidateSchedule {
        +blocks
        +warnings
        +unscheduledTasks
    }

    class ScheduleVersion {
        +id
        +versionNumber
        +reason
        +status
    }

    class ScheduleBlock {
        +id
        +taskId
        +start
        +end
        +status
        +type
    }

    Scheduler --> PlanningContext
    Scheduler --> CandidateSchedule
    DynamicRescheduler --> PlanningContext
    DynamicRescheduler --> CandidateSchedule
    Scheduler --> ScheduleValidator
    DynamicRescheduler --> ScheduleValidator
    CandidateSchedule --> ScheduleValidator
    ScheduleVersion --> ScheduleBlock
```

---

# 94. AI UML

```mermaid
classDiagram

    class AIInteraction {
        +UUID id
        +UUID userId
        +AIInteractionType type
        +AIInteractionStatus status
        +start()
        +complete()
        +fail()
    }

    class AIProposal {
        +UUID id
        +ProposalType type
        +ProposalStatus status
        +validate()
        +accept()
        +reject()
        +expire()
        +apply()
    }

    class AIValidator {
        +validate(output)
    }

    class AIService {
        +extractGoal()
        +extractRoadmap()
        +interpretVoice()
        +explainPlan()
    }

    AIInteraction "1" --> "*" AIProposal
    AIService --> AIInteraction
    AIService --> AIValidator
    AIValidator --> AIProposal
```

---

# 95. Background Job UML

```mermaid
classDiagram

    class Job {
        +UUID id
        +JobType type
        +JobStatus status
        +int attemptCount
        +int maxAttempts
        +String idempotencyKey
        +queue()
        +start()
        +retry()
        +succeed()
        +fail()
        +cancel()
    }

    class JobHandler {
        <<interface>>
        +handle(job)
    }

    class JobDispatcher {
        +dispatch(command)
    }

    class RetryPolicy {
        +isRetryable(error)
        +nextDelay(attempt)
    }

    class JobRepository {
        <<interface>>
        +create(job)
        +claim(id)
        +update(job)
    }

    JobDispatcher --> Job
    JobDispatcher --> JobRepository
    JobHandler --> Job
    Job --> RetryPolicy
```

---

# 96. Integration UML

```mermaid
classDiagram

    class Integration {
        +UUID id
        +Provider provider
        +IntegrationStatus status
        +connect()
        +disconnect()
        +markExpired()
        +markError()
    }

    class ProviderAdapter {
        <<interface>>
        +connect()
        +refresh()
        +sync()
        +disconnect()
    }

    class GoogleCalendarAdapter
    class GitHubAdapter
    class NotionAdapter
    class YouTubeAdapter

    ProviderAdapter <|.. GoogleCalendarAdapter
    ProviderAdapter <|.. GitHubAdapter
    ProviderAdapter <|.. NotionAdapter
    ProviderAdapter <|.. YouTubeAdapter

    Integration --> ProviderAdapter
```

---

# 97. Aggregate Boundary Diagram

```mermaid
flowchart TB

    subgraph GOAL_AGG["Goal Aggregate"]
        GOAL["Goal"]
    end

    subgraph ROADMAP_AGG["Roadmap Aggregate"]
        ROADMAP["Roadmap"]
        ITEM["Roadmap Items"]
    end

    subgraph TASK_AGG["Task Aggregate"]
        TASK["Task"]
    end

    subgraph SCHEDULE_AGG["Schedule Aggregate"]
        VERSION["Schedule Version"]
        BLOCK["Schedule Blocks"]
    end

    subgraph AI_AGG["AI Proposal Aggregate"]
        INTERACTION["AI Interaction"]
        PROPOSAL["AI Proposal"]
    end

    GOAL --> ROADMAP
    ROADMAP --> TASK
    TASK --> SCHEDULE_AGG
    INTERACTION --> PROPOSAL
```

The arrows represent relationships, not permission to bypass aggregate boundaries.

---

# 98. Aggregate Mutation Rule

Preferred:

```text
Application Service
 ↓
Aggregate Root
 ↓
validate invariant
 ↓
state change
 ↓
repository
```

Avoid:

```text
service
 ↓
random child entity mutation
```

---

# 99. Cross-Aggregate Coordination

Cross-aggregate workflows belong in application services.

Example:

```text
Task completion
 ↓
Task aggregate
 ↓
Progress service
 ↓
Weekly target service
 ↓
optional scheduler job
```

The Task aggregate should not directly mutate all those modules.

---

# 100. Transaction vs Aggregate

An aggregate is a domain consistency boundary.

A database transaction may contain:

```text
multiple aggregates
```

when an application workflow requires atomic persistence.

Do not force every cross-module workflow into one huge transaction.

---

# 101. Domain Invariant Categories

Invariants should be categorized:

```text
identity
ownership
state
temporal
dependency
scheduling
security
external synchronization
```

---

# 102. Identity Invariants

Examples:

```text
entity has stable ID
external identity is scoped
job ID is unique
```

---

# 103. Ownership Invariants

```text
user-owned entity belongs to exactly one owner
related user-owned entities cannot cross tenants
```

---

# 104. State Invariants

Examples:

```text
completed task cannot return to pending accidentally
terminal job cannot retry
archived roadmap cannot silently become active
```

---

# 105. Temporal Invariants

Examples:

```text
end > start
deadline semantics valid
week start precedes week end
schedule block fits valid time
```

---

# 106. Dependency Invariants

Examples:

```text
no self dependency
no cycle
predecessor completed before dependent work where required
```

---

# 107. Scheduling Invariants

```text
hard commitments are not violated
schedule blocks do not overlap illegally
task allocation does not exceed remaining effort
dependencies are respected
schedule version is current when committed
```

---

# 108. Security Invariants

```text
unauthorized user cannot mutate entity
AI cannot bypass confirmation requirements
worker cannot bypass ownership
integration cannot access another user's resources
```

---

# 109. External Synchronization Invariants

```text
external IDs are stable
duplicate imports are controlled
sync cursor is consistent
revoked integration does not continue indefinitely
```

---

# 110. Domain Command Pattern

Application commands may conceptually be:

```text
CreateGoal
UpdateGoal
CompleteTask
RecordTaskProgress
CreateRoadmap
AddRoadmapItem
GenerateSchedule
RecalculateSchedule
ConnectIntegration
SyncIntegration
AcceptAIProposal
ImportTimetable
```

Commands describe intent.

---

# 111. Query Pattern

Queries retrieve state without mutating it.

Examples:

```text
GetGoal
GetRoadmap
ListTasks
GetSchedule
GetWeeklyTargets
GetDashboard
GetJobStatus
GetNotifications
```

---

# 112. Command vs Query

```text
Command
= changes state

Query
= reads state
```

Keep this distinction clear even if implementation does not use full CQRS.

---

# 113. Domain Error Model

Domain errors should be explicit.

Examples:

```text
InvalidStateTransition
InvalidTimeRange
DependencyCycle
DeadlineViolation
ScheduleConflict
StaleSchedule
UnauthorizedOperation
InvalidProposal
IntegrationStateError
```

---

# 114. Domain Error Rule

Errors should describe:

```text
business failure
```

not:

```text
SQLAlchemyError
HTTPException
Provider SDK exception
```

Infrastructure errors are translated before reaching domain/application semantics.

---

# 115. Domain Result

Where useful, domain services may return:

```text
success result
validation result
candidate
decision
```

rather than raising generic exceptions for expected business outcomes.

---

# 116. Scheduler Explanation

The scheduler may produce explanation metadata:

```text
deadline urgency
availability
dependency
preference
```

The explanation should describe actual scheduling factors.

It must not invent reasons.

---

# 117. Scheduler Determinism

For the same:

```text
PlanningContext
scheduler version
configuration
```

the result should be deterministic where practical.

Randomized optimization must use controlled seeds if deterministic testing is required.

---

# 118. Scheduler Strategy Boundary

V1 may use:

```text
deterministic heuristic scheduler
```

Later:

```text
OR-Tools
```

The rest of the application should depend on:

```text
Scheduler interface
```

rather than a specific algorithm.

---

# 119. Scheduler Interface

Conceptually:

```python
class Scheduler:
    def generate(self, context: PlanningContext) -> CandidateSchedule:
        ...
```

Implementation may later become:

```text
HeuristicScheduler
ORToolsScheduler
```

without changing module contracts.

---

# 120. AI Provider Boundary

Likewise:

```python
class AIProvider:
    ...
```

allows:

```text
Groq
OpenAI
other provider
local model
```

to remain infrastructure choices.

---

# 121. Voice Domain Boundary

Voice processing should result in:

```text
structured intent/proposal
```

not direct database mutation.

---

# 122. Timetable Domain Boundary

Vision/OCR output should become:

```text
candidate events
```

before:

```text
calendar service
```

persists them.

---

# 123. Domain Purity

Pure domain logic should be executable in unit tests without:

```text
database
network
Flutter
provider
```

---

# 124. Domain Test Example

Given:

```text
task remaining effort = 120 minutes
availability = 60 minutes
```

scheduler allocation should never create:

```text
150-minute block
```

when maximum block rules prohibit it.

---

# 125. Dependency Test Example

Given:

```text
Task A → Task B
```

the scheduler cannot place:

```text
B before A
```

if the dependency requires A completion first.

---

# 126. Schedule Conflict Test

Given:

```text
calendar event 10:00–11:00
```

the scheduler must not create:

```text
task block 10:30–11:30
```

because the hard commitment is violated.

---

# 127. Stale Schedule Test

Given:

```text
schedule job created from version 4
current state version = 5
```

the job must not blindly overwrite version 5.

---

# 128. AI Proposal Test

Given:

```text
AI output contains invalid task duration
```

the proposal must be rejected by validation.

---

# 129. Aggregate Testing

Each aggregate should have:

```text
valid transitions
invalid transitions
invariant violations
boundary values
ownership cases
concurrency-sensitive cases where applicable
```

---

# 130. Domain Integration Testing

Cross-module workflows should test:

```text
Task
→ Progress
→ Weekly Target
→ Scheduling
```

without requiring UI.

---

# 131. Domain Architecture Test Matrix

| Area | Unit | Integration | E2E |
|---|---:|---:|---:|
| Goal lifecycle | ✓ | ✓ | ✓ |
| Roadmap hierarchy | ✓ | ✓ | ✓ |
| Task lifecycle | ✓ | ✓ | ✓ |
| Dependencies | ✓ | ✓ | ✓ |
| Scheduler | ✓ | ✓ | ✓ |
| Rescheduler | ✓ | ✓ | ✓ |
| Progress | ✓ | ✓ | ✓ |
| AI validation | ✓ | ✓ | ✓ |
| Timetable parsing | ✓ | ✓ | ✓ |
| Jobs | ✓ | ✓ | ✓ |
| Integrations | ✓ | ✓ | ✓ |

---

# 132. Domain Security Gate

```text
[ ] Ownership rules explicit
[ ] State transitions protected
[ ] AI cannot bypass domain validation
[ ] Scheduler cannot violate hard constraints
[ ] Workers preserve authorization
[ ] External IDs scoped
[ ] Sensitive data excluded from domain logs
```

---

# 133. Domain Performance Gate

```text
[ ] Scheduler bounded
[ ] Dependency traversal bounded
[ ] No unnecessary provider calls
[ ] PlanningContext built efficiently
[ ] Domain algorithms profiled when needed
[ ] Large graphs handled safely
[ ] No accidental O(N²) hot paths without justification
```

---

# 134. Agent Domain Implementation Procedure

```text
1. Identify business capability.
2. Identify owning module.
3. Identify aggregate.
4. Identify entities.
5. Identify value objects.
6. Identify invariants.
7. Define state transitions.
8. Define domain service if needed.
9. Define repository interface.
10. Keep infrastructure out of domain.
11. Write unit tests first for critical rules.
12. Integrate through application service.
13. Add persistence implementation.
14. Add API/job integration.
15. Test cross-module behavior.
16. Review security.
17. Review performance.
18. Update context.md.
19. Update repeated bugs.md if necessary.
20. Review final diff.
```

---

# 135. Agent Rule — Domain First

When a requirement changes business behavior:

```text
understand domain rule first
```

before modifying:

```text
route
controller
ORM
Flutter screen
```

---

# 136. Agent Rule — No ORM-Driven Domain

Do not design business behavior merely because:

```text
the ORM model has a field
```

Business meaning comes first.

---

# 137. Agent Rule — No Anemic Critical Entities

Entities with meaningful invariants should expose domain operations rather than allowing unrestricted field mutation everywhere.

---

# 138. Agent Rule — No God Aggregate

Do not create:

```text
UserAggregate
```

containing:

```text
all goals
all tasks
all schedules
all integrations
```

This would create excessive coupling and transactions.

---

# 139. Agent Rule — No Cross-Module Table Mutation

If another module owns a state:

```text
call its service/interface
```

Do not bypass it through ORM access.

---

# 140. Agent Rule — No Provider Types in Domain

Avoid:

```text
GoogleEvent
GitHubCommit
OpenAIResponse
```

inside core domain models.

Map them to internal domain representations.

---

# 141. Agent Rule — No HTTP in Domain

Never place:

```text
HTTPException
Request
Response
FastAPI dependency
```

inside domain classes.

---

# 142. Agent Rule — No Database Session in Domain

Never inject:

```text
SQLAlchemy Session
```

into pure domain entities.

---

# 143. Agent Rule — AI Is Untrusted

Treat model output as:

```text
untrusted structured input
```

even when it conforms syntactically to JSON.

---

# 144. Agent Rule — Scheduler Is Authority

AI may propose:

```text
schedule changes
```

but the Scheduler validates and determines actual schedule output.

---

# 145. Agent Rule — Preserve Meaning

If renaming a domain field:

```text
search all references
migration impact
API impact
Flutter impact
tests
documentation
```

Do not perform isolated renames.

---

# 146. Domain Definition of Done

```text
✓ Entity ownership clear
✓ Aggregate boundaries clear
✓ Value objects identified
✓ Domain services identified
✓ State machines defined
✓ Invariants defined
✓ Cross-module rules defined
✓ Repository boundaries defined
✓ Provider boundaries defined
✓ AI boundary defined
✓ Scheduler boundary defined
✓ Error model defined
✓ Tests defined
✓ Security reviewed
✓ Performance reviewed
✓ Agent rules defined
✓ Context update required
```

---

# 147. Frozen Domain Invariants

```text
1. Domain logic is independent of HTTP.
2. Domain logic is independent of ORM.
3. Domain logic is independent of provider SDKs.
4. Entities have stable identity.
5. Value objects are defined by value.
6. Aggregates define consistency boundaries.
7. Aggregate roots control important child mutations.
8. Cross-aggregate orchestration belongs in application services.
9. Goal owns goal lifecycle.
10. Roadmap owns roadmap structure.
11. Task owns executable-work state.
12. Dependencies are validated as a graph.
13. Availability and commitments are distinct concepts.
14. Scheduler consumes PlanningContext.
15. Scheduler does not query PostgreSQL directly.
16. Hard constraints cannot be traded for soft preferences.
17. Candidate schedules are validated before persistence.
18. Schedule versions group generated plans.
19. Schedule blocks represent planned occurrences, not tasks themselves.
20. Dynamic rescheduling reacts to observed state changes.
21. Progress is traceable to records.
22. Activity is evidence, not automatic mastery.
23. AI output is untrusted.
24. AI proposals require validation.
25. Critical AI changes require explicit confirmation where defined.
26. AI cannot directly own authoritative state.
27. External provider models do not leak into domain models.
28. Background jobs execute domain/application capabilities.
29. Job state is separate from business result state.
30. Domain events describe business meaning.
31. Domain errors are infrastructure-independent.
32. Important invariants are tested independently of infrastructure.
33. Domain complexity remains bounded and modular.
34. One business concept has one authoritative owner.
35. Domain behavior is designed before transport implementation.
```

---

# 148. Final Domain Architecture

```mermaid
flowchart TB

    subgraph APPLICATION["Application Layer"]
        COMMAND["Command / Query"]
        SERVICE["Application Service"]
    end

    subgraph DOMAIN["Domain Layer"]
        AGG["Aggregates"]
        ENTITY["Entities"]
        VO["Value Objects"]
        RULES["Domain Policies"]
        SCHED["Scheduler / Domain Services"]
        EVENTS["Domain Events"]
    end

    subgraph PORTS["Domain/Application Ports"]
        REPO["Repository Interfaces"]
        PROVIDER["Provider Interfaces"]
    end

    subgraph INFRA["Infrastructure"]
        ORM["ORM / Repository Implementation"]
        DB[("PostgreSQL")]
        ADAPTER["Provider Adapters"]
        EXT["External Providers"]
    end

    COMMAND --> SERVICE
    SERVICE --> AGG
    SERVICE --> SCHED

    AGG --> ENTITY
    ENTITY --> VO
    AGG --> RULES
    SCHED --> RULES
    AGG --> EVENTS

    SERVICE --> REPO
    SERVICE --> PROVIDER

    REPO --> ORM
    ORM --> DB

    PROVIDER --> ADAPTER
    ADAPTER --> EXT
```

---

# 149. Final Domain Flow

The canonical business execution path is:

```text
USER INTENT
    ↓
APPLICATION COMMAND
    ↓
APPLICATION SERVICE
    ↓
LOAD CURRENT STATE
    ↓
DOMAIN / AGGREGATE
    ↓
VALIDATE INVARIANTS
    ↓
DOMAIN SERVICE IF REQUIRED
    ↓
PERSIST THROUGH REPOSITORY
    ↓
DOMAIN EVENT / JOB IF REQUIRED
    ↓
AUTHORITATIVE STATE
```

For scheduling:

```text
CURRENT STATE
    ↓
PLANNING CONTEXT
    ↓
CONSTRAINTS
    ↓
SCHEDULER
    ↓
CANDIDATE SCHEDULE
    ↓
VALIDATOR
    ↓
SCHEDULE VERSION
    ↓
SCHEDULE BLOCKS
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
SCHEMA VALIDATION
    ↓
DOMAIN VALIDATION
    ↓
PROPOSAL
    ↓
USER CONFIRMATION
    ↓
OWNING SERVICE
    ↓
AUTHORITATIVE STATE
```

The domain model therefore remains the central semantic layer connecting:

```text
USER INTENT
+
APPLICATION SERVICES
+
BUSINESS RULES
+
SCHEDULING
+
AI PROPOSALS
+
PERSISTENCE
```

without coupling the product to:

```text
HTTP
ORM
Flutter
AI provider
calendar provider
queue
deployment platform
```

This document is the domain/UML reference point for subsequent workflow, security, AI orchestration, and implementation-level architecture documents.
