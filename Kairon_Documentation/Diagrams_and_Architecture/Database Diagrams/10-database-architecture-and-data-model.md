# 10 — Database Architecture and Data Model

## Adaptive Personal Planning System

**Document type:** Database architecture, relational data model, ERD, ownership, constraints, indexing, tenancy, transactions  
**Diagram ID:** A10  
**Status:** Baseline database model / schema-freeze candidate  
**Depends on:** `01-system-context.md`, `02-high-level-system-architecture.md`, `03-low-level-backend-architecture.md`, `05-backend-module-architecture.md`, `06-modular-monolith-boundaries.md`, `07-request-and-data-flow.md`, `08-async-background-job-architecture.md`, `09-deployment-architecture.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`  
**Purpose:** Define the authoritative relational data model, entity ownership, relationships, constraints, indexing strategy, tenant isolation, transactional rules, lifecycle behavior, and database invariants for implementation.

---

# 1. Database Authority

PostgreSQL is the authoritative persistent source of truth for application state.

```text
Flutter
    ≠ source of truth

AI
    ≠ source of truth

n8n
    ≠ source of truth

Redis / cache
    ≠ source of truth

Queue
    ≠ source of truth

External providers
    ≠ source of truth

PostgreSQL
    = persistent product source of truth
```

---

# 2. Database Responsibilities

The database stores durable state for:

```text
identity linkage
profiles
goals
roadmaps
roadmap items
resources
tasks
task dependencies
availability
calendar events
schedule blocks
weekly targets
progress
activity
notifications
integrations
integration state
jobs
audit logs
AI interactions/proposals
uploaded file metadata
```

---

# 3. Database Principles

The schema must prioritize:

```text
correctness
ownership
referential integrity
tenant isolation
query performance
transactional consistency
auditability
migration safety
minimal duplication
clear module ownership
```

---

# 4. Relational Model

The system is relational-first.

Use:

```text
normalized relational tables
+
foreign keys
+
constraints
+
indexes
+
JSONB only where flexibility is genuinely useful
```

Do not use JSONB as an excuse to avoid defining stable relational entities.

---

# 5. Primary Identifier Strategy

Application entities should use UUID identifiers unless a specific technical reason requires another strategy.

Conceptually:

```text
id UUID PRIMARY KEY
```

IDs must be generated securely and consistently.

---

# 6. Ownership Model

Most user-owned entities follow:

```text
user
 ↓
owned resource
```

Examples:

```text
user → goals
user → roadmaps
user → tasks
user → resources
user → availability
user → calendar events
user → schedule blocks
```

---

# 7. Tenant Boundary

The system is multi-tenant at the logical level.

Every user-owned record must be traceable to its owning user.

Preferred pattern:

```text
user_id
+
foreign key
+
authorization
+
RLS where applicable
```

---

# 8. Identity Boundary

Supabase Auth owns authentication identity.

Application profile data belongs to the application database.

Conceptually:

```text
auth.users
     │
     │ stable identity
     ▼
profiles
     │
     ├── goals
     ├── tasks
     ├── roadmaps
     └── ...
```

The application must not duplicate authentication credentials.

---

# 9. Core Entity Map

```mermaid
erDiagram

    USER ||--|| PROFILE : owns

    USER ||--o{ GOAL : creates
    USER ||--o{ ROADMAP : owns
    USER ||--o{ RESOURCE : owns
    USER ||--o{ TASK : owns
    USER ||--o{ AVAILABILITY_RULE : defines
    USER ||--o{ CALENDAR_EVENT : owns
    USER ||--o{ SCHEDULE_BLOCK : owns
    USER ||--o{ WEEKLY_TARGET : defines
    USER ||--o{ PROGRESS_RECORD : records
    USER ||--o{ ACTIVITY_RECORD : generates
    USER ||--o{ NOTIFICATION : receives
    USER ||--o{ INTEGRATION : connects
    USER ||--o{ JOB : creates
    USER ||--o{ AUDIT_LOG : generates
    USER ||--o{ FILE_OBJECT : uploads
    USER ||--o{ AI_INTERACTION : initiates

    GOAL ||--o{ ROADMAP : supports
    ROADMAP ||--o{ ROADMAP_ITEM : contains
    ROADMAP_ITEM ||--o{ TASK : produces

    RESOURCE ||--o{ ROADMAP_ITEM : supports
    RESOURCE ||--o{ TASK : references

    TASK ||--o{ TASK_DEPENDENCY : has
    TASK ||--o{ PROGRESS_RECORD : tracks
    TASK ||--o{ ACTIVITY_RECORD : evidences

    AVAILABILITY_RULE ||--o{ SCHEDULE_BLOCK : constrains
    CALENDAR_EVENT ||--o{ SCHEDULE_BLOCK : influences

    WEEKLY_TARGET ||--o{ TASK : allocates
    TASK ||--o{ SCHEDULE_BLOCK : scheduled_as

    INTEGRATION ||--o{ CALENDAR_EVENT : synchronizes
    INTEGRATION ||--o{ ACTIVITY_RECORD : imports

    FILE_OBJECT ||--o{ JOB : processes
    AI_INTERACTION ||--o{ JOB : may_trigger
    JOB ||--o{ NOTIFICATION : may_produce
```

---

# 10. User / Profile

## `profiles`

Purpose:

```text
application-level user profile
```

Conceptual fields:

```text
id
user_id
display_name
timezone
locale
preferences
created_at
updated_at
```

`user_id` references the authentication identity.

---

# 11. Profile Ownership

One authenticated user should have one application profile.

Constraint:

```text
UNIQUE(user_id)
```

---

# 12. Timezone

Timezone should be stored as an IANA timezone identifier.

Example:

```text
Asia/Karachi
```

Do not store only:

```text
UTC+5
```

because timezone rules are more expressive than fixed offsets.

---

# 13. User Preferences

Stable preferences may be stored in structured columns or a controlled JSONB field.

Examples:

```text
preferred study hours
planning preferences
notification preferences
UI preferences
```

Avoid placing critical relational state into an unstructured preference object.

---

# 14. Goals

## `goals`

Purpose:

```text
high-level user outcomes
```

Conceptual fields:

```text
id
user_id
title
description
status
priority
start_date
target_date
created_at
updated_at
```

---

# 15. Goal Ownership

Every goal belongs to exactly one user.

```text
goals.user_id → profiles/user identity
```

Authorization must verify ownership before read/write.

---

# 16. Goal Lifecycle

Conceptual statuses:

```text
active
paused
completed
archived
```

Exact values should be centralized as enums/constants.

---

# 17. Goal Dates

Dates must have explicit semantics.

Examples:

```text
start_date
target_date
```

Do not overload one field to mean multiple concepts.

---

# 18. Roadmaps

## `roadmaps`

A roadmap describes:

```text
what needs to happen
```

It does not directly determine:

```text
when work happens
```

Conceptual fields:

```text
id
user_id
goal_id
title
description
status
source
created_at
updated_at
```

---

# 19. Roadmap Ownership

Roadmaps belong to users.

A roadmap may optionally be linked to a goal.

Relationship:

```text
user
 ↓
roadmap
 ↓
optional goal
```

---

# 20. Roadmap Items

## `roadmap_items`

A roadmap item represents a meaningful piece of progression.

Conceptual fields:

```text
id
roadmap_id
parent_id
title
description
item_type
sequence
status
estimated_effort
metadata
created_at
updated_at
```

---

# 21. Roadmap Hierarchy

`parent_id` may support nested roadmap structure.

Example:

```text
AI Engineering
 ├── Python
 │    ├── NumPy
 │    └── Pandas
 ├── Machine Learning
 └── Deep Learning
```

If hierarchy is used, enforce that parent items belong to the same roadmap.

---

# 22. Roadmap Ordering

Use an explicit ordering field.

Avoid relying on:

```text
database insertion order
```

for roadmap sequence.

---

# 23. Resources

## `resources`

Resources are learning/reference material.

Examples:

```text
YouTube
article
documentation
course
book
repository
file
external URL
```

Conceptual fields:

```text
id
user_id
title
description
resource_type
url
provider
duration
metadata
created_at
updated_at
```

---

