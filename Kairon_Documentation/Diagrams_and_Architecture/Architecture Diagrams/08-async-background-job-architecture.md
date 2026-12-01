# 08 — Async and Background Job Architecture

## Adaptive Personal Planning System

**Document type:** Architecture — Jobs, Workers, Queues, Retries, Events, Async Processing  
**Diagram ID:** A08  
**Status:** Baseline asynchronous-processing specification  
**Depends on:** `01-system-context.md`, `02-high-level-system-architecture.md`, `03-low-level-backend-architecture.md`, `05-backend-module-architecture.md`, `06-modular-monolith-boundaries.md`, `07-request-and-data-flow.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`  
**Purpose:** Define how expensive, slow, retryable, scheduled, and externally dependent work is executed outside normal synchronous request paths while preserving correctness, security, observability, idempotency, and module ownership.

---

# 1. Purpose

The system contains operations that should not block an ordinary HTTP request.

Examples:

```text
AI processing
voice transcription
timetable OCR / vision extraction
large file processing
Google Calendar synchronization
GitHub activity synchronization
Notion synchronization
notification delivery
analytics aggregation
scheduled maintenance
cache refresh
bulk processing
```

These operations require a controlled asynchronous architecture.

The central principle is:

> **Background jobs execute existing application capabilities; they do not create a second business-logic system.**

---

# 2. Async Architecture Model

```text
FASTAPI REQUEST
      ↓
VALIDATE
      ↓
CREATE JOB
      ↓
PERSIST JOB
      ↓
ENQUEUE
      ↓
RETURN ACCEPTED STATUS
      ↓
WORKER
      ↓
MODULE SERVICE
      ↓
DOMAIN / PROVIDER
      ↓
PERSIST RESULT
      ↓
UPDATE JOB STATUS
      ↓
NOTIFY / POLL / REFRESH
```

---

# 3. Why Async Processing Exists

Use background processing when work is:

```text
slow
expensive
retryable
external
CPU-heavy
I/O-heavy
large
user-independent
periodic
```

Do not use a background job merely because an operation exists.

Simple fast CRUD remains synchronous.

---

# 4. Synchronous vs Asynchronous Decision

| Operation | Default |
|---|---|
| Get task | Sync |
| Create task | Sync |
| Update task | Sync |
| Complete task | Sync unless recalculation is expensive |
| Get dashboard | Sync |
| Generate schedule | Sync if bounded and fast enough |
| Large schedule recalculation | Async if required |
| AI chat | Sync for short responses |
| Large AI extraction | Async |
| Voice transcription | Async |
| Timetable OCR | Async |
| Timetable vision extraction | Async |
| File processing | Async |
| Google Calendar full sync | Async |
| GitHub activity sync | Async |
| Notification delivery | Async |
| Email/push batch | Async |
| Analytics aggregation | Async |
| Maintenance | Async |

The decision should be based on measured workload and user experience, not arbitrary preference.

---

# 5. Core Architecture

```mermaid
flowchart TB

    CLIENT["Flutter"]

    API["FastAPI"]

    DISPATCH["Job Dispatcher"]

    JOBDB[("Job State / PostgreSQL")]

    QUEUE["Queue / Broker"]

    WORKER["Worker"]

    SERVICE["Existing Application Service"]

    DOMAIN["Domain Logic"]

    REPO["Repository"]

    DB[("PostgreSQL")]

    PROVIDER["External Provider"]

    RESULT["Persisted Result"]

    NOTIFY["Notification / Status Update"]

    CLIENT --> API
    API --> DISPATCH
    DISPATCH --> JOBDB
    DISPATCH --> QUEUE
    QUEUE --> WORKER
    WORKER --> SERVICE
    SERVICE --> DOMAIN
    DOMAIN --> REPO
    REPO --> DB

    SERVICE --> PROVIDER
    PROVIDER --> SERVICE

    SERVICE --> RESULT
    RESULT --> DB

    SERVICE --> NOTIFY
    NOTIFY --> CLIENT
```

---

# 6. Architectural Invariant

Workers must use the same business services as the API whenever possible.

Preferred:

```text
API
 ↓
TaskService

Worker
 ↓
TaskService
```

Avoid:

```text
API
 ↓
TaskService

Worker
 ↓
duplicate TaskBusinessLogic
```

Duplicate business logic eventually diverges.

---

# 7. Async Boundary

The asynchronous boundary is:

```text
API PROCESS
     │
     │ durable job
     ▼
QUEUE / BROKER
     │
     ▼
WORKER PROCESS
```

The job itself must contain enough information for reliable processing without depending on temporary in-memory state.

---

# 8. Job State

A job should have an explicit lifecycle.

Minimum:

```text
queued
running
succeeded
failed
```

Optional:

```text
retrying
cancelled
expired
```

The exact states should be standardized rather than invented independently by each feature.

---

# 9. Job Lifecycle

```mermaid
stateDiagram-v2

    [*] --> QUEUED

    QUEUED --> RUNNING: worker claims job

    RUNNING --> SUCCEEDED: operation succeeds
    RUNNING --> RETRYING: retryable failure
    RUNNING --> FAILED: permanent failure
    RUNNING --> CANCELLED: cancellation accepted

    RETRYING --> QUEUED: retry scheduled

    SUCCEEDED --> [*]
    FAILED --> [*]
    CANCELLED --> [*]
```

---

# 10. Job Record

Conceptually a job may contain:

```text
id
type
status
owner/user scope
payload reference
attempt count
max attempts
created_at
started_at
finished_at
next_attempt_at
error code
safe error message
request_id
correlation_id
result reference
```

Do not store sensitive raw payloads unnecessarily.

---

# 11. Job Payload Rule

Prefer:

```text
entity IDs
job parameters
version identifiers
small structured metadata
```

Avoid putting large objects directly into the queue.

Bad:

```text
entire timetable PDF
entire database graph
huge AI prompt
```

Preferred:

```text
file_id
user_id
operation
version
```

Worker retrieves required authorized data.

---

# 12. Job Ownership

Every job must have a clear owner.

Example:

```text
timetable_import
→ Timetable Import module

calendar_sync
→ Integrations module

notification_delivery
→ Notifications module

ai_roadmap_extraction
→ AI module
```

The worker infrastructure executes jobs but does not own their business semantics.

---

# 13. Job Type Registry

Job types should be explicit.

Conceptually:

