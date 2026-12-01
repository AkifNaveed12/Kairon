# A18 — Offline-First, Synchronization & Conflict Resolution Architecture

## 1. Purpose

This document defines how the Adaptive Personal Planning System behaves when the Flutter client is offline, partially connected, reconnecting, or operating across multiple devices.

The architecture must preserve:

- authoritative backend state,
- user productivity during temporary connectivity loss,
- safe local caching,
- deterministic synchronization,
- conflict detection,
- conflict resolution,
- idempotency,
- ordering where required,
- security,
- data integrity,
- graceful recovery.

The core principle is:

```text
OFFLINE CAPABILITY
        +
AUTHORITATIVE SERVER STATE
        +
EXPLICIT SYNCHRONIZATION
        +
SAFE CONFLICT RESOLUTION
```

Offline functionality is an availability mechanism.

It is not permission for the client to become a second permanent source of truth.

---

# 2. Architectural Position

```text
                 ┌─────────────────────┐
                 │   PostgreSQL        │
                 │ Authoritative State │
                 └─────────┬───────────┘
                           │
                      HTTPS / API
                           │
                           v
                 ┌─────────────────────┐
                 │      FastAPI        │
                 │ Sync + Domain Rules │
                 └─────────┬───────────┘
                           │
                           v
                 ┌─────────────────────┐
                 │    Flutter App      │
                 └─────────┬───────────┘
                           │
              ┌────────────┴────────────┐
              │                         │
              v                         v
      Local Read Cache            Local Change Queue
              │                         │
              └────────────┬────────────┘
                           │
                     Sync Engine
                           │
                           v
                    Conflict Resolver
```

The Flutter client may temporarily operate from local state.

The backend remains authoritative after synchronization.

---

# 3. Source-of-Truth Rules

| Concern | Authority |
|---|---|
| Persistent product state | PostgreSQL |
| Authentication identity | Supabase Auth |
| Business rules | Backend/domain |
| Schedule decisions | Scheduler |
| Task state after synchronization | Backend |
| Goal state after synchronization | Backend |
| Roadmap state after synchronization | Backend |
| Local cached reads | Flutter local cache |
| Unsynced local mutations | Flutter change queue |
| Conflict resolution policy | Backend/application contract |
| Temporary sync metadata | Client/backend sync subsystem |
| Notification delivery | Notification subsystem |

The local database/cache is therefore:

```text
LOCAL CACHE ≠ SERVER SOURCE OF TRUTH
```

---

# 4. Offline Goals

The first implementation should support useful offline behavior without attempting to reproduce the entire backend locally.

Offline support should prioritize:

- viewing recently synchronized data,
- viewing today's schedule,
- viewing relevant tasks,
- viewing goals/roadmaps already cached,
- recording simple user actions,
- marking work completed where safely supported,
- recording activity,
- queuing mutations,
- showing synchronization state,
- retrying synchronization.

Complex server-authoritative operations should remain online-first.

---

# 5. Offline Capability Matrix

| Operation | Offline |
|---|---|
| View cached dashboard | Yes |
| View cached tasks | Yes |
| View cached goals | Yes |
| View cached roadmap | Yes |
| View cached schedule | Yes |
| Mark task completed | Yes, if designed as queued mutation |
| Record activity | Yes |
| Create simple task | Potentially |
| Edit simple task | Potentially |
| Generate authoritative schedule | No |
| Dynamic rescheduling | No |
| AI generation | No |
| Voice transcription | Usually no |
| Timetable extraction | Usually no |
| Google Calendar sync | No |
| GitHub synchronization | No |
| Notion synchronization | No |
| YouTube API lookup | No |
| Security-sensitive account operations | Online required |
| Provider OAuth operations | Online required |

The exact offline matrix is finalized per feature.

---

# 6. Local Data Layers

Flutter should conceptually separate:

```text
REMOTE STATE
LOCAL CACHE
PENDING MUTATIONS
SYNC METADATA
```

Do not combine all four into one ambiguous data structure.

---

# 7. Local Cache

The local cache exists to support:

- fast rendering,
- offline reads,
- reduced repeated API calls,
- temporary resilience to connectivity loss.

Cached records should include enough metadata to determine freshness.

Conceptual metadata:

```text
entity_id
data
server_version
last_synced_at
expires_at / freshness policy
```

---

# 8. Pending Mutation Queue

A local mutation queue records operations that must reach the backend.

Conceptual fields:

```text
mutation_id
operation
entity_type
entity_id
payload
created_at
client_version
attempt_count
status
idempotency_key
last_error
```

The queue is temporary synchronization state.

It is not a replacement for PostgreSQL.

---

# 9. Mutation Lifecycle

```mermaid
stateDiagram-v2
    [*] --> CREATED
    CREATED --> QUEUED
    QUEUED --> SYNCING
    SYNCING --> SUCCEEDED
    SYNCING --> RETRYING
    SYNCING --> CONFLICT
    SYNCING --> FAILED
    RETRYING --> SYNCING
    CONFLICT --> RESOLVED
    CONFLICT --> USER_ACTION_REQUIRED
    USER_ACTION_REQUIRED --> QUEUED
    FAILED --> QUEUED
    SUCCEEDED --> [*]
    RESOLVED --> [*]
```

A failed mutation must not be silently discarded.

---

# 10. Read Flow

When online:

```text
Flutter
   ↓
Local Cache
   ↓
Display Immediately
   ↓
API Request
   ↓
Server Response
   ↓
Validate
   ↓
Update Cache
   ↓
Refresh UI
```

This provides fast UX while maintaining server freshness.

---