# 24. Resource Ownership

Resources may be:

```text
user-created
AI-discovered
integration-imported
system-provided
```

If system-wide resources are later supported, ownership should be nullable only by explicit schema design.

Do not mix global and user-owned resources without defining authorization semantics.

---

# 25. Tasks

## `tasks`

Tasks represent executable work.

Conceptual fields:

```text
id
user_id
roadmap_item_id
resource_id
title
description
status
priority
original_estimate_minutes
remaining_effort_minutes
deadline
start_after
minimum_block_minutes
maximum_block_minutes
created_at
updated_at
completed_at
version
```

---

# 26. Task vs Roadmap Item

Important:

```text
Roadmap Item
= what should be learned/done

Task
= executable unit of work
```

A roadmap item may generate multiple tasks.

---

# 27. Task State

Possible statuses:

```text
pending
in_progress
completed
cancelled
blocked
```

The exact state machine should be defined centrally.

---

# 28. Remaining Effort

The scheduler should use:

```text
remaining_effort_minutes
```

rather than assuming:

```text
original_estimate_minutes
```

always remains accurate.

---

# 29. Task Estimate

Keep both:

```text
original_estimate_minutes
remaining_effort_minutes
```

This supports adaptation based on observed behavior.

---

# 30. Task Deadline

A task may have:

```text
deadline
```

The scheduler must distinguish:

```text
hard deadline
soft target
```

if both are supported.

---

# 31. Task Dependencies

## `task_dependencies`

Represents:

```text
task A must occur before task B
```

Conceptual fields:

```text
id
predecessor_task_id
successor_task_id
dependency_type
created_at
```

---

# 32. Dependency Constraint

Prevent:

```text
task → itself
```

Constraint:

```text
predecessor_task_id != successor_task_id
```

---

# 33. Dependency Ownership

Both tasks in a dependency must belong to the same user unless cross-user dependencies are explicitly introduced later.

V1 should not introduce cross-user task dependencies.

---

# 34. Dependency Cycle

The database can prevent direct self-reference, but arbitrary graph cycles require application/domain validation.

Example:

```text
A → B
B → C
C → A
```

must be rejected.

---

# 35. Availability

## `availability_rules`

Represents recurring or configured time availability.

Conceptual fields:

```text
id
user_id
day_of_week
start_time
end_time
timezone
rule_type
priority
active
created_at
updated_at
```

---

# 36. Availability Types

Examples:

```text
available
unavailable
preferred
```

The exact model should remain consistent with scheduler semantics.

---

# 37. Fixed Commitments

Fixed commitments are hard constraints.

They may be represented through:

```text
calendar_events
```

or a dedicated commitment type if later required.

The scheduler must not place study/work blocks over hard commitments.

---

# 38. Calendar Events

## `calendar_events`

Represents external or user-defined calendar commitments.

Conceptual fields:

```text
id
user_id
integration_id
external_event_id
title
description
start_at
end_at
timezone
is_all_day
event_type
source
sync_state
created_at
updated_at
```

---

# 39. Calendar Source

Possible sources:

```text
local
google
other integration
```

The source must be explicit.

---

# 40. External Event Identity

For synced events:

```text
integration_id
+
external_event_id
```

should provide stable external identity.

A uniqueness constraint should prevent accidental duplication where appropriate.

---

# 41. Calendar Sync

External calendar state is synchronized into application-owned normalized data.

The application scheduler reads:

```text
normalized calendar state
```

rather than calling Google during schedule calculation.

---

# 42. Schedule Blocks

## `schedule_blocks`

Represents the scheduler's planned allocation.

Conceptual fields:

```text
id
user_id
task_id
calendar_event_id
schedule_version_id
start_at
end_at
status
block_type
created_at
updated_at
```

---

# 43. Schedule Authority

Schedule blocks are authoritative outputs of the scheduler.

AI may propose planning changes, but it does not directly own schedule blocks.

---

# 44. Schedule Version

For reliable rescheduling, use a version concept.

Possible:

```text
schedule_versions
```

Conceptual fields:

```text
id
user_id
version_number
generated_at
generation_reason
status
created_at
```

---

# 45. Why Schedule Versions Exist

They support:

```text
stale-job detection
comparison
rollback-like inspection
rescheduling
auditability
```

---

# 46. Schedule Version Relationship

```text
user
 ↓
schedule_version
 ↓
schedule_blocks
```

All blocks generated together can be grouped by a version.

---

# 47. Schedule Generation Reason

Examples:

```text
initial_plan
daily_replan
missed_task
partial_completion
new_task
deadline_change
availability_change
manual_replan
```

Keep this controlled.

---

# 48. Weekly Targets

## `weekly_targets`

Represents weekly planning commitments.

Conceptual fields:

```text
id
user_id
week_start
week_end
goal_id
roadmap_id
target_minutes
target_units
completed_minutes
completed_units
status
created_at
updated_at
```

---

# 49. Weekly Target Uniqueness

Where appropriate:

```text
user + week + target scope
```

should prevent accidental duplicates.

---

# 50. Progress Records

## `progress_records`

Represents measured progress.

Conceptual fields:

```text
id
user_id
task_id
goal_id
roadmap_id
progress_type
amount
unit
recorded_at
source
metadata
```

---

# 51. Progress Ownership

Every progress record must be attributable to a user.

The related task/goal/roadmap must also belong to the same user.

---

# 52. Activity Records

## `activity_records`

Represents evidence of user activity.

Examples:

```text
GitHub activity
task completion
study session
resource interaction
manual activity
```

Conceptual fields:

```text
id
user_id
task_id
source
external_id
activity_type
occurred_at
duration_minutes
metadata
created_at
```

---

# 53. Activity ≠ Completion

GitHub activity is evidence.

It is not automatically proof of:

```text
task completion
learning mastery
roadmap completion
```

Business rules must explicitly determine how activity contributes to progress.

---

# 54. Notifications

## `notifications`

Represents user-facing notification intent/state.

Conceptual fields:

```text
id
user_id
type
title
body
data
status
scheduled_for
sent_at
read_at
created_at
```

---

# 55. Notification Delivery

Delivery attempts may be separate from the notification record.

If required:

```text
notification_deliveries
```

can track:

```text
channel
attempt
provider_message_id
status
error
sent_at
```

---

# 56. Integrations

## `integrations`

Represents a user's connection to an external provider.

Conceptual fields:

```text
id
user_id
provider
status
scopes
external_account_id
connected_at
last_sync_at
metadata
created_at
updated_at
```

---

# 57. Token Storage

Do not store raw access tokens in ordinary application tables without protection.

Preferred conceptual design:

```text
integration metadata
+
secure encrypted token storage
```

Exact secret-management strategy may depend on deployment infrastructure.

---

# 58. Integration State

Possible statuses:

```text
connected
expired
revoked
error
disconnected
```

Centralize allowed states.

---

# 59. Integration Sync State

For providers supporting incremental sync, maintain provider-specific state such as:

```text
cursor
sync token
last successful synchronization
```

Store securely.

---

# 60. Jobs

## `jobs`

Represents asynchronous work state.

Conceptual fields:

```text
id
user_id
job_type
status
payload
payload_version
attempt_count
max_attempts
next_attempt_at
started_at
finished_at
heartbeat_at
request_id
correlation_id
idempotency_key
result_reference
error_code
created_at
updated_at
```

---

# 61. Job Payload

Prefer:

```text
small structured JSONB
```

containing IDs and operation parameters.

Do not store:

```text
large PDFs
audio
full private prompts
secrets
```

inside job payloads.

---

# 62. Job Idempotency

Where an operation must be unique:

```text
user_id
+
job_type
+
idempotency_key
```

may receive a uniqueness constraint.

The exact key must match operation semantics.

---

# 63. Job Status

Controlled values:

```text
queued
running
retrying
succeeded
failed
cancelled
```

Do not allow arbitrary status strings.

---

# 64. Files

## `file_objects`

Represents uploaded object metadata.

Conceptual fields:

```text
id
user_id
storage_bucket
storage_path
original_filename
mime_type
size_bytes
checksum
status
purpose
created_at
updated_at
```

---

# 65. File Security

Files should have:

```text
ownership
private storage
MIME validation
size limits
safe paths
optional malware scanning
processing state
```

---

# 66. File Processing State

Possible:

```text
uploaded
queued
processing
processed
rejected
failed
deleted
```

The file lifecycle is distinct from the job lifecycle.

---

# 67. AI Interactions

## `ai_interactions`

Represents AI-assisted operations.

Conceptual fields:

```text
id
user_id
operation_type
status
model/provider metadata
input_reference
output_reference
created_at
completed_at
```

Avoid storing complete sensitive prompts/responses by default.

---

# 68. AI Proposal

AI-generated proposals should be represented separately when they require confirmation.

Conceptually:

```text
ai_proposals
```

Fields may include:

```text
id
user_id
ai_interaction_id
proposal_type
status
structured_payload
expires_at
created_at
updated_at
```

---

# 69. AI Proposal Lifecycle

```text
generated
 ↓
validated
 ↓
awaiting_confirmation
 ↓
accepted / rejected / expired
 ↓
applied
```

The proposal is not authoritative until the owning service applies it.

---

# 70. Audit Logs

## `audit_logs`

Purpose:

```text
security-sensitive and important state changes
```

Conceptual fields:

```text
id
user_id
actor_type
actor_id
action
entity_type
entity_id
request_id
correlation_id
metadata
created_at
```

---

# 71. Audit Actor

Possible actor types:

```text
user
system
worker
integration
admin
```

Do not let audit metadata become a place for arbitrary sensitive payload storage.

---

# 72. Audit Immutability

Audit records should be append-oriented.

Application code should not casually update historical audit records.

---

# 73. Outbox

## `outbox_events`

If the outbox pattern is required:

```text
id
event_type
aggregate_type
aggregate_id
payload
status
attempt_count
published_at
created_at
```

The outbox belongs to infrastructure/application integration rather than any single business module.

---

# 74. Outbox Transaction Rule

When both:

```text
business state
```

and:

```text
important event
```

must be committed atomically:

```text
same database transaction
```

should create both.

---

# 75. Entity Ownership Matrix

| Entity | Owning Module |
|---|---|
| profiles | Profile |
| goals | Goals |
| roadmaps | Roadmaps |
| roadmap_items | Roadmaps |
| resources | Resources |
| tasks | Tasks |
| task_dependencies | Tasks |
| availability_rules | Availability |
| calendar_events | Calendar |
| schedule_versions | Scheduling |
| schedule_blocks | Scheduling |
| weekly_targets | Weekly Targets |
| progress_records | Progress |
| activity_records | Progress |
| notifications | Notifications |
| integrations | Integrations |
| jobs | Background Jobs |
| file_objects | Files / Timetable Import |
| ai_interactions | AI |
| ai_proposals | AI |
| audit_logs | Audit |
| outbox_events | Infrastructure |

---

# 76. Module Ownership Rule

The module that owns a table owns:

```text
schema meaning
validation rules
business transitions
repository
write operations
```

Other modules must not mutate its table directly.

---

# 77. Cross-Module Read

Preferred:

```text
Module A
 ↓
Module B public query interface
 ↓
Module B repository
 ↓
Database
```

Avoid:

```text
Module A
 ↓
Module B table directly
```

inside application code.

---

# 78. Cross-Module Write

Preferred:

```text
Module A
 ↓
Module B service
 ↓
Module B repository
```

Never:

```text
Module A
 ↓
direct INSERT into Module B table
```

---

# 79. Foreign Keys

Foreign keys should protect relational integrity.

Examples:

```text
task.user_id
goal.user_id
roadmap.user_id
roadmap.goal_id
roadmap_item.roadmap_id
task.roadmap_item_id
schedule_block.task_id
```

---

# 80. Cross-Tenant Foreign Key Safety

A normal foreign key alone may not guarantee:

```text
task.user_id == roadmap_item.user_id
```

Therefore application/domain validation and, where appropriate, composite constraints should enforce tenant consistency.

---

# 81. Composite Tenant Constraints

Where valuable:

```text
UNIQUE(user_id, id)
```

or equivalent composite foreign-key patterns can strengthen tenant-safe relationships.

Use deliberately rather than mechanically.

---

# 82. Delete Strategy

Do not use cascading deletes indiscriminately.

Classify relationships:

```text
cascade
restrict
set null
soft delete
```

based on business semantics.

---

# 83. Example Delete Rules

Potential:

```text
user → profile
cascade

roadmap → roadmap_items
cascade

goal → roadmap
restrict or controlled cascade

task → progress
restrict/archive

integration → calendar events
preserve normalized history where required
```

Final rules must be explicitly frozen before migrations.

---

# 84. Soft Delete

Use soft deletion only where historical state or recovery requires it.

Do not add:

```text
deleted_at
```

to every table automatically.

---

# 85. Archiving

Archiving is often preferable to deletion for:

```text
completed goals
old roadmaps
historical planning data
```

when history remains useful.

---

# 86. Timestamps

Most mutable entities should have:

```text
created_at
updated_at
```

Use server-side timestamps.

---

# 87. Completion Timestamps

State transitions that matter should have explicit timestamps.

Example:

```text
completed_at
```

rather than inferring completion time from `updated_at`.

---

# 88. Time Storage

Persist absolute timestamps in a consistent timezone representation, preferably UTC at the database boundary.

User-facing conversion uses:

```text
profile.timezone
```

---

# 89. Date vs Timestamp

Use:

```text
DATE
```

for calendar concepts such as:

```text
goal target date
week start
```

Use:

```text
TIMESTAMP WITH TIME ZONE
```

for actual moments such as:

```text
task completed
schedule block starts
calendar event starts
```

---

# 90. Time-of-Day

Recurring availability may use:

```text
TIME
```

plus:

```text
day_of_week
timezone
```

Do not convert recurring local time into a fixed UTC timestamp.

---

# 91. Indexing Principle

Indexes should serve real query patterns.

Do not index every column.

Every index adds:

```text
storage
write overhead
maintenance cost
```

---

# 92. Primary Query Patterns

Expected frequent queries include:

```text
user's active tasks
user's goals
goal roadmaps
roadmap items
tasks by deadline
tasks by status
schedule blocks by date range
calendar events by date range
weekly targets by week
notifications by unread status
jobs by status
integration by provider
progress by task/goal
```

---

# 93. Candidate Task Indexes

Potential:

```text
(user_id, status)
(user_id, deadline)
(user_id, roadmap_item_id)
(user_id, created_at)
```

Only retain indexes supported by actual workload.

---

# 94. Schedule Indexes

Potential:

```text
(user_id, start_at)
(user_id, schedule_version_id)
(user_id, task_id)
```

Schedule date-range queries must be efficient.

---

# 95. Calendar Indexes

Potential:

```text
(user_id, start_at)
(integration_id, external_event_id)
```

---

# 96. Job Indexes

Potential:

```text
(status, next_attempt_at)
(user_id, created_at)
(job_type, status)
(idempotency_key)
```

Exact indexes depend on queue implementation and operational queries.

---

# 97. Notification Indexes

Potential:

```text
(user_id, status, scheduled_for)
(user_id, read_at)
```

---

# 98. Progress Indexes

Potential:

```text
(user_id, task_id, recorded_at)
(user_id, goal_id, recorded_at)
```

---

# 99. Activity Indexes

Potential:

```text
(user_id, occurred_at)
(user_id, source, external_id)
```

---

# 100. Integration Indexes

Potential:

```text
(user_id, provider)
```

with uniqueness if a provider connection is singular per user.

---

# 101. Search

Do not add broad database text search until actual requirements justify it.

For larger search needs consider:

```text
PostgreSQL full-text search
```

before introducing another search engine.

---

# 102. JSONB Usage

Appropriate:

```text
provider-specific metadata
AI structured output
notification payload
controlled preferences
job parameters
audit metadata
```

Not appropriate:

```text
tasks stored as arbitrary JSON
goals stored as arbitrary JSON
roadmaps stored as arbitrary JSON
```

when those entities have stable relational fields.

---

# 103. JSONB Validation

JSONB fields still require:

```text
schema validation
size limits
versioning where necessary
```

JSONB does not mean schema-free.