```text
AI_ROADMAP_EXTRACTION
VOICE_TRANSCRIPTION
TIMETABLE_PROCESSING
CALENDAR_SYNC
GITHUB_SYNC
NOTION_SYNC
NOTIFICATION_DELIVERY
SCHEDULE_RECALCULATION
ANALYTICS_AGGREGATION
```

Avoid arbitrary string-based job behavior without validation.

---

# 14. Job Dispatcher

The dispatcher translates:

```text
application request
```

into:

```text
durable job
```

Responsibilities:

```text
validate job request
create job record
assign correlation/request metadata
enqueue job
return job identifier
```

It does not execute the business operation itself.

---

# 15. Queue

The queue provides:

```text
delivery
buffering
worker coordination
backpressure
retry scheduling where supported
```

The queue is not the source of truth for product state.

PostgreSQL remains authoritative.

---

# 16. Queue vs Database

```text
PostgreSQL
= durable application/job state

Queue
= execution transport
```

If a queue message disappears:

```text
job state should still make recovery possible
```

where durable processing is required.

---

# 17. Worker

Workers are responsible for:

```text
claim job
load job context
execute module capability
handle success
handle failure
retry when appropriate
update job state
emit status/event where required
```

Workers should not bypass application services.

---

# 18. Worker Architecture

```mermaid
flowchart TB

    QUEUE["Queue"]

    WORKER["Worker"]

    CLAIM["Claim Job"]

    DISPATCH["Job Handler Dispatcher"]

    HANDLER["Typed Job Handler"]

    SERVICE["Application Service"]

    RESULT["Result"]

    STATUS["Job Status Update"]

    QUEUE --> WORKER
    WORKER --> CLAIM
    CLAIM --> DISPATCH
    DISPATCH --> HANDLER
    HANDLER --> SERVICE
    SERVICE --> RESULT
    RESULT --> STATUS
```

---

# 19. Job Handler

A job handler should be thin.

Preferred:

```python
async def handle_calendar_sync(job):
    return await integration_service.sync_calendar(...)
```

Avoid putting large business algorithms directly inside:

```text
worker.py
```

---

# 20. Handler Registry

Conceptually:

```text
Job Type
   ↓
Handler
   ↓
Application Service
```

Example:

```text
CALENDAR_SYNC
    ↓
CalendarSyncHandler
    ↓
IntegrationService.sync_calendar()
```

This makes job routing explicit and testable.

---

# 21. Job Context

A worker should construct:

```text
JobContext
```

containing safe execution metadata such as:

```text
job_id
request_id
correlation_id
user scope
attempt
```

Avoid global mutable worker state.

---

# 22. User Scope

A background job must retain the correct ownership context.

Example:

```text
job.user_id
 ↓
authorization scope
 ↓
repository filters
 ↓
user-owned data
```

Never allow a worker to accidentally process another user's data because a job payload omitted ownership context.

---

# 23. Authorization in Workers

Background execution still requires authorization semantics.

The worker must verify:

```text
job is valid
job owner is valid
target resource belongs to owner
operation is allowed
```

Do not treat:

```text
worker = trusted
```

as permission to ignore ownership checks.

---

# 24. Service Role Security

If workers require privileged database operations:

```text
worker
 ↓
restricted server-side credentials
```

Credentials must never reach:

```text
Flutter
logs
job payloads
queue messages
AI prompts
```

Use least privilege.

---

# 25. Job Idempotency

Every retryable job should ask:

```text
Can this job safely execute twice?
```

If no:

```text
add idempotency protection
```

Examples:

```text
calendar event creation
notification sending
external synchronization
file processing
AI submission
```

---

# 26. Idempotency Key

A job may carry:

```text
idempotency_key
```

or derive a deterministic operation key from:

```text
job type
user
target entity
operation
source version
```

The exact strategy depends on the operation.

---

# 27. Idempotent Job Flow

```mermaid
flowchart TB

    JOB["Job"]

    KEY["Operation Key"]

    CHECK["Check Existing Completion"]

    EXISTS{"Already Completed?"}

    RETURN["Return Existing Result"]

    EXECUTE["Execute"]

    SAVE["Persist Result"]

    JOB --> KEY
    KEY --> CHECK
    CHECK --> EXISTS

    EXISTS -->|Yes| RETURN
    EXISTS -->|No| EXECUTE
    EXECUTE --> SAVE
```

---

# 28. Retry Classification

Errors should be classified:

```text
retryable
non-retryable
unknown
```

Examples:

### Retryable

```text
temporary network failure
provider timeout
429
temporary database connection issue
```

### Non-retryable

```text
invalid input
invalid file type
authorization revoked
schema validation failure
resource permanently missing
```

---

# 29. Retry Flow

```mermaid
flowchart TB

    EXECUTE["Execute Job"]

    RESULT{"Outcome"}

    SUCCESS["Success"]

    RETRYABLE["Retryable Error"]

    PERMANENT["Permanent Error"]

    ATTEMPTS{"Attempts Remaining?"}

    BACKOFF["Backoff"]

    QUEUE["Requeue"]

    FAILED["Mark Failed"]

    EXECUTE --> RESULT

    RESULT -->|Success| SUCCESS
    RESULT -->|Retryable| RETRYABLE
    RESULT -->|Permanent| PERMANENT

    RETRYABLE --> ATTEMPTS
    ATTEMPTS -->|Yes| BACKOFF
    BACKOFF --> QUEUE
    QUEUE --> EXECUTE

    ATTEMPTS -->|No| FAILED
    PERMANENT --> FAILED
```

---

# 30. Exponential Backoff

Retry delays should generally increase:

```text
attempt 1 → short delay
attempt 2 → longer delay
attempt 3 → longer delay
...
```

Use:

```text
exponential backoff
+
jitter
```

where appropriate to prevent synchronized retry storms.

---

# 31. Retry Limits

Never retry indefinitely.

Each job type should define:

```text
max attempts
maximum retry window
backoff strategy
```

---

# 32. Dead-Letter Handling

Jobs that permanently fail after retry exhaustion should become inspectable.

Conceptually:

```text
Failed Job
 ↓
Dead-Letter / Failed State
 ↓
Observability
 ↓
Manual or automated recovery
```

Do not silently discard failed jobs.

---

# 33. Failed Job Data

Store safe diagnostic information:

```text
job type
attempt count
error code
timestamp
request/correlation ID
safe provider status
```

Do not store:

```text
access tokens
full secrets
private credentials
unnecessary private payloads
```

---