# 11. Stale-While-Revalidate

For suitable read-only data:

```text
LOCAL CACHE
   ↓
Render cached data
   ↓
Refresh from server
   ↓
Replace cache
```

The UI should communicate stale/offline state where it matters.

Never present old schedule data as guaranteed current when synchronization status is unknown.

---

# 12. Cache Freshness

Each cache category may have a different freshness policy.

Example:

```text
Today's schedule → short freshness
Goals → moderate freshness
Roadmap metadata → moderate freshness
Static reference/config → longer freshness
```

Freshness values should be based on actual product behavior rather than arbitrary global constants.

---

# 13. Online State

Connectivity state should be treated as a signal, not absolute truth.

Possible states:

```text
ONLINE
OFFLINE
CONNECTING
SYNCING
PARTIALLY_SYNCED
SYNC_ERROR
```

Network connectivity does not guarantee backend availability.

Therefore:

```text
DEVICE HAS NETWORK
    ≠
BACKEND REQUEST WILL SUCCEED
```

---

# 14. Sync Engine

The sync engine coordinates:

- local queue,
- remote reads,
- mutation upload,
- conflict detection,
- conflict resolution,
- cache refresh,
- retry,
- state reporting.

Conceptually:

```text
SyncEngine
    ├── ConnectivityMonitor
    ├── PullManager
    ├── PushManager
    ├── ConflictResolver
    ├── LocalCache
    └── MutationQueue
```

---

# 15. Synchronization Direction

Synchronization is bidirectional:

```text
PULL:
Server → Client

PUSH:
Client → Server
```

A complete cycle is:

```text
PULL
 ↓
APPLY REMOTE CHANGES
 ↓
PUSH LOCAL MUTATIONS
 ↓
RESOLVE CONFLICTS
 ↓
PULL AGAIN IF REQUIRED
 ↓
RECONCILE
```

The exact order may vary per endpoint, but the system must prevent stale local state from blindly overwriting newer server state.

---

# 16. Basic Sync Flow

```mermaid
sequenceDiagram
    participant App as Flutter
    participant Sync as SyncEngine
    participant API as FastAPI
    participant DB as PostgreSQL
    participant Queue as Local Mutation Queue

    App->>Sync: Start synchronization
    Sync->>API: Request changes since cursor/version
    API->>DB: Read authorized changes
    DB-->>API: Changes
    API-->>Sync: Remote changes + cursor

    Sync->>Sync: Apply remote changes
    Sync->>Queue: Read pending mutations

    loop Pending mutations
        Sync->>API: Push mutation + idempotency key
        API->>DB: Validate/version-check/mutate
        DB-->>API: Result
        API-->>Sync: Success/conflict/error
    end

    Sync->>API: Refresh affected state
    API-->>Sync: Current authoritative state
    Sync->>Sync: Reconcile cache
    Sync-->>App: Sync status
```

---

# 17. Server Versioning

Conflict detection requires a way to identify stale records.

Possible mechanisms:

```text
version number
updated_at with appropriate safeguards
ETag / If-Match
revision ID
```

A monotonically increasing version/revision is generally easier to reason about for mutable records.

The exact mechanism must be standardized at API/database implementation time.

---

# 18. Optimistic Concurrency

For mutable resources:

```text
Client reads:
version = 12

Client edits:
expected_version = 12

Server:
current_version = 13

Result:
CONFLICT
```

The server must not blindly overwrite version 13.

---

# 19. Conditional Mutation

Conceptual request:

```text
PATCH /tasks/{id}

If-Match: version-12

body:
{
  ...
}
```

Server:

```text
current version == 12
    → apply

current version != 12
    → conflict
```

This prevents lost updates.

---

# 20. Conflict Types

Not all conflicts are equal.

### Field conflict

Two clients change different fields.

### Same-field conflict

Two clients change the same field differently.

### State transition conflict

Example:

```text
Client A → COMPLETED
Client B → CANCELLED
```

### Delete/update conflict

```text
Client A → DELETE
Client B → UPDATE
```

### Schedule conflict

A stale client attempts to mutate a schedule version that has already been replaced.

---

# 21. Conflict Resolution Strategy

Use a hierarchy:

```text
1. Server/domain invariant
2. Explicit version/concurrency check
3. Safe automatic merge where semantics are clear
4. User resolution where meaning is ambiguous
5. Never silently discard meaningful user work
```

Do not use generic "last write wins" for every entity.

---

# 22. Safe Automatic Merge

Automatic merge may be used when semantics are unambiguous.

Example:

```text
Client A changes description
Client B changes priority
```

If the fields are independent and both changes are valid:

```text
MERGE
```

But this must be deliberately implemented.

---

# 23. Same-Field Conflict

Example:

```text
Server:
priority = HIGH

Client A:
priority = LOW

Client B:
priority = MEDIUM
```

Do not silently choose one unless the product explicitly defines the policy.

Potential response:

```text
CONFLICT
current_server_value
local_value
user_action_required
```

---

# 24. Task Completion Conflict

Task completion has special semantics.

Example:

```text
Client offline:
COMPLETED

Server:
already CANCELLED
```

The server/domain rules determine whether completion remains valid.

The client must not assume that local completion automatically wins.

---

# 25. Activity Conflict

Activity records can often be append-oriented.

Instead of updating one shared record:

```text
CREATE ACTIVITY EVENT
```

This reduces conflict risk.

For example:

```text
Device A → session completed
Device B → session completed
```

These may represent two legitimate observations rather than competing edits.

Duplicate detection still applies.

---

# 26. Append vs Mutable State

Prefer append-style records for evidence:

```text
Activity
Audit
Events
Telemetry
```

Use versioned mutable state for:

```text
Task
Goal
Roadmap
Preferences
Schedule
```

This distinction simplifies synchronization.

---

# 27. Schedule Synchronization

Schedules are highly authoritative.

Offline clients may display cached schedules.

However:

```text
OFFLINE CLIENT
    ≠
SCHEDULER AUTHORITY
```

The client must not perform independent authoritative dynamic rescheduling offline.

---

# 28. Stale Schedule Protection

Each schedule should be associated with a version.

Example:

```text
Client:
schedule_version = 18

Server:
schedule_version = 21
```

A client mutation based on version 18 must not overwrite version 21.

Flow:

```text
STALE SCHEDULE
    ↓
REJECT / REBASE
    ↓
FETCH CURRENT VERSION
    ↓
RENDER UPDATED PLAN
```

---

# 29. Offline Task Completion

A safe flow:

```mermaid
sequenceDiagram
    participant User
    participant App as Flutter
    participant Queue as Local Queue
    participant API as FastAPI
    participant Task as Task Service
    participant DB as PostgreSQL

    User->>App: Complete task
    App->>App: Update optimistic local state
    App->>Queue: Add completion mutation

    Note over App,Queue: Device may be offline

    App->>API: Submit mutation
    API->>Task: Validate ownership/rules
    Task->>DB: Conditional update
    DB-->>Task: Success/conflict
    Task-->>API: Result
    API-->>App: Success/conflict

    alt Success
        App->>Queue: Remove mutation
        App->>App: Reconcile local state
    else Conflict
        App->>App: Show resolution/reconciliation state
    end
```

---

# 30. Optimistic UI

Optimistic UI may be used for low-risk actions.

Example:

```text
User taps Complete
       ↓
UI immediately shows completed
       ↓
Mutation queued
       ↓
Server confirms
```

If the server rejects the operation:

```text
UI reverts/reconciles
       ↓
Explain failure
```

Optimistic UI must never imply that an unconfirmed mutation is permanently authoritative.

---

# 31. Offline Indicators

The UI should distinguish:

```text
Saved
Synced
Pending sync
Offline
Syncing
Conflict
Failed
```

A small sync indicator is preferable to confusing users with hidden synchronization behavior.

---

# 32. Mutation Idempotency

Every queued mutation should have an idempotency key.

Example:

```text
mutation_id = UUID
idempotency_key = deterministic/unique mutation identifier
```

If the same mutation reaches the server twice:

```text
First request:
APPLIED

Second request:
RETURN PREVIOUS RESULT / NO DUPLICATE EFFECT
```

---

# 33. Retry Policy

Retry transient failures:

- timeout,
- temporary network failure,
- backend unavailable,
- temporary rate limit.

Do not blindly retry:

- validation failure,
- authorization failure,
- permanent conflict,
- malformed request.

Use bounded exponential backoff with jitter.

---

# 34. Mutation Ordering

Ordering matters when mutations depend on one another.

Example:

```text
Create Task
   ↓
Update Task
```

The update must not reach the server before the create.

Possible ordering strategy:

```text
Per entity:
FIFO

Across independent entities:
parallel where safe
```

Do not globally serialize every mutation unless necessary.

---

# 35. Dependency-Aware Queue

A mutation may reference another pending mutation.

Example:

```text
M1: CREATE task
M2: COMPLETE task
```

Represent:

```text
M2 depends_on M1
```

Then:

```text
M1 succeeds
   ↓
M2 becomes eligible
```

If M1 fails permanently:

```text
M2 → CANCELLED / FAILED
```

---

# 36. Sync Batching

The system may batch compatible mutations:

```text
5 independent updates
    ↓
single sync request
```

But batching must preserve:

- authorization,
- idempotency,
- ordering,
- per-mutation result,
- conflict details.

Do not use batching to bypass normal domain validation.

---

# 37. Pull Cursors

For efficient synchronization, the server may expose:

```text
cursor
```

Conceptual flow:

```text
Initial sync
    ↓
cursor = 100

Next sync:
since = 100

Server:
changes 101–125
new_cursor = 125
```

Cursor semantics must be stable and documented.

---

# 38. Cursor Invalidity

A cursor may become invalid because of:

- retention,
- data compaction,
- migration,
- server reset.

Fallback:

```text
CURSOR INVALID
    ↓
FULL AUTHORIZED RECONCILIATION
```

Do not silently continue from an invalid cursor.

---

# 39. Pull Scope

Never download all user data by default.

Pull should be:

```text
authenticated
authorized
bounded
incremental
```

Potential scopes:

```text
today
recently changed
active goals
active roadmaps
pending tasks
schedule window
```

---

# 40. Initial Sync

First login/device setup:

```text
Authenticate
   ↓
Fetch essential state
   ↓
Persist local cache
   ↓
Initialize sync cursor
   ↓
Register device state where required
   ↓
Ready for offline mode
```

Large historical datasets should be loaded progressively.

---

# 41. Reconnection Flow

```mermaid
flowchart TB

    OFF["OFFLINE"]
    CONNECT["Connectivity Detected"]
    HEALTH["Backend Reachability Check"]
    PULL["Pull Remote Changes"]
    APPLY["Apply Remote State"]
    PUSH["Push Local Mutations"]
    CONFLICT["Conflict Resolution"]
    REFRESH["Final Reconciliation"]
    SYNCED["SYNCED"]
    ERROR["SYNC ERROR"]

    OFF --> CONNECT
    CONNECT --> HEALTH
    HEALTH --> PULL
    HEALTH --> ERROR
    PULL --> APPLY
    APPLY --> PUSH
    PUSH --> CONFLICT
    CONFLICT --> REFRESH
    REFRESH --> SYNCED
    PUSH --> ERROR
    REFRESH --> ERROR
    ERROR --> CONNECT
```