---

# 104. Database Transactions

Use transactions for logically atomic operations.

Examples:

```text
create task + required dependent state
complete task + progress record
schedule version + schedule blocks
integration sync reconciliation
business state + outbox event
```

---

# 105. Transaction Boundary

Transaction should be:

```text
small
focused
short-lived
```

Never hold a transaction open while waiting for:

```text
AI provider
Google
GitHub
Notion
file processing
```

---

# 106. External Calls

Incorrect:

```text
BEGIN
 ↓
call Google
 ↓
wait
 ↓
call AI
 ↓
COMMIT
```

Preferred:

```text
load state
 ↓
external call
 ↓
validate result
 ↓
short DB transaction
 ↓
persist
```

---

# 107. Concurrent Updates

Use:

```text
optimistic versioning
row locks
unique constraints
transaction isolation
```

where needed.

Do not use database locks by default for every operation.

---

# 108. Task Version

Tasks may use:

```text
version
```

for optimistic concurrency.

Example:

```text
client version = 4
database version = 5
→ reject stale update
```

---

# 109. Schedule Version

Schedule generation should use a version or state fingerprint.

Conceptually:

```text
input_state_version
```

If current state differs:

```text
stale schedule
```

must be handled safely.

---

# 110. Schedule Persistence Transaction

Preferred:

```text
BEGIN
 ↓
create schedule version
 ↓
insert schedule blocks
 ↓
update relevant metadata
 ↓
COMMIT
```

All blocks from one generated plan should not appear partially committed.

---

# 111. Task Completion Transaction

Potential flow:

```text
BEGIN
 ↓
update task
 ↓
record progress
 ↓
record activity
 ↓
create outbox event if required
 ↓
COMMIT
```

External notification delivery occurs asynchronously afterward.

---

# 112. Weekly Target Transaction

When task completion changes target progress:

```text
complete task
 ↓
calculate authoritative progress
 ↓
update target state
 ↓
commit
```

Avoid race-prone client-side counters.

---

# 113. Server-Derived Values

The server/database should derive critical values such as:

```text
created_at
updated_at
completion timestamps
ownership
version
```

Do not trust client-provided values for security-sensitive state.

---

# 114. RLS

Supabase Row Level Security should be treated as a defense-in-depth layer.

Conceptually:

```text
authenticated user
 ↓
RLS policy
 ↓
own rows only
```

---

# 115. RLS vs Backend Authorization

Both matter:

```text
Backend
= application authorization

RLS
= database-level isolation
```

Do not replace application authorization with RLS alone.

---

# 116. Service Role

Server-side service-role credentials bypass normal RLS semantics in environments where applicable.

Therefore:

```text
service-role access
```

requires strict backend authorization.

Never expose it to Flutter.

---

# 117. IDOR / BOLA Protection

Dangerous:

```text
GET /tasks/{task_id}
```

without checking:

```text
task belongs to authenticated user
```

Every user-owned lookup must enforce ownership.

---

# 118. SQL Injection

Repositories must use:

```text
parameterized queries
ORM expressions
safe query builders
```

Never concatenate untrusted user input into SQL.

---

# 119. Pagination

Never return unbounded collections.

Use:

```text
limit
cursor
```

or a carefully designed offset strategy.

Cursor pagination is preferred for large changing datasets.

---

# 120. Pagination Stability

Pagination ordering must be deterministic.

Example:

```text
created_at DESC
+
id DESC
```

rather than timestamp alone.

---

# 121. N+1 Prevention

Repository/service design should prevent:

```text
1 query for tasks
+
N queries for resources
```

when a bounded eager/load strategy can safely retrieve the required data.

---

# 122. Dashboard Queries

Dashboard is a composition layer.

It should reuse:

```text
goal queries
task queries
progress queries
schedule queries
notification queries
```

rather than becoming a second source of truth.

---

# 123. Dashboard Materialization

If dashboard calculations become expensive:

```text
derived summary
```

may be cached or materialized.

But authoritative underlying records remain relational source data.

---

# 124. Cache vs Database

Cache:

```text
temporary
derived
recomputable
```

Database:

```text
authoritative
durable
transactional
```

---

# 125. Database Connection Safety

API and workers should use bounded connection pools.

Avoid:

```text
unbounded database connections
```

during traffic or job spikes.

---

# 126. Database Performance

Optimize through:

```text
correct indexes
query plans
pagination
selective columns
bounded joins
connection pooling
short transactions
batch operations
```

Do not optimize through arbitrary caching first.

---

# 127. Batch Operations

Use batch writes for large operations where safe:

```text
calendar sync
activity import
schedule block insertion
analytics aggregation
```

But preserve transaction boundaries and constraints.

---

# 128. Bulk Import

Bulk imports should validate:

```text
ownership
schema
duplicates
foreign keys
limits
```

before large writes.

---

# 129. Data Validation Layers

Validation exists at:

```text
Flutter
API schema
application service
domain
database constraints
```

Each layer serves a different purpose.

---

# 130. Database Constraint Philosophy

Use database constraints for invariants that should never be violated.

Examples:

```text
NOT NULL
UNIQUE
FOREIGN KEY
CHECK
```

Application code handles richer business rules.

---

# 131. Enum Strategy

Controlled states should be centralized.

Possible implementation:

```text
database enum
check constraint
lookup table
```

Choose based on migration flexibility.

Do not create dozens of database enums unnecessarily.

---

# 132. Nullability

Use `NULL` only when:

```text
absence has semantic meaning
```

Avoid nullable fields merely because a value might not be known during development.

---

# 133. Required vs Optional

For every column ask:

```text
Can this always exist?
If not, why?
What does NULL mean?
```

Document important ambiguity.

---

# 134. Referential Integrity

Never knowingly create orphaned records such as:

```text
task → missing user
schedule block → missing task
roadmap item → missing roadmap
```

unless the relationship is intentionally nullable.

---

# 135. Resource Relationships

A task may optionally reference a resource.

Do not require every task to have a resource.

Example:

```text
task.resource_id = NULL
```

may be valid.

---

# 136. Goal / Roadmap Relationship

A roadmap may optionally support a goal.

A goal may have:

```text
zero
one
many
```

roadmaps depending on product semantics.

Do not hard-code one-to-one unless required.

---

# 137. Roadmap / Task Relationship

A roadmap item may have:

```text
zero
one
many
```

tasks.

This allows one learning objective to be broken into multiple executable tasks.

---

# 138. Task Dependency Graph

The dependency graph is:

```text
task
 ↓
task_dependency
 ↓
task
```

Avoid a separate generic graph engine for V1.

---

# 139. Schedule Block Types

Potential types:

```text
task
break
buffer
focus
review
```

Only persist types that have real product semantics.

---

# 140. Schedule Block Status

Potential:

```text
planned
completed
missed
cancelled
rescheduled
```

Do not confuse block status with task status.

---

# 141. Task vs Schedule Block

Important:

```text
Task
= work that exists

Schedule Block
= planned occurrence of that work
```

One task may have:

```text
multiple schedule blocks
```

across days.

---

# 142. Partial Completion

Partial work should update:

```text
remaining effort
progress
activity
```

while preserving the original task estimate.

---

# 143. Missed Block

A missed schedule block does not necessarily mean:

```text
task cancelled
```

It may trigger:

```text
dynamic rescheduling
```

---

# 144. Progress Aggregation

Progress may be derived from:

```text
task completion
activity
manual records
```

according to explicit domain rules.

Avoid maintaining many duplicate counters that can drift.

---

# 145. Derived Counters

If storing counters such as:

```text
completed_minutes
```

ensure there is a defined source and reconciliation mechanism.

Authoritative event/record data should remain available.

---

# 146. Audit and Historical Data

Important planning changes should be traceable where required:

```text
schedule generation
deadline change
task completion
integration change
AI proposal acceptance
```

Audit logs supplement, not replace, authoritative state.

---

# 147. Data Retention

Define retention separately for:

```text
operational data
job records
logs
audit records
uploaded files
AI interactions
integration history
```

Do not keep everything forever without reason.

---

# 148. Privacy Minimization

Store only data required for:

```text
product functionality
security
audit
legal/operational needs
```