# 34. Job Timeout

Every job type needs a bounded execution time.

Example categories:

```text
short
medium
long
```

Exact limits are configuration decisions.

A worker must not hang forever.

---

# 35. Job Heartbeat

Long-running jobs may update:

```text
heartbeat_at
```

or equivalent worker liveness information.

This helps detect:

```text
worker crash
stuck job
orphaned running job
```

---

# 36. Stuck Job Recovery

Conceptually:

```text
RUNNING
 ↓
heartbeat becomes stale
 ↓
recovery process
 ↓
determine worker state
 ↓
retry/requeue safely
```

Recovery must respect idempotency.

---

# 37. Job Lease

For queue systems supporting leases:

```text
worker claims job
 ↓
lease acquired
 ↓
heartbeat/renewal
 ↓
complete
 ↓
lease released
```

If the worker dies, the lease can expire and allow recovery.

---

# 38. Concurrency Control

Do not allow unlimited concurrent jobs.

Define limits by workload.

Example:

```text
AI jobs        → bounded
OCR jobs       → bounded
calendar sync  → bounded
notifications  → higher bounded concurrency
```

The exact values should be measured.

---

# 39. Queue Backpressure

```mermaid
flowchart TB

    PRODUCERS["API / Scheduler / Events"]

    QUEUE["Queue"]

    DEPTH["Queue Depth"]

    LIMIT{"Above Threshold?"}

    THROTTLE["Throttle / Defer"]

    WORKERS["Workers"]

    PRODUCERS --> QUEUE
    QUEUE --> DEPTH
    DEPTH --> LIMIT

    LIMIT -->|No| WORKERS
    LIMIT -->|Yes| THROTTLE
    THROTTLE --> PRODUCERS
```

Backpressure prevents a traffic spike from overwhelming workers or providers.

---

# 40. Provider-Specific Concurrency

External APIs may impose rate limits.

Therefore:

```text
global worker concurrency
```

is not enough.

Some providers may require:

```text
per-provider concurrency
per-user throttling
per-operation throttling
```

---

# 41. AI Queue

AI operations should have controlled concurrency because they may be:

```text
expensive
rate-limited
slow
variable in duration
```

Flow:

```text
AI request
 ↓
AI job
 ↓
queue
 ↓
AI worker
 ↓
AI provider
```

---

# 42. AI Job Security

AI job payload should contain references such as:

```text
user_id
request_id
entity IDs
operation type
```

rather than unnecessary raw private content.

Worker reconstructs authorized context.

---

# 43. AI Job Flow

```mermaid
sequenceDiagram

    participant Flutter
    participant API
    participant JobDB
    participant Queue
    participant Worker
    participant AIService
    participant Provider
    participant DB

    Flutter->>API: Start AI operation
    API->>JobDB: Create job
    API->>Queue: Enqueue job
    API-->>Flutter: Job ID

    Queue->>Worker: Job
    Worker->>AIService: Execute
    AIService->>DB: Load authorized context
    AIService->>Provider: AI request
    Provider-->>AIService: Output
    AIService->>AIService: Validate output
    AIService->>DB: Persist proposal/result
    Worker->>JobDB: Mark succeeded
```

---

# 44. Voice Processing

Voice is naturally asynchronous when transcription or processing is expensive.

Flow:

```text
Audio upload
 ↓
Private storage
 ↓
Voice job
 ↓
Speech-to-text
 ↓
Structured extraction
 ↓
Validation
 ↓
Proposal
 ↓
User confirmation
```

---

# 45. Voice Job Flow

```mermaid
flowchart LR

    AUDIO["Audio"]

    FILE["Private File"]

    JOB["Voice Job"]

    STT["Speech-to-Text"]

    LLM["Structured Extraction"]

    VALIDATE["Validation"]

    PROPOSAL["Proposal"]

    AUDIO --> FILE
    FILE --> JOB
    JOB --> STT
    STT --> LLM
    LLM --> VALIDATE
    VALIDATE --> PROPOSAL
```

---

# 46. Timetable Job

Timetable processing should be decomposed into stages where useful:

```text
file validation
 ↓
OCR / vision
 ↓
candidate extraction
 ↓
normalization
 ↓
conflict detection
 ↓
preview
 ↓
confirmation
```

Do not combine all stages into one unobservable black box.

---

# 47. Timetable Stage Tracking

A job may expose safe progress:

```text
uploaded
processing
extracting
validating
ready_for_review
completed
failed
```

The exact internal states may be richer than the client-facing state.

---

# 48. File Processing Isolation

File processing should have:

```text
resource limits
timeout
size limit
MIME validation
private storage
sandboxing where required
```

Never execute arbitrary uploaded content.

---

# 49. Calendar Sync Job

Calendar synchronization should be:

```text
incremental where supported
idempotent
rate-aware
retryable
observable
```

Avoid full re-sync on every user action.

---

# 50. Calendar Sync Flow

```mermaid
flowchart TB

    TRIGGER["Sync Trigger"]

    JOB["Calendar Sync Job"]

    STATE["Sync Cursor / State"]

    PROVIDER["Google Calendar"]

    NORMALIZE["Normalize"]

    RECONCILE["Reconcile"]

    CALENDAR["Calendar Service"]

    DB[("PostgreSQL")]

    TRIGGER --> JOB
    JOB --> STATE
    STATE --> PROVIDER
    PROVIDER --> NORMALIZE
    NORMALIZE --> RECONCILE
    RECONCILE --> CALENDAR
    CALENDAR --> DB
```

---

# 51. Sync Cursor

Where the provider supports incremental synchronization, persist a safe cursor/token.

Example concept:

```text
last_sync_cursor
```

Store it securely and handle invalidation/reset according to provider behavior.

---

# 52. GitHub Activity Job

```text
Scheduled trigger
 ↓
GitHub Sync Job
 ↓
Fetch activity
 ↓
Normalize
 ↓
Deduplicate
 ↓
Persist activity
 ↓
Update sync state
```

GitHub activity should remain evidence rather than automatically changing learning completion.

---

# 53. Notion Sync Job

```text
Scheduled/Manual trigger
 ↓
Notion Sync Job
 ↓
Fetch authorized content
 ↓
Normalize
 ↓
Reconcile
 ↓
Persist
```

Respect provider authorization and scope.

---

# 54. Notification Job

Notification jobs should separate:

```text
notification intent
```

from:

```text
delivery attempt
```

This allows retries without creating duplicate notification records.