---

# 42. Multi-Device Synchronization

Example:

```text
Phone A
   |
   v
Server
   ^
   |
Laptop / Phone B
```

The server coordinates state.

Device A must not communicate directly with Device B.

---

# 43. Multi-Device Conflict

Example:

```text
Phone:
Task priority = HIGH

Tablet:
Task priority = LOW
```

Both read version 10.

Phone writes version 11.

Tablet writes with expected version 10.

Result:

```text
TABLET → CONFLICT
```

The server remains authoritative.

---

# 44. User Conflict UI

Where user input is required, show:

```text
Your version
Server version
Relevant field
Reason for conflict
Available actions
```

Example:

```text
Priority changed elsewhere.

Your choice: LOW
Current value: HIGH

[Keep Current] [Use My Change]
```

Do not overwhelm users with raw database internals.

---

# 45. Conflict Resolution API

Conceptual response:

```text
409 Conflict
```

with structured information:

```text
{
  "error": {
    "code": "CONFLICT",
    "resource": "task",
    "resource_id": "...",
    "server_version": 11,
    "client_version": 10,
    "conflict_fields": ["priority"]
  }
}
```

The exact API envelope follows `API_SPECIFICATION.md`.

---

# 46. Server-Authoritative Reconciliation

After conflict:

```text
Client local state
       ↓
Conflict response
       ↓
Fetch current server state
       ↓
Display/merge according to policy
       ↓
Optional user action
       ↓
Submit new mutation using current version
```

Never continue writing against the stale version.

---

# 47. Delete Conflicts

If server deletes a record while client edits it:

```text
Client:
UPDATE task

Server:
task deleted
```

Possible result:

```text
RESOURCE_GONE / CONFLICT
```

The client should not recreate the record automatically unless the user explicitly requests restoration and the domain supports it.

---

# 48. Create Conflicts

Client-side temporary IDs may be used for offline-created records.

Conceptually:

```text
client_id = local UUID
server_id = assigned persistent UUID
```

After synchronization:

```text
local ID
   ↓
server ID mapping
   ↓
rewrite local references
```

Do not use fragile array indexes or timestamps as identity.

---

# 49. Temporary IDs

Temporary IDs must:

- be globally collision-resistant,
- be clearly distinguishable from server identifiers where needed,
- not become permanent accidentally,
- support reference remapping.

All dependent local mutations must update after server ID assignment.

---

# 50. Offline Create + Offline Update

Example:

```text
M1 CREATE task temp-123
M2 UPDATE task temp-123
M3 COMPLETE task temp-123
```

Sync engine must preserve dependency ordering.

```text
M1 → server ID 456
M2 → task 456
M3 → task 456
```

---

# 51. Offline Delete

Deletion requires special care.

A queued delete must reference the correct version where appropriate.

Example:

```text
DELETE task version 8
```

If server is already version 9:

```text
CONFLICT / NOT FOUND / ALREADY DELETED
```

The resolution policy must be explicit.

---

# 52. Soft Delete

If the backend uses soft deletion:

```text
deleted_at
```

may support synchronization and conflict detection.

However, soft deletion must not become a permanent substitute for actual data lifecycle/deletion requirements.

---

# 53. Local Storage Security

Cached application data may contain private information.

The client should:

- use secure storage mechanisms where sensitive values require them,
- avoid plaintext secrets,
- avoid storing access tokens in ordinary cache,
- encrypt sensitive local databases where appropriate,
- clear user data on logout/account removal as required,
- avoid leaking cached content through logs.

---

# 54. Authentication and Offline Mode

Authentication identity remains Supabase Auth.

Offline mode must not allow:

```text
Unauthenticated user
    ↓
Access previous user's private cache
```

On logout:

```text
Session cleared
   ↓
User-scoped local data protected/removed
   ↓
Pending mutations handled according to policy
```

---

# 55. Session Expiration Offline

If a session expires while offline:

```text
Cached read-only data
    → may remain locally available according to policy

Server mutation
    → waits for re-authentication

Sensitive operation
    → online/authenticated
```

Do not bypass authentication because a mutation was created offline.

---

# 56. Offline Security Boundary

```mermaid
flowchart LR

    LOCAL["Local Device"]
    CACHE["Encrypted/Protected Cache"]
    QUEUE["Pending Mutation Queue"]
    AUTH["Authentication"]
    API["FastAPI"]
    AUTHZ["Authorization"]
    DOMAIN["Domain Rules"]
    DB["PostgreSQL"]

    LOCAL --> CACHE
    LOCAL --> QUEUE
    QUEUE --> AUTH
    AUTH --> API
    API --> AUTHZ
    AUTHZ --> DOMAIN
    DOMAIN --> DB
```

The client never gets authority merely because it has offline data.

---

# 57. Schedule and Offline Cache

Cached schedules should show freshness.

Example:

```text
Today's schedule
Last synced: 08:42
```

If a major server-side schedule change occurs after the last sync, the client must reconcile when connected.

---

# 58. Notifications and Offline Sync

Local reminders may continue offline if previously scheduled.

When synchronized:

```text
Server schedule
    ↓
Compare local reminders
    ↓
Cancel stale reminders
    ↓
Schedule current reminders
```

Notification architecture remains subordinate to authoritative schedule state.

---

# 59. Analytics and Offline Activity

Offline activity may be recorded locally.

Example:

```text
Study session
    ↓
Local activity event
    ↓
Pending queue
    ↓
Server
    ↓
Analytics
```

Do not calculate permanent server analytics solely from unsynced local data.

---

# 60. Offline Progress

Progress can be optimistically displayed locally.

But after synchronization:

```text
Local progress
     ↓
Server validation
     ↓
Authoritative progress
     ↓
Reconcile
```

If the server rejects the mutation, the UI must update accordingly.

---

# 61. Sync and Background Jobs

The client may initiate synchronization when:

- app opens,
- connectivity returns,
- user manually refreshes,
- background execution is permitted,
- periodic OS scheduling allows.

The server's background jobs remain separate from the Flutter sync engine.

---

# 62. Server Jobs During Offline Period

The server may continue to process:

- schedule jobs,
- AI jobs,
- integration syncs,
- notifications,
- analytics.

When the client reconnects:

```text
Client pulls current authoritative state
```

It should not attempt to reconstruct server-side changes from local assumptions.

---

# 63. Sync Ordering Around Scheduler

If the user was offline and the server recalculated a schedule:

```text
Offline local schedule
       ↓
Reconnect
       ↓
Pull current schedule
       ↓
Detect newer schedule version
       ↓
Discard/reconcile stale local schedule
```

The client must not push a stale schedule as if it were authoritative.

---

# 64. Data Merge Rules

General strategy:

```text
Authoritative server state
        +
Safe local changes
        ↓
Domain-aware reconciliation
```

Not:

```text
Local state always wins
```

and not:

```text
Server state always wins
```

for every operation.

The correct policy depends on semantics.

---

# 65. Conflict Policy Matrix

| Data | Default Policy |
|---|---|
| Activity events | Append/idempotent |
| Audit records | Append/authoritative server |
| Task completion | Domain/version validation |
| Task title | Version conflict |
| Task priority | Version conflict |
| Goal metadata | Version conflict |
| Roadmap structure | Version conflict |
| Schedule | Server/scheduler authoritative |
| Preferences | Version conflict / explicit user control |
| Notifications | Server authoritative |
| Analytics | Rebuild from evidence |
| AI proposal | Stale proposal invalidation |
| Integration state | Provider-aware reconciliation |

---

# 66. AI Proposal Synchronization

AI proposals can become stale.

Example:

```text
AI proposal generated against schedule version 20
Server now at version 22
```

The proposal must be marked stale or regenerated.

```text
PROPOSAL
  ↓
CHECK CONTEXT VERSION
  ↓
CURRENT?
  ├── YES → continue
  └── NO  → stale / regenerate
```

AI must never apply an outdated proposal to newer state.

---

# 67. Voice/Timetable Offline Boundary

Large AI/Vision operations should remain online unless an explicitly supported on-device model exists.

Offline UI may allow:

```text
Capture file
Queue upload
```

but actual extraction should occur after connectivity returns.

---

# 68. File Upload Synchronization

For offline file capture:

```text
File selected/captured
      ↓
Local temporary storage
      ↓
Pending upload
      ↓
Connectivity
      ↓
Secure upload
      ↓
Server file object
      ↓
Processing job
```

Sensitive files must follow the file-security architecture.

---

# 69. Sync Error Categories

Errors should be classified:

```text
NETWORK
AUTHENTICATION
AUTHORIZATION
VALIDATION
CONFLICT
RATE_LIMIT
SERVER
PERMANENT
UNKNOWN
```

Each category requires different handling.

---

# 70. Error Handling

### Network

```text
retry later
```

### Authentication

```text
reauthenticate
```

### Authorization

```text
do not retry blindly
```

### Validation

```text
mark mutation failed
show actionable error
```

### Conflict

```text
reconcile
```

### Rate limit

```text
backoff
```

### Server error

```text
bounded retry
```

### Permanent

```text
stop
surface state
```

---

# 71. Sync Status

The app should expose an overall state:

```text
ALL_SYNCED
PENDING
SYNCING
PARTIAL
CONFLICTS
ERROR
OFFLINE
```

Per-mutation status may remain available for debugging/support.

---

# 72. Sync Observability

Track:

```text
sync duration
mutations uploaded
mutations failed
conflicts
retries
pull size
push size
queue depth
stale cache rate
last successful sync
```

Do not log sensitive mutation payloads.

---

# 73. Performance

Protect both device and server.

Client:

- bounded cache,
- pagination,
- compressed payloads where appropriate,
- batch requests,
- incremental sync,
- avoid unnecessary full refreshes.

Server:

- indexed change queries,
- bounded cursors,
- efficient upserts,
- idempotency checks,
- transaction boundaries,
- rate limits.

---

# 74. Large Dataset Synchronization

Do not synchronize entire historical data on every reconnect.

Use:

```text
cursor
time window
resource scope
pagination
```

Historical data can be fetched explicitly.

---

# 75. Queue Backpressure

If a device accumulates many mutations:

```text
Queue grows
    ↓
Batch compatible operations
    ↓
Bound concurrency
    ↓
Prioritize dependencies
    ↓
Retry with backoff
```

Do not create hundreds of simultaneous requests.

---

# 76. Priority

Potential mutation priorities:

```text
HIGH
MEDIUM
LOW
```

But priority must not break dependency ordering.

Example:

```text
CREATE task
```

must execute before:

```text
COMPLETE task
```

regardless of priority.

---

# 77. Sync Cancellation

The user may close the app during synchronization.

The sync engine should persist enough state to resume safely.

Do not assume:

```text
process killed
    =
all mutations lost
```

The queue should survive application restarts where offline persistence is supported.

---

# 78. App Crash Recovery