AI processing should receive minimal required context.

---

# 149. AI Data Storage

Avoid permanent storage of:

```text
full private prompts
full model outputs
voice transcripts
```

unless required by product behavior.

Use references or summarized records when appropriate.

---

# 150. Voice Data

Audio files should have:

```text
private storage
retention policy
processing status
ownership
```

Delete raw audio when no longer needed if product requirements permit.

---

# 151. Timetable Files

PDF/image files should have:

```text
private storage
checksum
processing status
ownership
retention policy
```

---

# 152. Checksum

A file checksum can support:

```text
deduplication
integrity checking
safe processing
```

It must not replace authorization.

---

# 153. Database Migration Structure

Conceptually:

```text
backend/
└── migrations/
    ├── 001_initial_schema
    ├── 002_add_schedule_versions
    ├── 003_add_jobs
    └── ...
```

Actual migration tooling is selected in implementation.

---

# 154. Migration Rules

Each migration should be:

```text
small
focused
reviewed
repeatable in deployment process
```

Avoid mixing unrelated schema changes in one migration.

---

# 155. Migration Testing

Test:

```text
clean database → all migrations
existing database → new migration
```

where practical.

---

# 156. Schema Drift

CI should detect differences between:

```text
declared migration state
```

and:

```text
expected schema
```

Do not rely on manually edited production databases.

---

# 157. Seed Data

Development/test seed data must never contain:

```text
real user data
real tokens
production secrets
```

Use deterministic synthetic fixtures.

---

# 158. Test Database

Integration tests should use an isolated database/schema.

Tests must not mutate production data.

---

# 159. Transaction Test Isolation

Tests that modify data should cleanly isolate state through:

```text
transactions
fixtures
database reset
temporary schema
```

according to the chosen test architecture.

---

# 160. Database Testing Matrix

```text
schema
constraints
migrations
repositories
transactions
authorization
RLS
concurrency
pagination
indexes
performance
```

---

# 161. Security Testing

Test:

```text
cross-user reads
cross-user updates
cross-user deletes
IDOR
RLS bypass
malformed IDs
SQL injection
oversized payloads
unauthorized jobs
```

---

# 162. Concurrency Testing

Important scenarios:

```text
two task completions
two schedule generations
duplicate job execution
simultaneous task updates
calendar sync overlap
```

Verify:

```text
no duplicate authoritative state
```

---

# 163. Schedule Concurrency

Two schedule jobs should not blindly overwrite each other.

Use:

```text
state version
schedule version
optimistic locking
```

or another explicit concurrency strategy.

---

# 164. Integration Concurrency

Prevent overlapping synchronization where unsafe.

Possible:

```text
per-user integration lock
provider sync cursor
idempotency key
```

---

# 165. Job Concurrency

The database job state must support:

```text
atomic claim
lease
attempt tracking
```

---

# 166. Database Failure Modes

Design for:

```text
connection timeout
deadlock
serialization failure
constraint violation
provider result conflict
migration failure
storage mismatch
```

Only retry errors known to be transient.

---

# 167. Deadlock Handling

If deadlocks occur:

```text
retry transaction safely
```

where operation is idempotent and retryable.

Do not hide persistent deadlocks with infinite retries.

---

# 168. Serialization Failure

For optimistic/concurrent transactions:

```text
retry boundedly
```

if the database indicates a transient serialization conflict.

---

# 169. Unique Constraint Conflict

A unique conflict may mean:

```text
duplicate request
```

or:

```text
real application conflict
```

Map it deliberately.

Do not return generic success for every conflict.

---

# 170. Database Error Boundary

Repository layer should translate raw database exceptions into safe application/domain errors.

Do not expose:

```text
SQL
stack traces
database host
constraint internals
```

to users.

---

# 171. Repository Ownership

Repositories own:

```text
database access
query construction
mapping persistence records
```

They do not own:

```text
business decisions
AI decisions
scheduler decisions
authorization policy
```

---

# 172. Service Ownership

Services own:

```text
business orchestration
authorization checks
transaction boundaries
module coordination
```

---

# 173. Domain Ownership

Domain logic owns:

```text
invariants
calculations
state transitions
pure business rules
```

It should not know:

```text
HTTP
SQLAlchemy session
provider SDK
```

---

# 174. Database Adapter

Infrastructure may map:

```text
ORM model
 ↔
domain/entity representation
```

Avoid leaking ORM-specific objects into every layer.

---

# 175. ORM Rule

ORM is an implementation mechanism.

The architecture remains:

```text
service
 ↓
repository
 ↓
ORM
 ↓
PostgreSQL
```

Do not let ORM models become the entire business model.

---

# 176. Database Diagram — Core Planning

```mermaid
erDiagram

    PROFILE ||--o{ GOAL : owns
    PROFILE ||--o{ ROADMAP : owns
    PROFILE ||--o{ RESOURCE : owns
    PROFILE ||--o{ TASK : owns
    PROFILE ||--o{ AVAILABILITY_RULE : owns
    PROFILE ||--o{ CALENDAR_EVENT : owns
    PROFILE ||--o{ SCHEDULE_VERSION : owns
    PROFILE ||--o{ WEEKLY_TARGET : owns
    PROFILE ||--o{ PROGRESS_RECORD : owns
    PROFILE ||--o{ ACTIVITY_RECORD : owns

    GOAL ||--o{ ROADMAP : organizes
    ROADMAP ||--o{ ROADMAP_ITEM : contains
    ROADMAP_ITEM ||--o{ ROADMAP_ITEM : parent
    ROADMAP_ITEM ||--o{ TASK : generates

    RESOURCE ||--o{ TASK : supports

    TASK ||--o{ TASK_DEPENDENCY : predecessor
    TASK ||--o{ TASK_DEPENDENCY : successor

    SCHEDULE_VERSION ||--o{ SCHEDULE_BLOCK : contains
    TASK ||--o{ SCHEDULE_BLOCK : scheduled
    CALENDAR_EVENT ||--o{ SCHEDULE_BLOCK : constrains
```

---

# 177. Database Diagram — Operations

```mermaid
erDiagram

    PROFILE ||--o{ INTEGRATION : owns
    INTEGRATION ||--o{ CALENDAR_EVENT : imports
    INTEGRATION ||--o{ ACTIVITY_RECORD : imports

    PROFILE ||--o{ FILE_OBJECT : uploads
    FILE_OBJECT ||--o{ JOB : processes

    PROFILE ||--o{ JOB : creates
    PROFILE ||--o{ NOTIFICATION : receives
    PROFILE ||--o{ AI_INTERACTION : initiates
    AI_INTERACTION ||--o{ AI_PROPOSAL : produces
    AI_INTERACTION ||--o{ JOB : triggers

    JOB ||--o{ NOTIFICATION : produces

    PROFILE ||--o{ AUDIT_LOG : generates
    PROFILE ||--o{ OUTBOX_EVENT : owns
```

---

# 178. Full Conceptual ERD