---

# 55. Notification Delivery Idempotency

```text
Notification Record
 ↓
Delivery Key
 ↓
Check previous delivery
 ↓
Send
 ↓
Persist delivery result
```

The delivery provider may also have its own idempotency semantics.

---

# 56. Scheduled Jobs

Recurring jobs may include:

```text
daily planning maintenance
calendar synchronization
GitHub synchronization
deadline reminders
weekly target rollover
analytics aggregation
cleanup
```

The scheduler for jobs is separate from the product scheduling algorithm.

Important:

```text
Job Scheduler ≠ User Schedule Scheduler
```

---

# 57. Two Scheduler Concepts

## Infrastructure Job Scheduler

Determines:

```text
when a backend job runs
```

## Product Scheduler

Determines:

```text
when a user should perform work
```

Never merge these concepts.

---

# 58. Job Trigger Sources

Jobs may be triggered by:

```text
API request
domain event
recurring schedule
manual admin operation
integration webhook
recovery process
```

Every trigger must still create a valid job execution path.

---

# 59. Event-Triggered Jobs

```mermaid
flowchart LR

    DOMAIN["Domain Event"]

    EVENT["Event Dispatcher"]

    JOB["Job"]

    QUEUE["Queue"]

    WORKER["Worker"]

    DOMAIN --> EVENT
    EVENT --> JOB
    JOB --> QUEUE
    QUEUE --> WORKER
```

Events should not execute large work inline.

---

# 60. Event vs Job

Use an event when:

```text
something happened
```

Use a job when:

```text
something needs to be processed
```

They may be combined:

```text
TaskCompleted
 ↓
Create Notification Job
```

---

# 61. Event Reliability

For important durable events:

```text
transaction
 +
outbox record
 ↓
commit
 ↓
publisher
 ↓
queue
```

This avoids losing events between database commit and message publication.

---

# 62. Outbox Architecture

```mermaid
flowchart TB

    SERVICE["Application Service"]

    TX["Database Transaction"]

    STATE["Business State"]

    OUTBOX["Outbox Event"]

    DB[("PostgreSQL")]

    PUBLISHER["Outbox Publisher"]

    QUEUE["Queue"]

    WORKER["Worker"]

    SERVICE --> TX
    TX --> STATE
    TX --> OUTBOX
    STATE --> DB
    OUTBOX --> DB

    DB --> PUBLISHER
    PUBLISHER --> QUEUE
    QUEUE --> WORKER
```

Use the outbox pattern where event reliability justifies the complexity.

---

# 63. Outbox Idempotency

The publisher should avoid duplicate publication where possible.

Consumers must still be idempotent.

Distributed systems should assume:

```text
duplicate delivery can happen
```

---

# 64. Exactly-Once Myth

Do not design the system assuming:

```text
exactly once execution
```

unless the infrastructure provides a narrowly defined guarantee.

Prefer:

```text
at-least-once delivery
+
idempotent processing
```

for robust operations.

---

# 65. Job Cancellation

Cancellation should be explicit.

Possible states:

```text
queued → cancelled
running → cancellation_requested
running → cancelled
```

Not every provider/job can be interrupted immediately.

---

# 66. Cancellation Flow

```mermaid
sequenceDiagram

    participant Flutter
    participant API
    participant JobDB
    participant Worker

    Flutter->>API: Cancel job
    API->>JobDB: Request cancellation
    JobDB-->>API: Cancellation recorded
    API-->>Flutter: Cancellation accepted

    Worker->>JobDB: Check cancellation
    JobDB-->>Worker: Cancellation requested
    Worker->>Worker: Stop at safe boundary
    Worker->>JobDB: Mark cancelled
```

Workers should check cancellation at safe checkpoints.

---

# 67. Partial Job Results

Some jobs can produce partial results.

Example:

```text
timetable extraction
```

The system may store:

```text
candidate result
```

before final confirmation.

Partial results must never be mistaken for confirmed authoritative state.

---

# 68. Job Result Storage

Large results should not necessarily be embedded in the job row.

Prefer:

```text
job
 ↓
result reference
 ↓
domain table / object storage
```

This keeps job records small.

---

# 69. Job Cleanup

Completed jobs should follow a retention policy.

Possible:

```text
succeeded → short retention
failed → longer operational retention
audit-relevant → retained according to policy
```

Do not let job tables grow without bound.

---

# 70. Cleanup Job

Cleanup itself is a job:

```text
Scheduled trigger
 ↓
Cleanup worker
 ↓
Delete/archive eligible jobs
 ↓
Metrics
```

Never delete active or required records.

---

# 71. Job Metrics

Track:

```text
jobs_created
jobs_started
jobs_succeeded
jobs_failed
jobs_retried
jobs_cancelled
queue_depth
job_latency
processing_duration
retry_count
```

---

# 72. Queue Metrics

Track:

```text
queue depth
oldest queued job age
throughput
failure rate
retry rate
worker utilization
```

---

# 73. Worker Metrics

Track:

```text
active workers
busy workers
idle workers
job duration
error count
provider latency
CPU
memory
```

---

# 74. AI Job Metrics

Track safely:

```text
request count
success/failure
validation failure
provider latency
retry count
approximate token/cost metrics if available
```

Do not log private prompts simply for metrics.

---

# 75. File Job Metrics

Track:

```text
file processing count
size distribution
processing duration
failure rate
OCR/Vision duration
retry count
```

---

# 76. Integration Job Metrics

Track:

```text
sync duration
records fetched
records changed
provider errors
rate limits
retry count
last successful sync
```

---

# 77. Job Logging

Every job log should include:

```text
job_id
job_type
request_id
correlation_id
attempt
user scope where safe
duration
result
```

Never include secrets.

---

# 78. Distributed Trace

Where tracing is enabled:

```text
HTTP Request
 ↓
Job Creation
 ↓
Queue
 ↓
Worker
 ↓
Provider
```

should preserve correlation where possible.

---

# 79. Async Error Mapping

Worker errors should be classified before persistence:

```text
DomainError
ValidationError
AuthorizationError
ProviderError
TimeoutError
DatabaseError
UnknownError
```

The job state should store a safe normalized representation.

---

# 80. Unknown Error

Unknown errors should:

```text
fail safely
be logged with stack trace internally
be associated with request/job ID
not expose internals to user
```

Do not silently convert unknown failures into success.

---

# 81. Worker Crash

If a worker crashes during execution:

```text
job remains recoverable
 ↓
lease/heartbeat becomes stale
 ↓
recovery
 ↓
retry if safe
```

Idempotency protects against duplicate effects.

---

# 82. Database Failure During Job

```text
Worker
 ↓
DB failure
 ↓
classify
 ↓
retry if transient
 ↓
backoff
```

Avoid repeatedly retrying permanent schema/application errors.

---

# 83. External Provider Failure During Job

```text
Worker
 ↓
Provider
 ↓
timeout/429/5xx
 ↓
adapter mapping
 ↓
retry policy
 ↓
requeue
```

The provider's semantics determine whether retry is safe.

---

# 84. Provider Authentication Failure

Example:

```text
Google token expired/revoked
 ↓
Do not blindly retry
 ↓
mark integration attention-required
 ↓
notify user
```

---

# 85. Rate-Limit Handling

When provider returns `429`:

```text
read retry information if available
 ↓
backoff
 ↓
requeue
```

Do not create an aggressive retry loop.

---

# 86. User Notification of Job Failure

Not every internal failure requires a push notification.

Notify when:

```text
user action expected a meaningful result
and
failure requires user awareness/action
```

Examples:

```text
timetable processing failed
calendar authorization expired
AI extraction failed after bounded retries
```

Do not notify for every transient retry.

---

# 87. Job Status API

A client may query:

```text
GET /api/v1/jobs/{job_id}
```

where appropriate.

The response should expose safe state:

```text
queued
running
completed
failed
```

plus useful progress/result references.

---

# 88. Job Ownership API

A user must only access jobs belonging to their authorized scope.

Never:

```text
GET /jobs/{arbitrary_id}
```

without ownership checks.

---

# 89. Job Result API

If a job creates a domain object:

```text
job status
 ↓
result reference
 ↓
normal domain endpoint
```

Prefer returning the canonical domain resource rather than inventing a second job-specific data model.

---

# 90. Polling Flow

```mermaid
sequenceDiagram

    participant Flutter
    participant API
    participant JobDB

    loop Until terminal state
        Flutter->>API: GET job status
        API->>JobDB: Read job
        JobDB-->>API: Status
        API-->>Flutter: Status
    end
```

Use reasonable polling intervals and stop once the job reaches a terminal state.

---

# 91. Push Job Status

If a push/realtime mechanism exists:

```text
Worker
 ↓
Job state update
 ↓
Notification/realtime event
 ↓
Flutter
 ↓
Refresh authoritative result
```

The push message should not be treated as the complete source of truth.

---

# 92. Job Progress

Progress may be represented as:

```text
stage
percentage
items_processed
items_total
```

Only report percentages when they are meaningful.

Avoid fake progress such as:

```text
10%, 20%, 30%...
```

without actual measurement.

---

# 93. AI Progress

AI work may use stages:

```text
queued
context-building
provider-processing
validating
ready
```

rather than inventing inaccurate percentages.

---

# 94. Timetable Progress

Possible:

```text
uploaded
queued
extracting
normalizing
validating
ready for review
```

These are meaningful state transitions.

---

# 95. Async Scheduling

A schedule recalculation may become a job when:

```text
large task set
complex optimization
long-running OR-Tools solve
many constraints
multiple affected weeks
```

The job should still use:

```text
PlanningContext
Scheduler
ScheduleValidator
```

not a separate algorithm.

---

# 96. Async Scheduler Flow

```mermaid
sequenceDiagram

    participant Flutter
    participant API
    participant Jobs
    participant Queue
    participant Worker
    participant Context
    participant Scheduler
    participant Validator
    participant DB

    Flutter->>API: Recalculate schedule
    API->>Jobs: Create schedule job
    Jobs->>Queue: Enqueue
    API-->>Flutter: Job ID

    Queue->>Worker: Schedule job
    Worker->>Context: Build current context
    Context->>DB: Read state
    DB-->>Context: Planning data
    Context-->>Worker: PlanningContext

    Worker->>Scheduler: Calculate
    Scheduler-->>Worker: Candidate plan
    Worker->>Validator: Validate
    Validator-->>Worker: Validated plan
    Worker->>DB: Persist schedule
    Worker->>Jobs: Mark succeeded
```

---

# 97. Stale Schedule Job

If state changed while the job ran:

```text
job created from version N
 ↓
current state = N+1
 ↓
version mismatch
 ↓
discard/recalculate
```

Never blindly overwrite newer schedule state.

---

# 98. Job Priority

Some workloads may need priorities.

Example conceptual levels:

```text
high
normal
low
```

Use sparingly.

Do not allow users to create unlimited high-priority work.

---

# 99. Fairness

If many users generate jobs:

```text
one user's workload
```

must not monopolize all workers.

Possible controls:

```text
per-user rate limits
per-user concurrency
queue fairness
provider quotas
```

---

# 100. Job Deduplication

If the same expensive operation is requested repeatedly:

```text
detect equivalent active job
 ↓
return existing job
```

Example:

```text
user taps "Generate roadmap" five times
```

should not necessarily create five identical AI jobs.

---

# 101. Deduplication Key

Possible key:

```text
user
+
operation
+
target
+
source version
```

Only use deduplication where identical work is truly equivalent.

---

# 102. Job Expiration

Jobs that are no longer meaningful may expire.

Examples:

```text
stale timetable processing request
obsolete schedule calculation
expired temporary extraction
```

Expiration must be explicit and safe.

---

# 103. Job Dependency

Some jobs depend on earlier jobs.

Example:

```text
upload
 ↓
OCR
 ↓
AI extraction
 ↓
validation
```

Represent dependencies explicitly rather than assuming timing.

---

# 104. Job Pipeline

```mermaid
flowchart LR

    UPLOAD["File Upload"]

    OCR["OCR Job"]

    EXTRACT["Extraction Job"]

    VALIDATE["Validation Job"]

    RESULT["Result"]

    UPLOAD --> OCR
    OCR --> EXTRACT
    EXTRACT --> VALIDATE
    VALIDATE --> RESULT
```

A simpler implementation may combine stages when observability and failure isolation remain acceptable.

---

# 105. Job Pipeline Failure

If stage 2 fails:

```text
stage 1 result
 ↓
preserved
 ↓
stage 2 retry/fail
```

Avoid restarting all expensive stages unnecessarily when safe.

---

# 106. Async Data Consistency

When a job changes data:

```text
job
 ↓
transaction
 ↓
authoritative state
```