After restart:

```text
Load pending queue
    ↓
Validate local mutation states
    ↓
Resume eligible mutations
    ↓
Recover stale "syncing" records
```

A mutation stuck in `SYNCING` must not remain permanently blocked.

---

# 79. Database Migration

Local schema migrations must be handled carefully.

Example:

```text
App version 1
    ↓
Local schema v1

App update
    ↓
Local schema migration v2
```

If migration fails:

- preserve user data where possible,
- avoid silent deletion,
- report recoverable state,
- support safe cache rebuild where appropriate.

---

# 80. Cache Rebuild

The local cache should be rebuildable from server state.

This is a critical invariant:

```text
LOCAL CACHE CAN BE DELETED
        ↓
FULL AUTHORIZED SYNC
        ↓
CACHE RECONSTRUCTED
```

Therefore the cache must not contain the only copy of important product state.

Pending unsynced mutations are the exception and require durable local queue handling.

---

# 81. Disaster Scenario

If local cache is corrupted:

```text
Clear cache
    ↓
Authenticate
    ↓
Full/initial sync
    ↓
Rebuild cache
```

If pending mutations were not synchronized, they must be preserved or clearly surfaced according to local storage durability policy.

---

# 82. Server Disaster Recovery

Offline sync does not replace backend disaster recovery.

The server must use:

- PostgreSQL backups,
- migration discipline,
- recovery procedures,
- observability,
- rollback.

After server recovery, clients perform normal reconciliation.

---

# 83. Testing Strategy

## Unit

Test:

- mutation queue,
- dependency ordering,
- conflict classification,
- merge rules,
- cursor handling,
- retry policy,
- freshness rules.

## Integration

Test:

- API synchronization,
- optimistic concurrency,
- idempotency,
- local cache updates,
- pull/push behavior.

## E2E

Test:

```text
Online
→ mutate
→ offline
→ mutate
→ reconnect
→ sync
→ conflict
→ resolve
→ final state
```

---

# 84. Multi-Device E2E

Test:

```text
Device A reads version 10
Device B reads version 10

Device A updates
→ version 11

Device B updates
→ conflict

Device B resolves
→ version 12
```

Verify no silent lost update.

---

# 85. Offline Scheduler E2E

Test:

```text
Cache schedule v10
Offline
Server generates v11
Reconnect
Client receives v11
Stale local schedule rejected
UI reconciled
```

---

# 86. Offline Notification E2E

Test:

```text
Schedule cached
Reminder scheduled locally
Server changes schedule
Device reconnects
Old reminder cancelled
New reminder scheduled
```

---

# 87. Security Tests

Test:

- cache isolation between accounts,
- logout cleanup,
- unauthorized mutation replay,
- forged mutation IDs,
- forged entity IDs,
- stale version bypass,
- replayed idempotency keys,
- malicious payloads,
- unauthorized conflict resolution.

---

# 88. Performance Tests

Measure:

```text
initial sync time
incremental sync time
100 mutations
1,000 mutations
large pull
large cache
conflict-heavy synchronization
```

Measure both:

```text
device performance
server performance
```

---

# 89. Property-Based / Invariant Testing

Useful invariants:

```text
No mutation executes twice logically.
No stale version overwrites newer version.
No unauthorized data enters cache.
Dependency order is preserved.
Server state remains authoritative.
Queue recovery does not lose pending mutations.
```

---

# 90. Agent Implementation Rules

An implementation agent must:

1. Inspect existing Flutter storage before adding a cache.
2. Inspect API contracts before implementing sync.
3. Inspect A10 before changing persistence.
4. Inspect A07 for request/data-flow rules.
5. Inspect A12 for workflow semantics.
6. Never assume last-write-wins is acceptable.
7. Use idempotency for queued mutations.
8. Preserve dependency ordering.
9. Keep local cache user-scoped.
10. Never store secrets in ordinary cache.
11. Never let offline state bypass backend authorization.
12. Never make the client an authoritative scheduler.
13. Never silently discard conflicts.
14. Make stale schedule versions explicit.
15. Test application restart recovery.
16. Test multi-device conflicts.
17. Test logout/cache isolation.
18. Keep synchronization logic centralized.
19. Avoid duplicate API calls.
20. Update `context.md` after the module gate.

---

# 91. Anti-Patterns

Never implement:

```text
LOCAL STATE ALWAYS WINS
```

```text
SERVER STATE ALWAYS WINS FOR EVERY OPERATION
```

```text
LAST WRITE WINS EVERYWHERE
```

```text
CLIENT GENERATES AUTHORITATIVE SCHEDULE OFFLINE
```

```text
CLIENT BYPASSES AUTHORIZATION OFFLINE
```

```text
UNBOUNDED SYNC LOOP
```

```text
FULL DATABASE DOWNLOAD ON EVERY RECONNECT
```

```text
MUTATION WITHOUT IDEMPOTENCY
```

```text
STALE SCHEDULE OVERWRITES NEW SCHEDULE
```

```text
SENSITIVE CACHE DATA IN PLAINTEXT
```

```text
FAILED MUTATIONS SILENTLY DELETED
```

---

# 92. Core Sync Architecture

```mermaid
flowchart TB

    USER["User"]
    APP["Flutter Application"]

    CACHE["Local Read Cache"]
    QUEUE["Local Mutation Queue"]
    SYNC["Sync Engine"]

    API["FastAPI"]
    AUTH["Authentication"]
    AUTHZ["Authorization"]
    DOMAIN["Domain / Application Services"]
    DB["PostgreSQL"]

    CONFLICT["Conflict Resolver"]

    USER --> APP
    APP --> CACHE
    APP --> QUEUE
    APP --> SYNC

    SYNC --> API
    API --> AUTH
    AUTH --> AUTHZ
    AUTHZ --> DOMAIN
    DOMAIN --> DB

    API --> CONFLICT
    CONFLICT --> SYNC

    API --> SYNC
    SYNC --> CACHE
    SYNC --> QUEUE
```