```mermaid
erDiagram

    PROFILE {
        uuid id PK
        uuid user_id UK
        string display_name
        string timezone
        string locale
        jsonb preferences
        timestamp created_at
        timestamp updated_at
    }

    GOAL {
        uuid id PK
        uuid user_id FK
        string title
        text description
        string status
        int priority
        date start_date
        date target_date
        timestamp created_at
        timestamp updated_at
    }

    ROADMAP {
        uuid id PK
        uuid user_id FK
        uuid goal_id FK
        string title
        text description
        string status
        string source
        timestamp created_at
        timestamp updated_at
    }

    ROADMAP_ITEM {
        uuid id PK
        uuid roadmap_id FK
        uuid parent_id FK
        string title
        text description
        string item_type
        int sequence
        string status
        int estimated_effort_minutes
        jsonb metadata
        timestamp created_at
        timestamp updated_at
    }

    RESOURCE {
        uuid id PK
        uuid user_id FK
        string title
        text description
        string resource_type
        string url
        string provider
        int duration_minutes
        jsonb metadata
        timestamp created_at
        timestamp updated_at
    }

    TASK {
        uuid id PK
        uuid user_id FK
        uuid roadmap_item_id FK
        uuid resource_id FK
        string title
        text description
        string status
        int priority
        int original_estimate_minutes
        int remaining_effort_minutes
        timestamp deadline
        timestamp start_after
        int minimum_block_minutes
        int maximum_block_minutes
        int version
        timestamp completed_at
        timestamp created_at
        timestamp updated_at
    }

    TASK_DEPENDENCY {
        uuid id PK
        uuid predecessor_task_id FK
        uuid successor_task_id FK
        string dependency_type
        timestamp created_at
    }

    AVAILABILITY_RULE {
        uuid id PK
        uuid user_id FK
        int day_of_week
        time start_time
        time end_time
        string timezone
        string rule_type
        int priority
        boolean active
        timestamp created_at
        timestamp updated_at
    }

    CALENDAR_EVENT {
        uuid id PK
        uuid user_id FK
        uuid integration_id FK
        string external_event_id
        string title
        text description
        timestamp start_at
        timestamp end_at
        string timezone
        boolean is_all_day
        string event_type
        string source
        string sync_state
        timestamp created_at
        timestamp updated_at
    }

    SCHEDULE_VERSION {
        uuid id PK
        uuid user_id FK
        int version_number
        string generation_reason
        string status
        timestamp generated_at
        timestamp created_at
    }

    SCHEDULE_BLOCK {
        uuid id PK
        uuid user_id FK
        uuid task_id FK
        uuid calendar_event_id FK
        uuid schedule_version_id FK
        timestamp start_at
        timestamp end_at
        string status
        string block_type
        timestamp created_at
        timestamp updated_at
    }

    WEEKLY_TARGET {
        uuid id PK
        uuid user_id FK
        uuid goal_id FK
        uuid roadmap_id FK
        date week_start
        date week_end
        int target_minutes
        int target_units
        int completed_minutes
        int completed_units
        string status
        timestamp created_at
        timestamp updated_at
    }

    PROGRESS_RECORD {
        uuid id PK
        uuid user_id FK
        uuid task_id FK
        uuid goal_id FK
        uuid roadmap_id FK
        string progress_type
        decimal amount
        string unit
        timestamp recorded_at
        string source
        jsonb metadata
    }

    ACTIVITY_RECORD {
        uuid id PK
        uuid user_id FK
        uuid task_id FK
        string source
        string external_id
        string activity_type
        timestamp occurred_at
        int duration_minutes
        jsonb metadata
        timestamp created_at
    }

    NOTIFICATION {
        uuid id PK
        uuid user_id FK
        uuid job_id FK
        string type
        string title
        text body
        jsonb data
        string status
        timestamp scheduled_for
        timestamp sent_at
        timestamp read_at
        timestamp created_at
    }

    INTEGRATION {
        uuid id PK
        uuid user_id FK
        string provider
        string status
        jsonb scopes
        string external_account_id
        timestamp connected_at
        timestamp last_sync_at
        jsonb metadata
        timestamp created_at
        timestamp updated_at
    }

    FILE_OBJECT {
        uuid id PK
        uuid user_id FK
        string storage_bucket
        string storage_path
        string original_filename
        string mime_type
        bigint size_bytes
        string checksum
        string status
        string purpose
        timestamp created_at
        timestamp updated_at
    }

    JOB {
        uuid id PK
        uuid user_id FK
        string job_type
        string status
        jsonb payload
        int payload_version
        int attempt_count
        int max_attempts
        timestamp next_attempt_at
        timestamp started_at
        timestamp finished_at
        timestamp heartbeat_at
        string request_id
        string correlation_id
        string idempotency_key
        string result_reference
        string error_code
        timestamp created_at
        timestamp updated_at
    }

    AI_INTERACTION {
        uuid id PK
        uuid user_id FK
        string operation_type
        string status
        string provider
        string model
        string input_reference
        string output_reference
        timestamp created_at
        timestamp completed_at
    }

    AI_PROPOSAL {
        uuid id PK
        uuid user_id FK
        uuid ai_interaction_id FK
        string proposal_type
        string status
        jsonb structured_payload
        timestamp expires_at
        timestamp created_at
        timestamp updated_at
    }

    AUDIT_LOG {
        uuid id PK
        uuid user_id FK
        string actor_type
        uuid actor_id
        string action
        string entity_type
        uuid entity_id
        string request_id
        string correlation_id
        jsonb metadata
        timestamp created_at
    }

    OUTBOX_EVENT {
        uuid id PK
        string event_type
        string aggregate_type
        uuid aggregate_id
        jsonb payload
        string status
        int attempt_count
        timestamp published_at
        timestamp created_at
    }

    PROFILE ||--o{ GOAL : owns
    PROFILE ||--o{ ROADMAP : owns
    PROFILE ||--o{ RESOURCE : owns
    PROFILE ||--o{ TASK : owns
    PROFILE ||--o{ AVAILABILITY_RULE : owns
    PROFILE ||--o{ CALENDAR_EVENT : owns
    PROFILE ||--o{ SCHEDULE_VERSION : owns
    PROFILE ||--o{ WEEKLY_TARGET : owns
    PROFILE ||--o{ PROGRESS_RECORD : owns
    PROFILE ||--o{ ACTIVITY_RECORD : owns
    PROFILE ||--o{ NOTIFICATION : receives
    PROFILE ||--o{ INTEGRATION : owns
    PROFILE ||--o{ FILE_OBJECT : owns
    PROFILE ||--o{ JOB : creates
    PROFILE ||--o{ AI_INTERACTION : initiates
    PROFILE ||--o{ AI_PROPOSAL : owns
    PROFILE ||--o{ AUDIT_LOG : generates

    GOAL ||--o{ ROADMAP : supports
    ROADMAP ||--o{ ROADMAP_ITEM : contains
    ROADMAP_ITEM ||--o{ ROADMAP_ITEM : parent
    ROADMAP_ITEM ||--o{ TASK : produces

    RESOURCE ||--o{ TASK : supports

    TASK ||--o{ TASK_DEPENDENCY : predecessor
    TASK ||--o{ TASK_DEPENDENCY : successor
    TASK ||--o{ PROGRESS_RECORD : tracks
    TASK ||--o{ ACTIVITY_RECORD : evidences
    TASK ||--o{ SCHEDULE_BLOCK : scheduled

    CALENDAR_EVENT ||--o{ SCHEDULE_BLOCK : influences
    SCHEDULE_VERSION ||--o{ SCHEDULE_BLOCK : contains

    INTEGRATION ||--o{ CALENDAR_EVENT : synchronizes
    INTEGRATION ||--o{ ACTIVITY_RECORD : imports

    FILE_OBJECT ||--o{ JOB : processed_by
    AI_INTERACTION ||--o{ JOB : triggers
    AI_INTERACTION ||--o{ AI_PROPOSAL : produces
    JOB ||--o{ NOTIFICATION : produces


---

# 179. Normalization Target

The relational model should generally target:

```text
1NF
2NF
3NF
```

while allowing deliberate denormalization only when:

```text
measured query cost
+
clear ownership
+
reconciliation strategy
```

justify it.

---

# 180. Derived Data

Derived values include:

```text
dashboard summaries
weekly completion percentages
remaining effort aggregates
activity summaries
schedule statistics
```

They should be recomputable from authoritative records.

---

# 181. Derived Data Rule

If a derived value becomes inconsistent:

```text
authoritative records
```

must be sufficient to repair it.

Never make an unrecoverable cache the only representation of important state.

---

# 182. Data Lifecycle

Typical task lifecycle:

```text
created
 ↓
planned
 ↓
in_progress
 ↓
completed
```

Alternative:

```text
created
 ↓
blocked
 ↓
planned
 ↓
cancelled
```

The database stores state; the domain layer owns transition rules.

---

# 183. Roadmap Lifecycle

```text
draft
 ↓
active
 ↓
paused
 ↓
completed
 ↓
archived
```

Not every roadmap must pass through every state.

---

# 184. Goal Lifecycle

```text
active
 ↓
completed
```

or:

```text
active
 ↓
paused
 ↓
active
```

or:

```text
active
 ↓
archived
```

---

# 185. Schedule Lifecycle

```text
generated
 ↓
active
 ↓