must be committed before:

```text
success status
```

is reported.

---

# 107. Job Completion Ordering

Correct:

```text
persist result
 ↓
commit
 ↓
mark job succeeded
```

Incorrect:

```text
mark job succeeded
 ↓
persist result
```

Otherwise the client may observe a successful job with no result.

---

# 108. Job Failure Ordering

Correct:

```text
rollback/finalize failure
 ↓
record safe error
 ↓
mark failed
```

Do not mark failed while leaving an ambiguous partial mutation.

---

# 109. Atomic Job State

Job status transitions should be concurrency-safe.

Avoid two workers both believing:

```text
job = available
```

and executing simultaneously.

Use:

```text
atomic claim
lease
row locking
queue acknowledgement
```

as appropriate.

---

# 110. Duplicate Worker Execution

Assume:

```text
worker A
```

and:

```text
worker B
```

may both encounter the same operation due to delivery/recovery.

Therefore critical operations need:

```text
idempotency
unique constraints
version checks
```

where applicable.

---

# 111. Database Constraints for Jobs

Useful constraints may include:

```text
valid status
valid job type
unique operation key where required
foreign key to user
```

Do not rely solely on application checks.

---

# 112. Job Schema Evolution

Job payloads may outlive application versions.

Therefore:

```text
job payload schema
```

should be versionable where necessary.

Example:

```text
payload_version = 1
```

A worker should understand supported versions.

---

# 113. Backward Compatibility

During deployment:

```text
old queued job
+
new worker
```

must either:

```text
remain compatible
```

or:

```text
be migrated/rejected safely
```

Never assume the queue is empty during deployment.

---

# 114. Worker Deployment

Deploying workers should consider:

```text
in-flight jobs
queued jobs
schema changes
provider compatibility
graceful shutdown
```

Workers should stop accepting new work before termination where possible.

---

# 115. Graceful Worker Shutdown

```text
SIGTERM / shutdown
 ↓
stop claiming new jobs
 ↓
finish safe current work
 ↓
release/renew lease appropriately
 ↓
exit
```

Long-running jobs may need checkpointing or safe retry.

---

# 116. Queue Provider Abstraction

The application should not spread queue SDK calls throughout business modules.

Preferred:

```text
JobDispatcher
JobRepository
QueueAdapter
WorkerRuntime
```

External queue details stay inside infrastructure.

---

# 117. Queue Adapter

Conceptually:

```python
class JobQueue:
    async def enqueue(...)
    async def acknowledge(...)
    async def retry(...)
```

Exact implementation depends on infrastructure.

---

# 118. Redis Boundary

Redis is optional.

If introduced, use it intentionally for:

```text
queue/broker
cache
distributed coordination
rate limiting
```

Do not introduce Redis simply because it is common.

PostgreSQL remains the product source of truth.

---

# 119. Redis Failure

If Redis is used for queueing:

```text
Redis unavailable
```

should produce a controlled operational failure.

Core database state should not become corrupted.

---

# 120. Queue Durability

For important jobs, configure the chosen queue infrastructure for appropriate durability.

Do not treat an in-memory queue as sufficient for:

```text
critical processing
```

unless job recovery is explicitly handled elsewhere.

---

# 121. Queue Security

Queue messages may contain sensitive references.

Protect:

```text
queue credentials
queue network access
job payloads
worker credentials
```

Do not put secrets directly into messages.

---

# 122. Async File Security

Workers must repeat appropriate validation assumptions.

Never assume:

```text
file was safe because API accepted it
```

The worker should verify:

```text
file exists
file belongs to user
file type is allowed
file size is within limits
processing is permitted
```

---

# 123. Async AI Security

Workers must verify:

```text
job owner
target resource ownership
context authorization
allowed AI operation
```

before calling providers.

---

# 124. Async Integration Security

Workers must verify:

```text
integration belongs to user
token is valid
requested scope is permitted
provider action is allowed
```

---

# 125. Async SSRF Protection

If a job fetches URLs:

```text
URL validation
 ↓
scheme allowlist
 ↓
host validation
 ↓
private-network protection
 ↓
redirect validation
 ↓
timeout
```

Do not let background workers become an unrestricted SSRF engine.

---

# 126. Async Resource Limits

Worker jobs should enforce:

```text
memory limits
CPU limits where applicable
execution timeout
payload limits
external-call limits
retry limits
```

Especially for:

```text
OCR
Vision
AI
file parsing
web extraction
```

---

# 127. Worker Isolation

Untrusted processing may require stronger isolation.

Examples:

```text
document parsing
image processing
external content processing
```

Potential strategies:

```text
restricted worker
sandboxed process
container isolation
resource limits
```

The implementation should match actual threat and workload requirements.

---

# 128. Async Observability

Every job should be traceable through:

```text
job_id
request_id
correlation_id
user scope
operation
attempt
worker
provider
```

This enables:

```text
API → queue → worker → provider
```

diagnostics.

---

# 129. Async Testing

Test at multiple levels:

```text
job creation
handler unit tests
queue adapter tests
retry tests
idempotency tests
failure recovery
worker integration
provider adapter tests
end-to-end async flow
```

---

# 130. Job Unit Test

A handler test should verify:

```text
given job payload
when handler runs
then correct service is called
and result/status is correct
```

Use fakes/mocks for external providers.

---

# 131. Retry Test

Test:

```text
attempt 1 → transient failure
attempt 2 → transient failure
attempt 3 → success
```

Verify:

```text
attempt count
backoff behavior
final status
no duplicate mutation
```

---

# 132. Permanent Failure Test

Test:

```text
invalid input
 ↓
no retry
 ↓
failed
```

This prevents wasteful retry loops.

---

# 133. Idempotency Test

Execute the same job twice.

Expected:

```text
one authoritative effect
```

not:

```text
two records
two notifications
two calendar events
```

---

# 134. Worker Crash Test

Simulate:

```text
worker claims job
 ↓
crashes
```

Verify:

```text
job becomes recoverable
```

and:

```text
recovery does not corrupt state
```

---

# 135. Queue Failure Test

Simulate:

```text
DB job created
 ↓
queue enqueue fails
```

The system must define a recovery strategy.

Possible:

```text
outbox
reconciliation process
transactional enqueue mechanism
```

Do not silently lose the job.

---

# 136. Job Creation Reliability

The dangerous sequence is:

```text
DB commit
 ↓
queue enqueue
 ↓
enqueue fails
```