---

# 93. Push/Pull Architecture

```mermaid
flowchart LR

    CLIENT["Flutter"]

    PULL["Pull Changes"]
    APPLY["Apply Remote"]
    PUSH["Push Mutations"]
    CHECK["Version / Conflict Check"]
    DB["PostgreSQL"]

    CLIENT --> PULL
    PULL --> DB
    DB --> APPLY
    APPLY --> CLIENT

    CLIENT --> PUSH
    PUSH --> CHECK
    CHECK --> DB
    DB --> CLIENT
```

---

# 94. Conflict Resolution Flow

```mermaid
flowchart TB

    LOCAL["Local Mutation"]
    SEND["Send With Expected Version"]
    SERVER["Server"]
    CHECK{"Version Current?"}
    APPLY["Apply Mutation"]
    CONFLICT["Conflict Response"]
    FETCH["Fetch Current State"]
    MERGE{"Safe Automatic Merge?"}
    AUTO["Apply Safe Merge"]
    USER["User Resolution"]
    FINAL["Submit New Version"]
    CACHE["Reconcile Local Cache"]

    LOCAL --> SEND
    SEND --> SERVER
    SERVER --> CHECK

    CHECK -->|Yes| APPLY
    APPLY --> CACHE

    CHECK -->|No| CONFLICT
    CONFLICT --> FETCH
    FETCH --> MERGE

    MERGE -->|Yes| AUTO
    AUTO --> FINAL

    MERGE -->|No| USER
    USER --> FINAL

    FINAL --> SERVER
```

---

# 95. Offline Mutation Lifecycle

```mermaid
flowchart LR

    ACTION["User Action"]
    OPT["Optimistic Local Update"]
    QUEUE["Queue Mutation"]
    OFF["Offline"]
    ONLINE["Connectivity"]
    SEND["Send"]
    RESULT{"Result"}
    DONE["Synced"]
    RETRY["Retry"]
    CONFLICT["Conflict"]
    FAILED["Failed"]

    ACTION --> OPT
    OPT --> QUEUE
    QUEUE --> OFF
    OFF --> ONLINE
    ONLINE --> SEND
    SEND --> RESULT

    RESULT -->|Success| DONE
    RESULT -->|Transient| RETRY
    RETRY --> SEND
    RESULT -->|Conflict| CONFLICT
    RESULT -->|Permanent| FAILED
```

---

# 96. Cache Reconciliation

```mermaid
sequenceDiagram
    participant Server as PostgreSQL/API
    participant Sync as Sync Engine
    participant Cache as Local Cache
    participant UI as Flutter UI

    Server->>Sync: Current authoritative state
    Sync->>Cache: Compare versions
    Cache-->>Sync: Local state

    alt Server newer
        Sync->>Cache: Replace/reconcile
    else Local pending mutation
        Sync->>Sync: Resolve pending mutation
    else Same version
        Sync->>Cache: No change
    end

    Sync->>UI: Updated synchronized state
```

---

# 97. Sync State Machine

```mermaid
stateDiagram-v2
    [*] --> IDLE

    IDLE --> OFFLINE
    IDLE --> SYNCING

    OFFLINE --> CONNECTING
    CONNECTING --> SYNCING
    CONNECTING --> OFFLINE

    SYNCING --> SYNCED
    SYNCING --> PARTIAL
    SYNCING --> CONFLICTS
    SYNCING --> ERROR

    PARTIAL --> SYNCING
    CONFLICTS --> SYNCING
    ERROR --> SYNCING
    ERROR --> OFFLINE

    SYNCED --> IDLE
    OFFLINE --> IDLE
```

---

# 98. Data Ownership

```mermaid
flowchart TB

    SERVER["PostgreSQL\nAuthoritative State"]

    TASK["Task Module"]
    GOAL["Goal Module"]
    ROADMAP["Roadmap Module"]
    SCHED["Scheduler"]
    ACTIVITY["Activity"]

    SERVER --> TASK
    SERVER --> GOAL
    SERVER --> ROADMAP
    SERVER --> SCHED
    SERVER --> ACTIVITY

    CLIENT["Flutter"]

    TASK --> CLIENT
    GOAL --> CLIENT
    ROADMAP --> CLIENT
    SCHED --> CLIENT
    ACTIVITY --> CLIENT

    CLIENT -->|"temporary cache"| LOCAL["Local Cache"]
    CLIENT -->|"pending mutations"| QUEUE["Local Queue"]
```

---

# 99. Frozen Architectural Invariants

The following rules are mandatory unless this document is intentionally revised.