superseded
```

Blocks may independently become:

```text
completed
missed
cancelled
rescheduled
```

---

# 186. Integration Lifecycle

```text
connected
 ↓
syncing
 ↓
connected
```

Failure:

```text
connected
 ↓
error
 ↓
reauthorization
 ↓
connected
```

---

# 187. File Lifecycle

```text
uploaded
 ↓
queued
 ↓
processing
 ↓
processed
```

Failure:

```text
processing
 ↓
failed
```

Security rejection:

```text
uploaded
 ↓
rejected
```

---

# 188. AI Interaction Lifecycle

```text
created
 ↓
processing
 ↓
validated
 ↓
completed
```

Failure:

```text
processing
 ↓
failed
```

---

# 189. Data Ownership Diagram

```mermaid
flowchart TB

    PROFILE["Profile"]

    GOALS["Goals"]
    ROADMAPS["Roadmaps"]
    RESOURCES["Resources"]
    TASKS["Tasks"]
    AVAILABILITY["Availability"]
    CALENDAR["Calendar"]
    SCHEDULE["Scheduling"]
    TARGETS["Weekly Targets"]
    PROGRESS["Progress"]
    NOTIFICATIONS["Notifications"]
    INTEGRATIONS["Integrations"]
    FILES["Files"]
    AI["AI"]
    JOBS["Background Jobs"]
    AUDIT["Audit"]

    PROFILE --> GOALS
    PROFILE --> ROADMAPS
    PROFILE --> RESOURCES
    PROFILE --> TASKS
    PROFILE --> AVAILABILITY
    PROFILE --> CALENDAR
    PROFILE --> SCHEDULE
    PROFILE --> TARGETS
    PROFILE --> PROGRESS
    PROFILE --> NOTIFICATIONS
    PROFILE --> INTEGRATIONS
    PROFILE --> FILES
    PROFILE --> AI
    PROFILE --> JOBS
    PROFILE --> AUDIT
```

---

# 190. Database Request Flow

```mermaid
sequenceDiagram

    participant Client
    participant API
    participant Service
    participant Repository
    participant PostgreSQL

    Client->>API: Request
    API->>API: Authenticate + Authorize
    API->>Service: Validated command
    Service->>Service: Apply domain rules
    Service->>Repository: Query / mutation
    Repository->>PostgreSQL: SQL
    PostgreSQL-->>Repository: Result
    Repository-->>Service: Domain data
    Service-->>API: Result
    API-->>Client: Response
```

---

# 191. Transaction Flow

```mermaid
sequenceDiagram

    participant Service
    participant Repository
    participant DB

    Service->>DB: BEGIN
    Service->>Repository: Mutation
    Repository->>DB: Write
    DB-->>Repository: Constraint result
    Repository-->>Service: Success
    Service->>DB: COMMIT
```

Failure:

```mermaid
sequenceDiagram

    participant Service
    participant Repository
    participant DB

    Service->>DB: BEGIN
    Service->>Repository: Mutation
    Repository->>DB: Write
    DB-->>Repository: Error
    Repository-->>Service: Domain-safe error
    Service->>DB: ROLLBACK
```

---

# 192. Task Completion Data Flow

```mermaid
flowchart TB

    REQUEST["Complete Task"]

    AUTH["Authorize"]

    TASK["Task Service"]

    TX["Transaction"]

    TASKSTATE["Update Task State"]

    PROGRESS["Create Progress Record"]

    ACTIVITY["Create Activity Record"]

    OUTBOX["Create Outbox Event"]

    COMMIT["Commit"]

    JOB["Optional Notification / Replan Job"]

    REQUEST --> AUTH
    AUTH --> TASK
    TASK --> TX

    TX --> TASKSTATE
    TX --> PROGRESS
    TX --> ACTIVITY
    TX --> OUTBOX

    TASKSTATE --> COMMIT
    PROGRESS --> COMMIT
    ACTIVITY --> COMMIT
    OUTBOX --> COMMIT

    COMMIT --> JOB
```

---

# 193. Schedule Persistence Flow

```mermaid
flowchart TB

    CONTEXT["Planning Context"]

    SCHEDULER["Scheduler"]

    CANDIDATE["Candidate Schedule"]

    VALIDATOR["Schedule Validator"]

    VERSION["Create Schedule Version"]

    BLOCKS["Persist Schedule Blocks"]

    COMMIT["Commit"]

    CONTEXT --> SCHEDULER
    SCHEDULER --> CANDIDATE
    CANDIDATE --> VALIDATOR
    VALIDATOR --> VERSION
    VERSION --> BLOCKS
    BLOCKS --> COMMIT
```

---

# 194. AI Proposal Persistence

```mermaid
flowchart TB

    REQUEST["AI Request"]

    JOB["AI Job"]

    AI["AI Service"]

    OUTPUT["Structured Output"]

    VALIDATE["Validate"]

    PROPOSAL["AI Proposal"]

    CONFIRM["User Confirmation"]

    SERVICE["Owning Business Service"]

    DB[("PostgreSQL")]

    REQUEST --> JOB
    JOB --> AI
    AI --> OUTPUT
    OUTPUT --> VALIDATE
    VALIDATE --> PROPOSAL
    PROPOSAL --> DB
    PROPOSAL --> CONFIRM
    CONFIRM --> SERVICE
    SERVICE --> DB
```

---

# 195. Database Security Boundary

```mermaid
flowchart TB

    CLIENT["Flutter"]

    AUTH["Supabase Auth"]

    API["FastAPI"]

    AUTHZ["Authorization"]

    SERVICE["Service"]

    RLS["PostgreSQL RLS"]

    DB[("PostgreSQL")]

    CLIENT --> AUTH
    CLIENT --> API
    API --> AUTHZ
    AUTHZ --> SERVICE
    SERVICE --> RLS
    RLS --> DB
```

RLS is defense in depth, not a replacement for backend authorization.

---

# 196. Data Flow Rule

The normal mutation path is:

```text
Flutter
 ↓
API
 ↓
Authorization
 ↓
Service
 ↓
Domain
 ↓
Repository
 ↓
PostgreSQL
```

Not:

```text
Flutter
 ↓
direct database mutation
```

and not:

```text
AI
 ↓