Job exists but is not executing.

Use a durable dispatch strategy where required.

---

# 137. Outbox-Based Dispatch

Preferred for important asynchronous events:

```mermaid
sequenceDiagram

    participant Service
    participant DB
    participant Publisher
    participant Queue
    participant Worker

    Service->>DB: Transaction: state + outbox
    DB-->>Service: Commit
    Publisher->>DB: Read unpublished outbox
    DB-->>Publisher: Event
    Publisher->>Queue: Publish
    Queue->>Worker: Deliver
    Worker->>DB: Mark processing/result
```

---

# 138. Reconciliation

A periodic reconciliation job can detect:

```text
job exists but not queued
job stuck running
outbox event unpublished
sync cursor inconsistent
```

This is a safety mechanism, not a replacement for correct primary flow.

---

# 139. Async Operational Dashboard

Operations should be able to inspect:

```text
queue depth
failed jobs
stuck jobs
retry counts
provider failures
worker health
```

Do not expose privileged operational data to ordinary users.

---

# 140. User-Facing Job Status

Users need only:

```text
what is happening
whether it succeeded
whether action is required
```

Do not expose internal:

```text
stack traces
worker hostnames
queue internals
provider credentials
```

---

# 141. Async UX Principle

For long work:

```text
start
 ↓
clear progress/state
 ↓
allow user to continue using app
 ↓
notify when ready
 ↓
show result
```

Do not freeze the whole application.

---

# 142. Job Notification Flow

```text
Job succeeds
 ↓
Persist result
 ↓
Create notification if useful
 ↓
Notification job
 ↓
FCM/local notification
 ↓
Flutter
 ↓
Fetch authoritative result
```

---

# 143. Local Notification

For device-local reminders:

```text
server schedule decision
 ↓
Flutter receives schedule
 ↓
local notification scheduled
```

The client notification is a delivery mechanism, not the authoritative schedule source.

---

# 144. Notification Rescheduling

If server schedule changes:

```text
new schedule
 ↓
Flutter sync
 ↓
cancel outdated local notification
 ↓
schedule new local notification
```

---

# 145. Async Planning Notification

Example:

```text
Schedule recalculation started
 ↓
job
 ↓
completed
 ↓
new schedule available
 ↓
Flutter refresh
```

Only notify if the operation is sufficiently long or user-visible.

---

# 146. Async AI Proposal Lifecycle

```mermaid
stateDiagram-v2

    [*] --> QUEUED
    QUEUED --> PROCESSING
    PROCESSING --> VALIDATING
    VALIDATING --> READY
    VALIDATING --> FAILED
    READY --> CONFIRMED
    READY --> REJECTED
    CONFIRMED --> PERSISTED
    REJECTED --> [*]
    PERSISTED --> [*]
    FAILED --> [*]
```

---

# 147. AI Proposal vs Job

Important distinction:

```text
Job
= execution state

Proposal
= business result awaiting acceptance
```

Do not merge these concepts.

---

# 148. Timetable Proposal vs Job

Likewise:

```text
Timetable processing job
```

produces:

```text
Timetable proposal
```

The job can succeed even when the user has not yet confirmed the proposal.

---

# 149. Async Data Ownership

Even when a worker performs the operation:

```text
worker ≠ owner
```

Example:

```text
Worker executes timetable processing
Timetable Import owns extraction semantics
Calendar owns confirmed calendar events
```

---

# 150. Background Job Anti-Patterns

Avoid:

```text
worker contains all business logic
worker writes arbitrary tables
queue is treated as source of truth
infinite retries
no idempotency
no timeout
no ownership checks
raw secrets in payload
huge payloads
duplicate worker logic
provider SDK everywhere
unbounded concurrency
fake progress
silent failure
```

---

# 151. Background Job Architecture Checklist

Before adding a job:

```text
[ ] Why must it be asynchronous?
[ ] Can it remain synchronous?
[ ] What module owns it?
[ ] What service executes it?
[ ] What payload is minimally required?
[ ] Is it idempotent?
[ ] What can be retried?
[ ] What cannot be retried?
[ ] What is the timeout?
[ ] What is the max attempt count?
[ ] What happens after permanent failure?
[ ] What happens if worker crashes?
[ ] What happens if queue fails?
[ ] Does it require an outbox?
[ ] What data is sensitive?
[ ] What authorization is required?
[ ] What metrics/logs are needed?
[ ] What user-facing status is needed?
[ ] How is the result retrieved?
```

---

# 152. Agent Implementation Procedure

When implementing a background feature:

```text
1. Read IDEA.md.
2. Read PLANNING.md.
3. Read API_SPECIFICATION.md.
4. Read module boundary documents.
5. Identify module owner.
6. Determine sync vs async requirement.
7. Define job type.
8. Define job payload.
9. Define state machine.
10. Define handler.
11. Reuse application service.
12. Define idempotency.
13. Define retry policy.
14. Define timeout.
15. Define failure recovery.
16. Add observability.
17. Add tests.
18. Run integration tests.
19. Perform security review.
20. Perform performance review.
21. Update context.md.
22. Update repeated bugs.md if applicable.
23. Review diff.
24. Commit on feature branch.
25. Merge into test according to Git workflow.
```

---

# 153. Agent Rule — No Duplicate Business Logic

If a worker needs business logic that already exists:

```text
reuse it
```

Do not copy/paste it into the worker.

If the existing logic is badly placed:

```text
refactor owner first
```

then reuse the corrected capability.

---

# 154. Agent Rule — No Hidden Async

Do not silently turn a synchronous operation into asynchronous behavior without updating:

```text
API contract
Flutter behavior
job status
tests
documentation
```

Async changes user-visible semantics.

---

# 155. Agent Rule — No Unbounded Retry

Never implement:

```python
while True:
    retry()
```

Retries must be:

```text
bounded
classified
observable
backed off
```

---

# 156. Agent Rule — No Raw Provider Calls

Workers must not directly call:

```text
Google SDK
GitHub SDK
LLM SDK
FCM SDK
```

outside their appropriate adapter/service boundary.

---

# 157. Agent Rule — No Secrets in Jobs

Never place:

```text
access token
refresh token
API key
service-role key
database password
```

inside job payloads unless there is an exceptionally explicit secure design; normally workers retrieve credentials from secure server-side storage.

---

# 158. Agent Rule — Validate Again

Background processing must not assume the original request context remains valid.

Before processing:

```text
re-check ownership
re-check target existence
re-check state/version where needed
re-check authorization
```

---

# 159. Agent Rule — Stale Work

Before committing long-running results, ask:

```text
Is the state I calculated against still current?
```

If not:

```text
recalculate
merge safely
or discard
```

depending on operation semantics.

---

# 160. Agent Rule — Result Before Success

Always:

```text
persist result
 ↓
commit
 ↓
mark job successful
```

Never reverse the order.

---

# 161. Agent Rule — Failure Must Be Observable

Every terminal failure should leave:

```text
job status
error code
request/correlation ID
operational logs
```

where appropriate.

---

# 162. Agent Rule — Test the Failure Path

A job is not complete when:

```text
happy path works
```

It must also define:

```text
timeout
provider failure
duplicate execution
worker crash
invalid payload
authorization failure
permanent error
retry exhaustion
```

as relevant.

---

# 163. Definition of Done

An asynchronous feature is complete when:

```text
✓ Async justification exists
✓ Job type is explicit
✓ Owner module is explicit
✓ Payload is minimal
✓ Job lifecycle is defined
✓ Handler is thin
✓ Existing service logic is reused
✓ Authorization is preserved
✓ Idempotency is defined
✓ Retry policy is defined
✓ Timeout is defined
✓ Failure state is defined
✓ Recovery is defined
✓ Concurrency is bounded
✓ Queue behavior is understood
✓ Sensitive data is protected
✓ Observability exists
✓ User-facing status is defined
✓ Tests cover success and failure
✓ Performance impact reviewed
✓ Security reviewed
✓ context.md updated
✓ repeated bugs.md updated if needed
✓ final diff reviewed
✓ Git workflow followed
```

---

# 164. Frozen Async Invariants

```text
1. Jobs execute application capabilities; they do not duplicate them.
2. PostgreSQL remains authoritative for persistent job/application state.
3. Queue infrastructure is execution transport.
4. Every important job has explicit ownership.
5. Every retryable operation has safe retry semantics.
6. Retry counts are bounded.
7. Slow operations have timeouts.
8. Worker execution preserves user authorization scope.
9. Job payloads remain minimal.
10. Secrets never belong in job payloads.
11. External providers remain behind adapters.
12. AI jobs treat outputs as untrusted.
13. File jobs treat uploaded content as untrusted.
14. Long-running work does not hold unnecessary DB transactions.
15. Results are persisted before success is reported.
16. Duplicate execution is expected and safely handled where required.
17. Worker crashes must be recoverable where job durability requires it.
18. Queue failure must not silently lose important work.
19. Important events may use an outbox.
20. Job Scheduler and Product Scheduler are separate concepts.
21. Background processing must remain observable.
22. Failed jobs must be inspectable.
23. Job cleanup must be bounded and intentional.
24. Async architecture must not weaken module ownership.
25. Core product functionality must remain available when optional providers fail.
```

---

# 165. Final Async Architecture

```mermaid
flowchart TB

    USER["User"]

    CLIENT["Flutter"]

    API["FastAPI"]

    subgraph SYNC["Synchronous Application Path"]
        AUTH["Auth / Authorization"]
        VALIDATE["Validation"]
        SERVICE["Application Service"]
        DOMAIN["Domain"]
        REPO["Repository"]
        DB[("PostgreSQL")]
    end

    subgraph ASYNC["Asynchronous Processing"]
        DISPATCH["Job Dispatcher"]
        JOBDB[("Job State")]
        QUEUE["Queue / Broker"]
        WORKER["Worker"]
        HANDLER["Typed Job Handler"]
    end

    subgraph INTEL["Async-Capable Modules"]
        AI["AI"]
        IMPORT["Timetable Import"]
        INTEGRATION["Integrations"]
        NOTIFY["Notifications"]
        SCHED["Scheduler"]
        FILES["File Processing"]
    end

    subgraph EXT["External Providers"]
        LLM["AI Provider"]
        GOOGLE["Google"]
        GITHUB["GitHub"]
        NOTION["Notion"]
        FCM["FCM"]
    end

    USER --> CLIENT
    CLIENT --> API

    API --> AUTH
    AUTH --> VALIDATE
    VALIDATE --> SERVICE
    SERVICE --> DOMAIN
    DOMAIN --> REPO
    REPO --> DB

    API --> DISPATCH
    DISPATCH --> JOBDB
    DISPATCH --> QUEUE
    QUEUE --> WORKER
    WORKER --> HANDLER
    HANDLER --> SERVICE

    HANDLER --> AI
    HANDLER --> IMPORT
    HANDLER --> INTEGRATION
    HANDLER --> NOTIFY
    HANDLER --> SCHED
    HANDLER --> FILES

    AI --> LLM
    INTEGRATION --> GOOGLE
    INTEGRATION --> GITHUB
    INTEGRATION --> NOTION
    NOTIFY --> FCM

    SERVICE --> DB
    WORKER --> JOBDB
```

---

# 166. Final Operational Loop

The complete asynchronous lifecycle is:

```text
REQUEST / EVENT / TIMER
        ↓
VALIDATE TRIGGER
        ↓
CREATE DURABLE JOB
        ↓
ENQUEUE
        ↓
CLAIM
        ↓
AUTHORIZE
        ↓
LOAD CURRENT STATE
        ↓
EXECUTE EXISTING SERVICE
        ↓
EXTERNAL PROVIDER / DOMAIN / DATABASE
        ↓
VALIDATE RESULT
        ↓
PERSIST AUTHORITATIVE RESULT
        ↓
UPDATE JOB STATE
        ↓
NOTIFY / REFRESH
        ↓
OBSERVE
```

Failure path:

```text
FAILURE
   ↓
CLASSIFY
   ↓
RETRYABLE?
 ┌─┴───────────┐
YES            NO
 ↓              ↓
BACKOFF       FAIL
 ↓              ↓
RETRY        OBSERVE
 ↓              ↓
SUCCESS /     USER ACTION
EXHAUSTION
```

The architectural goal is:

```text
ASYNC WHEN NEEDED
+
DURABLE WHEN IMPORTANT
+
IDEMPOTENT WHEN RETRYABLE
+
BOUNDED WHEN EXPENSIVE
+
SECURE AT EVERY BOUNDARY
+
OBSERVABLE IN PRODUCTION
+
REUSING THE SAME BUSINESS LOGIC
```

This specification becomes the reference for subsequent deployment, database, UML, security, observability, and implementation documents.