1. PostgreSQL remains the authoritative persistent source of truth.
2. Flutter local cache is not authoritative server state.
3. Pending local mutations are temporary synchronization state.
4. Offline mode must not bypass backend authorization.
5. Offline mode must not bypass domain validation.
6. Offline mode must not become an independent scheduler.
7. Server schedule state remains authoritative.
8. Cached schedule state must be treated as potentially stale.
9. Mutable records require concurrency/version protection.
10. Lost updates must be prevented.
11. Generic last-write-wins is not the universal conflict policy.
12. Conflict policy must be domain-aware.
13. Activity evidence should prefer append semantics where practical.
14. Mutable business state requires version-aware updates.
15. Every queued mutation must be idempotent.
16. Mutation dependencies must be preserved.
17. Create-before-update dependencies must be respected.
18. Temporary IDs must be collision-resistant.
19. Server ID remapping must update dependent local references.
20. Failed mutations must not disappear silently.
21. Permanent failures must be surfaced.
22. Transient failures may retry with bounded backoff.
23. Infinite retries are prohibited.
24. Duplicate mutation delivery must not duplicate logical state changes.
25. Pull synchronization must be incremental where practical.
26. Full synchronization must remain available as a recovery mechanism.
27. Sync cursors must be validated.
28. Invalid cursors require safe reconciliation.
29. Synchronization must be authenticated.
30. Synchronization must be authorized.
31. All synchronized data must be user-scoped.
32. Local caches must be isolated between users.
33. Sensitive local data must receive appropriate protection.
34. Authentication tokens must not be stored in ordinary application cache.
35. Logout must protect or remove user-scoped cached data according to policy.
36. Session expiration must not be bypassed for offline mutations.
37. Optimistic UI must reconcile with authoritative server results.
38. UI must distinguish pending, synced, offline, conflict, and failed states.
39. Network connectivity does not guarantee backend availability.
40. Reconnection must trigger safe reconciliation.
41. Server-side jobs continue independently of client connectivity.
42. Client reconnection must pull current server state.
43. Stale schedule versions must not overwrite newer schedule versions.
44. AI proposals must be invalidated when their source context becomes stale.
45. Local reminders must reconcile with current server schedule.
46. Offline activity must synchronize before becoming server analytics evidence.
47. Analytics must not treat unsynced local activity as authoritative.
48. Background synchronization must tolerate app termination.
49. Sync state must survive restart where supported.
50. Stale "syncing" mutations must be recoverable.
51. Queue ordering must be dependency-aware.
52. Independent mutations may be parallelized where safe.
53. Batch synchronization must preserve per-mutation results.
54. Batch synchronization must not bypass domain validation.
55. Conflict responses must be structured.
56. User-facing conflict resolution must hide unnecessary implementation details.
57. Automatic merges are allowed only where semantics are safe.
58. Ambiguous conflicts require explicit resolution or documented deterministic policy.
59. Delete/update conflicts must be handled explicitly.
60. Cache data must be rebuildable from authoritative server state.
61. Pending unsynced mutations require separate durability from read cache.
62. Local schema migrations must preserve data where possible.
63. Cache corruption must have a safe rebuild path.
64. Analytics and notifications remain downstream of authoritative synchronization.
65. Sync failures must not corrupt authoritative product state.
66. Synchronization must be observable.
67. Sync metrics must not expose sensitive payloads.
68. Expensive synchronization must be bounded.
69. N+1 synchronization requests are prohibited.
70. Full historical synchronization on every reconnect is prohibited.
71. Security-sensitive operations remain online-required unless explicitly designed otherwise.
72. Provider OAuth operations remain online-required.
73. External integration synchronization remains server-controlled.
74. Offline mode must not directly mutate external providers.
75. File uploads must follow the file-security architecture.
76. Offline captured files must remain protected until upload.
77. Conflict resolution must preserve user intent where safe.
78. Explicit current user choices take precedence over weak inferred preferences.
79. Every synchronization bug must receive a regression test.
80. Architecture changes must be reconciled with API, database, workflow, security, and code-guideline documents.

---

# 100. Definition of Done

The offline and synchronization architecture is implementation-ready only when:

- offline capabilities are explicitly defined,
- local cache ownership is explicit,
- pending mutation ownership is explicit,
- sync lifecycle is implemented,
- optimistic concurrency is enforced,
- idempotency is implemented,
- mutation dependency ordering is tested,
- pull cursors are implemented or explicitly deferred,
- full reconciliation is available,
- conflicts are domain-aware,
- user conflict UI exists where required,
- stale schedules are protected,
- AI proposals detect stale context,
- local notifications reconcile,
- offline activity synchronizes safely,
- cache is user-scoped,
- sensitive cache data is protected,
- logout/session expiration behavior is tested,
- app restart recovery is tested,
- multi-device synchronization is tested,
- cache rebuild is tested,
- performance is measured,
- security tests pass,
- integration tests pass,
- E2E offline/online tests pass,
- `context.md` is updated,
- recurring synchronization failures are recorded in `repeated bugs.md`,
- feature branch is committed and pushed,
- feature reaches `test`,
- full integration tests pass,
- staging/manual review passes,
- only then is the feature eligible for `main`.

---

# 101. Final Architecture Principle

The synchronization system follows:

```text
USER ACTION
    ↓
LOCAL UX
    ↓
PERSIST PENDING MUTATION
    ↓
WAIT / RETRY
    ↓
SERVER VALIDATION
    ↓
VERSION CHECK
    ↓
DOMAIN RULES
    ↓
AUTHORITATIVE STATE
    ↓
RECONCILE LOCAL CACHE
    ↓
CONFIRM TO USER
```

The fundamental separation is:

```text
LOCAL CACHE
    → FAST + TEMPORARY

LOCAL QUEUE
    → UNSYNCED INTENT

BACKEND
    → AUTHORITY

DOMAIN
    → CORRECTNESS

VERSIONING
    → CONCURRENCY SAFETY

CONFLICT RESOLVER
    → SAFE RECONCILIATION

USER
    → FINAL CONTROL WHEN MEANING IS AMBIGUOUS
```

Therefore:

> **Offline mode preserves continuity without creating a second source of truth; synchronization restores authoritative state through authenticated, version-aware, idempotent, domain-aware reconciliation.**