direct database mutation
```

---

# 197. Agent Database Inspection Procedure

Before modifying schema:

```text
1. Read this document.
2. Inspect existing migrations.
3. Inspect ORM models.
4. Inspect repository queries.
5. Inspect service ownership.
6. Inspect existing constraints.
7. Inspect indexes.
8. Inspect RLS policies.
9. Search for all references to affected tables/columns.
10. Design migration.
11. Test migration.
12. Test existing behavior.
13. Review performance.
14. Review security.
15. Update context.md.
16. Update repeated bugs.md if applicable.
```

---

# 198. Agent Rule — No Duplicate Table

Before creating a table:

```text
search the repository
```

for:

```text
existing model
migration
table
repository
schema
```

Do not create:

```text
tasks_v2
user_tasks
task_data
```

simply because the existing implementation was not inspected.

---

# 199. Agent Rule — No Arbitrary Column

Before adding a column:

```text
identify its business meaning
```

Then determine:

```text
required?
nullable?
indexed?
unique?
server-derived?
audited?
```

---

# 200. Agent Rule — No Business Logic in SQL by Accident

Database constraints are valuable.

But complex business algorithms such as:

```text
schedule optimization
AI decisions
task prioritization
```

belong in application/domain layers unless a database-specific implementation is intentionally justified.

---

# 201. Agent Rule — Query Before Index

Before adding an index:

```text
identify query
inspect query plan
measure workload
```

Avoid speculative indexes.

---

# 202. Agent Rule — Migration Before Model Assumption

Never change ORM models and assume production schema follows automatically.

The schema changes through:

```text
versioned migration
```

according to project policy.

---

# 203. Agent Rule — Never Drop Data Casually

Before destructive migration:

```text
identify dependent code
backup/recovery plan
migration ordering
rollback/forward strategy
```

Destructive operations require explicit review.

---

# 204. Agent Rule — Tenant Safety

For every query involving user-owned data ask:

```text
Where is user ownership enforced?
```

If the answer is:

```text
nowhere
```

the implementation is incomplete.

---

# 205. Agent Rule — Server Authority

Do not trust Flutter for:

```text
user_id
ownership
created_at
completion timestamp
permissions
schedule authority
```

The server/database must establish authoritative values.

---

# 206. Agent Rule — External Identity

Never assume:

```text
external_event_id
GitHub ID
Notion ID
```

is globally unique across every provider.

Scope external IDs by integration/provider where necessary.

---

# 207. Agent Rule — Historical State

Before deleting records ask:

```text
Does the product need this history?
Does audit depend on it?
Does progress depend on it?
Does synchronization depend on it?
```

If yes, archive/preserve rather than delete blindly.

---

# 208. Agent Rule — Derived Data Recovery

For every stored derived value:

```text
What is its source?
How can it be recalculated?
What happens if it becomes inconsistent?
```

If no answer exists, reconsider storing it.

---

# 209. Database Performance Gate

Before schema completion:

```text
[ ] Expected high-volume queries identified
[ ] Indexes mapped to query patterns
[ ] N+1 risks reviewed
[ ] Pagination defined
[ ] Connection pooling considered
[ ] Large JSONB fields reviewed
[ ] Bulk operations reviewed
[ ] Schedule queries reviewed
[ ] Job queries reviewed
[ ] Integration sync queries reviewed
```

---

# 210. Database Security Gate

```text
[ ] Ownership on user data
[ ] RLS policy strategy
[ ] Backend authorization
[ ] IDOR tests
[ ] Foreign keys
[ ] Unique constraints
[ ] CHECK constraints
[ ] Secret fields protected
[ ] Tokens not exposed
[ ] Audit strategy
[ ] Sensitive data minimization
[ ] SQL injection protection
```

---

# 211. Database Reliability Gate

```text
[ ] Transactions
[ ] Concurrency strategy
[ ] Versioning
[ ] Idempotency
[ ] Migration strategy
[ ] Backup strategy
[ ] Restore procedure
[ ] Job recovery
[ ] Outbox where required
[ ] Reconciliation where required
```

---

# 212. Database Definition of Done

The database architecture is ready for implementation when:

```text
✓ Core entities identified
✓ Module ownership defined
✓ Relationships defined
✓ Foreign keys defined
✓ Tenant boundaries defined
✓ Lifecycle states defined
✓ Critical constraints identified
✓ Index strategy identified
✓ Transaction boundaries defined
✓ Concurrency strategy defined
✓ RLS strategy defined
✓ Sensitive-data policy defined
✓ Job state model defined
✓ Integration state model defined
✓ Schedule versioning defined
✓ Migration strategy defined
✓ Testing strategy defined
✓ Performance risks identified
✓ Security risks identified
✓ Agent rules documented
```

---

# 213. Frozen Database Invariants

```text
1. PostgreSQL is the persistent product source of truth.
2. Every user-owned entity has an explicit ownership path.
3. Authentication identity is owned by Supabase Auth.
4. Application profile data is owned by the Profile module.
5. Each business table has one authoritative owning module.
6. Cross-module writes go through the owning service.
7. Repositories do not make business decisions.
8. Foreign keys protect relational integrity.
9. Critical invariants are reinforced by database constraints where practical.
10. User ownership is enforced at the backend.
11. RLS provides defense in depth.
12. Service-role access is never exposed to clients.
13. Tasks represent executable work.
14. Roadmap items represent structured objectives.
15. Schedule blocks represent planned occurrences of work.
16. Schedule versions group generated plans.
17. Remaining effort is distinct from original effort.
18. Progress is attributable to explicit records.
19. Activity evidence does not automatically equal mastery.
20. External provider state is normalized into application state.
21. External IDs are scoped correctly.
22. Job state is durable.
23. Queue transport is not product state.
24. AI output is not authoritative until validated and accepted where required.
25. Files remain private by default.
26. Large binary content does not belong in normal relational rows.
27. Secrets do not belong in ordinary database records unless securely designed.
28. Long external calls never hold unnecessary database transactions.
29. Important state changes are auditable where required.
30. Derived data remains recoverable from authoritative records.
31. Destructive schema changes are staged safely.
32. Migrations are version-controlled.
33. Indexes are justified by query patterns.
34. Pagination prevents unbounded collection responses.
35. Concurrent operations use explicit consistency mechanisms.
36. Database errors are translated into safe application errors.
37. Schema changes require repository-wide impact analysis.
38. Agents must inspect existing schema before creating or modifying entities.
39. Production data is never used as casual test data.
40. Database complexity must remain proportional to actual product requirements.
```

---

# 214. Final Data Architecture

```mermaid
flowchart TB

    USER["Authenticated User"]

    subgraph IDENTITY["Identity"]
        AUTH["Supabase Auth"]
        PROFILE["Profile"]
    end

    subgraph PLANNING["Planning State"]
        GOALS["Goals"]
        ROADMAPS["Roadmaps"]
        ITEMS["Roadmap Items"]
        RESOURCES["Resources"]
        TASKS["Tasks"]
        DEPS["Task Dependencies"]
        AVAIL["Availability"]
        CAL["Calendar Events"]
    end

    subgraph EXECUTION["Schedule / Progress"]
        SV["Schedule Versions"]
        SB["Schedule Blocks"]
        WT["Weekly Targets"]
        PR["Progress Records"]
        AR["Activity Records"]
    end

    subgraph INTELLIGENCE["Intelligence"]
        AI["AI Interactions"]
        PROP["AI Proposals"]
    end

    subgraph OPERATIONS["Operations"]
        JOBS["Jobs"]
        FILES["File Objects"]
        INT["Integrations"]
        NOTIFY["Notifications"]
        AUDIT["Audit Logs"]
        OUTBOX["Outbox Events"]
    end

    DB[("PostgreSQL")]

    AUTH --> PROFILE
    PROFILE --> GOALS
    PROFILE --> ROADMAPS
    PROFILE --> RESOURCES
    PROFILE --> TASKS
    PROFILE --> AVAIL
    PROFILE --> CAL

    GOALS --> ROADMAPS
    ROADMAPS --> ITEMS
    ITEMS --> TASKS
    RESOURCES --> TASKS
    TASKS --> DEPS

    AVAIL --> SV
    CAL --> SV
    TASKS --> SV
    SV --> SB

    TASKS --> PR
    TASKS --> AR
    GOALS --> WT
    ROADMAPS --> WT

    PROFILE --> AI
    AI --> PROP

    PROFILE --> JOBS
    PROFILE --> FILES
    PROFILE --> INT
    PROFILE --> NOTIFY
    PROFILE --> AUDIT
    OUTBOX --> JOBS

    PROFILE --> DB
    GOALS --> DB
    ROADMAPS --> DB
    ITEMS --> DB
    RESOURCES --> DB
    TASKS --> DB
    DEPS --> DB
    AVAIL --> DB
    CAL --> DB
    SV --> DB
    SB --> DB
    WT --> DB
    PR --> DB
    AR --> DB
    AI --> DB
    PROP --> DB
    JOBS --> DB
    FILES --> DB
    INT --> DB
    NOTIFY --> DB
    AUDIT --> DB
    OUTBOX --> DB
```

---

# 215. Final Database Principle

The complete persistence model follows:

```text
AUTHENTICATE
     ↓
IDENTIFY USER
     ↓
AUTHORIZE OWNERSHIP
     ↓
ENTER OWNING MODULE
     ↓
APPLY DOMAIN RULES
     ↓
TRANSACTION
     ↓
REPOSITORY
     ↓
POSTGRESQL
     ↓
AUTHORITATIVE STATE
```

The database should remain:

```text
RELATIONAL
+
TENANT-SAFE
+
CONSTRAINT-PROTECTED
+
TRANSACTIONAL
+
INDEXED FOR REAL QUERIES
+
MIGRATION-DRIVEN
+
OBSERVABLE
+
RECOVERABLE
```

while avoiding:

```text
duplicate sources of truth
unbounded JSONB
arbitrary direct table access
unnecessary denormalization
speculative indexes
hidden ownership
unsafe cascades
unversioned schema changes
```

This document is the database reference point for the subsequent UML/domain model, security architecture, workflow diagrams, and implementation migrations.
