# A16 — Notification & Communication Architecture

## 1. Purpose

This document defines the notification and communication architecture for the Adaptive Personal Planning System.

It establishes how the system:

- creates notification intent,
- determines whether a user should be notified,
- applies notification preferences and quiet hours,
- persists notification state,
- schedules delivery asynchronously,
- delivers through FCM push or Flutter local notifications,
- handles multiple devices,
- prevents duplicate/spam notifications,
- retries provider failures safely,
- supports deep links,
- records delivery lifecycle,
- protects sensitive information,
- remains observable and testable.

The notification system is a communication subsystem, not a source of business truth.

---

## 2. Architectural Position

The notification architecture sits between business/application events and delivery providers.

```text
BUSINESS / APPLICATION EVENT
            |
            v
   NotificationService
            |
            +--> Preference / Quiet-Hours Rules
            |
            +--> Deduplication / Frequency Rules
            |
            v
   Persist Notification Intent
            |
            v
       Job Dispatcher
            |
            v
        Job Queue
            |
            v
          Worker
            |
            v
 NotificationDeliveryService
            |
            +--> FCM Adapter
            |
            +--> Flutter Local Notification Path
            |
            +--> Future Provider Adapters
            |
            v
       Delivery Result
            |
            v
      Notification State
            |
            v
       Flutter UI / UX
```

The core boundary is:

```text
APPLICATION EVENT
    ↓
NOTIFICATION INTENT
    ↓
USER PREFERENCE VALIDATION
    ↓
PERSIST
    ↓
ASYNC DELIVERY
    ↓
PROVIDER RESULT
    ↓
LIFECYCLE UPDATE
    ↓
USER EXPERIENCE
```

---

## 3. Source-of-Truth Rules

The following ownership rules are frozen:

| Concern | Authority |
|---|---|
| Product state | PostgreSQL |
| Notification state | PostgreSQL |
| Notification eligibility | Application/domain rules |
| User notification preferences | User-owned application state |
| Schedule decisions | Scheduler |
| Business meaning | Owning domain module |
| Delivery mechanism | FCM / Flutter local notification system |
| AI suggestions | AI subsystem |
| Automation | n8n |
| Temporary queue delivery | Queue infrastructure |
| Notification UI | Flutter |
| Authentication identity | Supabase Auth |

FCM is **not** the notification source of truth.

A push notification being sent does not mean the underlying business action happened.

---

# 4. Notification Responsibilities

## 4.1 NotificationService

`NotificationService` owns notification state and business-level notification decisions.

Responsibilities:

- create notification intent,
- classify notification,
- validate user preferences,
- apply quiet hours,
- apply deduplication rules,
- apply frequency limits,
- calculate delivery eligibility,
- persist notification state,
- cancel obsolete notifications,
- mark notification lifecycle state,
- expose notification history,
- coordinate delivery jobs.

It must not contain provider-specific FCM SDK logic.

---

## 4.2 NotificationDeliveryService

The delivery service handles provider delivery orchestration.

Responsibilities:

- resolve eligible delivery endpoints,
- construct provider-neutral delivery payloads,
- invoke provider adapters,
- handle provider responses,
- classify retryable/non-retryable failures,
- update notification lifecycle state,
- record delivery metadata,
- enforce delivery idempotency.

It does not decide whether the underlying business event is valid.

---

## 4.3 FCM Adapter

The FCM adapter is the provider boundary for remote push delivery.

```text
NotificationDeliveryService
        |
        v
    FCM Adapter
        |
        v
       FCM
```

The FCM SDK/API must never leak into domain objects.

---

## 4.4 Flutter Local Notification Path

Local notifications are useful when:

- the reminder can be scheduled on-device,
- network connectivity is unavailable,
- a locally scheduled reminder is appropriate,
- immediate local UX is required.

Local notification scheduling must not silently create authoritative business state.

The server remains authoritative for product state.

---

# 5. Notification Categories

Notifications should be categorized so preferences and policies can be applied consistently.

Examples:

| Category | Example |
|---|---|
| TASK_REMINDER | Upcoming task |
| TASK_DUE | Task deadline approaching |
| TASK_MISSED | Task was missed |
| SCHEDULE_CHANGED | Schedule was recalculated |
| RESCHEDULE_REQUIRED | User action may be required |
| AI_PROPOSAL_READY | AI-generated proposal awaits review |
| WEEKLY_REVIEW | Weekly review reminder |
| GOAL_PROGRESS | Meaningful goal progress |
| INTEGRATION | Integration needs attention |
| SECURITY | Security-sensitive account event |
| SYSTEM | System/job result |
| JOB_RESULT | Long-running operation completed |

The exact category list may evolve, but categories must remain explicit rather than relying on arbitrary message strings.

---

# 6. Notification Intent vs Delivery

A notification has two distinct concepts:

### Notification intent

The application decides:

> "The user should be informed about X."

### Delivery

A provider attempts:

> "Deliver notification X through channel Y."

These must not be conflated.

```text
Business Event
      |
      v
Notification Intent
      |
      | persisted
      v
Delivery Job
      |
      v
Provider
      |
      v
Delivery Result
```

A provider failure must not erase the notification intent.

---

# 7. Notification Lifecycle

A notification should have an explicit lifecycle.

```mermaid
stateDiagram-v2
    [*] --> CREATED

    CREATED --> SUPPRESSED
    CREATED --> QUEUED
    CREATED --> CANCELLED

    QUEUED --> SENDING
    QUEUED --> CANCELLED
    QUEUED --> EXPIRED

    SENDING --> SENT
    SENDING --> RETRYING
    SENDING --> FAILED

    RETRYING --> SENDING
    RETRYING --> FAILED
    RETRYING --> CANCELLED

    SENT --> DELIVERED
    SENT --> FAILED

    DELIVERED --> READ
    DELIVERED --> EXPIRED

    READ --> [*]
    SUPPRESSED --> [*]
    CANCELLED --> [*]
    FAILED --> [*]
    EXPIRED --> [*]
```

Important distinction:

```text
SENT ≠ DELIVERED ≠ READ
```

Provider capabilities determine which states can actually be observed.

The system must not claim delivery or reading when the provider does not provide reliable evidence.

---

# 8. Notification Creation Flow

```mermaid
sequenceDiagram
    participant Domain as Owning Module
    participant NS as NotificationService
    participant Pref as Preference Rules
    participant DB as PostgreSQL
    participant Jobs as Job Dispatcher
    participant Queue as Queue

    Domain->>NS: Notification-worthy event
    NS->>Pref: Check category/preferences/quiet hours
    Pref-->>NS: Eligibility decision

    alt Suppressed
        NS->>DB: Persist suppressed notification
        DB-->>NS: Saved
    else Eligible
        NS->>DB: Persist notification intent
        DB-->>NS: Notification ID
        NS->>Jobs: Enqueue delivery job
        Jobs->>Queue: Publish notification job
    end

    NS-->>Domain: Notification result
```

The business event remains owned by the originating module.

---

# 9. Delivery Flow

```mermaid
sequenceDiagram
    participant Queue as Queue
    participant Worker as Worker
    participant Delivery as NotificationDeliveryService
    participant DB as PostgreSQL
    participant FCM as FCM Adapter
    participant Provider as FCM
    participant Device as User Device

    Queue->>Worker: Notification job
    Worker->>DB: Claim notification/job
    DB-->>Worker: Claimed

    Worker->>Delivery: Deliver notification
    Delivery->>DB: Load notification + delivery context
    Delivery->>FCM: Send provider-neutral payload
    FCM->>Provider: Provider request

    alt Provider accepts
        Provider-->>FCM: Accepted
        FCM-->>Delivery: Provider result
        Delivery->>DB: Mark SENT
    else Retryable failure
        Provider-->>FCM: Temporary failure
        FCM-->>Delivery: Retryable error
        Delivery->>DB: Mark RETRYING
        Worker->>Queue: Retry with backoff
    else Permanent failure
        Provider-->>FCM: Permanent failure
        FCM-->>Delivery: Permanent error
        Delivery->>DB: Mark FAILED
    end

    Provider-->>Device: Push notification
```

---

# 10. Notification Triggers

Notifications may originate from:

- task deadlines,
- upcoming scheduled blocks,
- missed tasks,
- partial task completion,
- dynamic rescheduling,
- schedule conflicts,
- schedule recalculation,
- weekly target events,
- weekly review timing,
- AI proposal completion,
- timetable import completion,
- roadmap extraction completion,
- integration authentication expiration,
- synchronization failures requiring user attention,
- long-running job completion,
- security/account events.

The originating module owns the business meaning.

The Notification module owns communication.

---

# 11. Event-to-Notification Boundary

A module should not directly invoke FCM.

Incorrect:

```text
TaskService → FCM SDK
```

Correct:

```text
TaskService
    ↓
Business Event / Notification Request
    ↓
NotificationService
    ↓
Notification State
    ↓
Async Delivery
    ↓
FCM Adapter
```

This keeps notification delivery replaceable and testable.

---

# 12. Notification Preferences

Users should be able to control notification behavior.

Preferences may include:

- category enabled/disabled,
- reminder timing,
- quiet hours,
- timezone,
- batching preference,
- frequency limits,
- push enabled/disabled,
- local reminder enabled/disabled,
- weekly review preference.

Security-sensitive notifications may have stronger defaults and may not be suppressible in the same way as ordinary productivity notifications.

Preference evaluation must happen server-side for server-originated notifications.

The client may additionally suppress local presentation, but this must not corrupt authoritative notification state.

---

# 13. Quiet Hours

Quiet hours are a presentation/delivery policy.

Example:

```text
User timezone: Asia/Karachi

Quiet hours:
23:00 → 07:00
```

If a non-urgent reminder is generated during quiet hours, the system may:

```text
CREATE
  ↓
DEFER
  ↓
NEXT ALLOWED DELIVERY WINDOW
```

The system must not interpret quiet hours as permission to violate hard deadlines or silently change schedules.

Notification timing is not schedule authority.

---

# 14. Timezone Rules

Notification timing must be timezone-aware.

Rules:

1. Store timestamps in UTC where appropriate.
2. Preserve the user's configured timezone.
3. Convert notification presentation times to the user's timezone.
4. Handle daylight-saving changes where applicable.
5. Do not use device-local time as the sole source of truth for server scheduling.
6. Recalculate future notification times when timezone preferences change.
7. Avoid duplicate reminders caused by timezone conversion.

Pakistan normally uses `Asia/Karachi`, but the architecture must remain timezone-generic.

---

# 15. Reminder Scheduling

Reminder scheduling follows:

```text
Business Deadline / Schedule
            |
            v
      Reminder Policy
            |
            v
       Notification
            |
            v
     Delivery Schedule
```

The reminder is derived from authoritative schedule/task state.

It must not create an independent competing schedule.

If the underlying task or schedule changes:

```text
OLD REMINDER
     ↓
CANCEL / INVALIDATE
     ↓
NEW REMINDER
```

This prevents stale notifications.

---

# 16. Deduplication

Notification delivery must tolerate duplicate events.

Possible duplicate sources:

- repeated API requests,
- job retries,
- webhook retries,
- worker crashes,
- provider retries,
- synchronization replay,
- repeated schedule recalculation.

Use a deterministic notification identity/idempotency key where practical.

Example:

```text
notification_key =
    user_id
    + notification_category
    + source_entity_id
    + event_version
    + intended_time
```

The exact key depends on notification semantics.

A generic global key must not accidentally collapse legitimate recurring reminders.

---

# 17. Frequency Limits

The system should prevent notification flooding.

Examples:

```text
Maximum task reminders per hour
Maximum repeated failure alerts
Maximum identical notifications in a window
Maximum integration error alerts per provider
```

Frequency limits should be category-aware.

Critical/security notifications may use different policies.

---

# 18. Batching

Related low-priority notifications may be batched.

Example:

```text
Instead of:

3 separate task notifications

Use:

"3 tasks need attention today."
```

Batching must not hide information that the user needs to act safely.

The notification subsystem should support:

```text
individual
batch
summary
```

without changing the underlying business state.

---

# 19. Deep Links

Notifications should open the relevant application context.

Examples:

```text
TASK_REMINDER
    → /tasks/{task_id}

SCHEDULE_CHANGED
    → /schedule/{schedule_version_id}

AI_PROPOSAL_READY
    → /ai/proposals/{proposal_id}

WEEKLY_REVIEW
    → /review/weekly
```

Deep links must be treated as navigation hints, not authorization.

When opened:

```text
Notification
    ↓
Deep Link
    ↓
Authenticated Flutter App
    ↓
Backend Authorization
    ↓
Load Current State
```

The client must not trust an ID merely because it came from a notification payload.

---

# 20. Notification Payload Security

Push payloads must contain the minimum necessary information.

Avoid placing sensitive data directly in push payloads.

Prefer:

```text
{
  "notification_id": "...",
  "type": "TASK_REMINDER",
  "resource_id": "...",
  "deep_link": "..."
}
```

over:

```text
{
  "task_title": "...",
  "private_notes": "...",
  "sensitive_content": "..."
}
```

The application can fetch current authorized content after opening.

This reduces lock-screen exposure and stale-data problems.

---

# 21. Multi-Device Delivery

A user may have:

- Android phone,
- future iOS device,
- tablet,
- other supported clients.

The notification architecture must treat devices as delivery endpoints rather than separate users.

Conceptually:

```text
USER
 |
 +-- DEVICE A
 |
 +-- DEVICE B
 |
 +-- DEVICE C
```

Device registration must:

- authenticate the user,
- validate the token,
- associate it with the authenticated account,
- support revocation,
- handle token rotation,
- avoid exposing tokens to other users,
- remove invalid endpoints.

The exact persistence model for device endpoints must remain reconciled with `DATABASE_ARCHITECTURE` before implementation; no new authoritative table should be introduced silently.

---

# 22. FCM Token Lifecycle

Conceptual flow:

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant API as FastAPI
    participant Auth as Supabase Auth
    participant DB as PostgreSQL

    App->>Auth: Authenticate
    Auth-->>App: Session

    App->>API: Register/update push endpoint
    API->>Auth: Validate session
    Auth-->>API: Authenticated user
    API->>API: Validate endpoint ownership/input
    API->>DB: Store/update endpoint metadata
    DB-->>API: Saved
    API-->>App: Registration success
```

When the provider reports an invalid token:

```text
FCM error
   ↓
Mark endpoint invalid
   ↓
Stop repeated attempts
   ↓
Prompt/re-register when appropriate
```

---

# 23. Local Notification Architecture

Local notifications are client-side delivery mechanisms.

```text
Backend / Flutter State
        |
        v
Reminder Instruction
        |
        v
Flutter Local Notification Scheduler
        |
        v
OS Notification System
```

Local notification state must not become a second authoritative task/schedule database.

When server state changes:

```text
Server update
    ↓
Flutter sync
    ↓
Invalidate old local reminder
    ↓
Schedule new local reminder
```

---

# 24. Offline Behavior

Offline mode may still support local reminders that were previously synchronized.

However:

```text
OFFLINE LOCAL REMINDER
        ≠
AUTHORITATIVE SERVER EVENT
```

After reconnection:

1. synchronize authoritative state,
2. reconcile local reminders,
3. remove stale reminders,
4. schedule current reminders,
5. resolve conflicts according to synchronization rules.

---

# 25. Dynamic Rescheduling Interaction

Dynamic rescheduling can invalidate existing notifications.

Example:

```text
Task missed
    ↓
Dynamic Rescheduler
    ↓
New schedule version
    ↓
Old reminder invalidated
    ↓
New reminder generated
```

The scheduler owns the schedule.

The notification module reacts to the resulting schedule state.

The notification module must never independently move a task to another time.

---

# 26. AI Notification Interaction

AI may generate proposals such as:

```text
"Your roadmap has been updated for review."
```

But AI must not directly send notifications.

Correct:

```text
AI
 ↓
Proposal
 ↓
Application Validation
 ↓
Persist Proposal
 ↓
NotificationService
 ↓
Notification Delivery
```

AI-generated content must be validated and sanitized before notification presentation.

---

# 27. Background Job Integration

Notification delivery is normally asynchronous.

```text
NotificationService
        ↓
Persist
        ↓
Job Dispatcher
        ↓
Queue
        ↓
Worker
        ↓
NotificationDeliveryService
        ↓
Provider
```

The worker must call existing application capabilities.

It must not duplicate notification business logic.

---

# 28. Retry Policy

Retry only transient failures.

### Retryable examples

- provider timeout,
- temporary network failure,
- provider rate limit,
- temporary provider outage.

### Non-retryable examples

- invalid token,
- malformed payload,
- unauthorized provider request,
- permanently invalid resource,
- revoked endpoint.

Use bounded exponential backoff with jitter.

```text
attempt 1
   ↓
short delay
   ↓
attempt 2
   ↓
longer delay
   ↓
attempt 3
   ↓
...
   ↓
terminal failure
```

Do not retry indefinitely.

---

# 29. Exactly-Once vs At-Least-Once

The architecture assumes:

```text
JOB DELIVERY = AT LEAST ONCE
```

Therefore:

```text
HANDLER = IDEMPOTENT
```

Exactly-once delivery must not be assumed merely because a queue or provider appears reliable.

Duplicate prevention should happen through:

- idempotency keys,
- notification lifecycle checks,
- endpoint validation,
- provider-aware identifiers where available.

---

# 30. Cancellation

Notifications become obsolete when their source state changes.

Examples:

```text
Task deleted
Task completed
Schedule regenerated
Deadline changed
User disabled category
Integration issue resolved
AI proposal withdrawn
```

Cancellation flow:

```text
Source state changes
       ↓
Owning module emits state change
       ↓
NotificationService identifies affected notifications
       ↓
Cancel / suppress stale notifications
```

Already-delivered notifications may remain in history but should not cause new delivery.

---

# 31. Expiration

Notifications can have an expiry time.

Examples:

- task reminder after task completion,
- schedule-change prompt after a newer schedule version,
- temporary integration warning after recovery.

When expired:

```text
QUEUED → EXPIRED
```

An expired notification must not be delivered.

---

# 32. Security Notifications

Security-related notifications should be treated separately from ordinary productivity notifications.

Examples:

- new sign-in,
- security setting change,
- integration authorization change,
- suspicious session event,
- account recovery event.

Security notifications should:

- minimize sensitive payload content,
- use secure deep links,
- remain auditable,
- avoid depending solely on client-side state,
- have stronger delivery guarantees where possible.

---

# 33. Notification API Boundary

Representative endpoints:

```text
GET    /api/v1/notifications
GET    /api/v1/notifications/{notification_id}
POST   /api/v1/notifications/{notification_id}/read
POST   /api/v1/notifications/{notification_id}/dismiss
POST   /api/v1/notifications/{notification_id}/cancel
GET    /api/v1/notification-preferences
PATCH  /api/v1/notification-preferences
POST   /api/v1/notifications/device
DELETE /api/v1/notifications/device
```

These endpoints remain subject to the API specification.

Important:

- authenticated user required,
- ownership required,
- input validated,
- pagination applied to history,
- no cross-user access,
- no direct provider access from Flutter.

---

# 34. Authorization

Notification IDs are user-scoped.

A request must follow:

```text
AUTHENTICATE
    ↓
AUTHORIZE
    ↓
VERIFY NOTIFICATION OWNERSHIP
    ↓
APPLY OPERATION
```

The system must prevent:

```text
User A → notification belonging to User B
```

through:

- UUID guessing,
- modified request IDs,
- deep-link manipulation,
- API parameter tampering,
- stale local cache.

RLS and backend authorization provide defense in depth.

---

# 35. Observability

Important metrics include:

### Creation

- notifications created,
- notifications suppressed,
- notifications cancelled,
- notifications expired.

### Delivery

- queued,
- sending,
- sent,
- delivered where measurable,
- failed,
- retry count.

### Provider

- FCM latency,
- provider error rate,
- rate-limit responses,
- invalid-token rate.

### User experience

- read rate,
- dismissal rate,
- notification category usage,
- local vs remote delivery success.

### Reliability

- duplicate delivery attempts,
- stale notifications,
- queue delay,
- worker processing time,
- dead-letter count.

---

# 36. Structured Logging

Logs should contain identifiers such as:

```text
request_id
correlation_id
notification_id
job_id
user_id (appropriately protected)
category
provider
attempt
result
error_class
latency
```

Do not log:

- FCM tokens unnecessarily,
- sensitive notification content,
- authentication tokens,
- private task details,
- secrets.

---

# 37. Auditability

Important notification actions should be auditable.

Examples:

- preference changes,
- security notification creation,
- notification cancellation,
- notification suppression,
- device registration/revocation,
- integration-related notification,
- delivery failure requiring user attention.

Audit logs should record the event without unnecessarily duplicating sensitive content.

---

# 38. Failure Scenarios

## Provider unavailable

```text
Notification persisted
        ↓
Delivery attempted
        ↓
Provider unavailable
        ↓
Retry
        ↓
Backoff
        ↓
Provider recovers
        ↓
Delivery
```

The business event is unaffected.

---

## Worker crashes

```text
Worker claims job
     ↓
Worker crashes
     ↓
Lease expires
     ↓
Job becomes claimable
     ↓
Another worker processes
```

This requires stale-job recovery/lease handling.

---

## Duplicate worker execution

```text
Worker A → notification
Worker B → same notification
```

The handler must use idempotency/lifecycle checks to avoid duplicate logical delivery.

---

## Invalid device token

```text
FCM → invalid token
       ↓
Mark endpoint invalid
       ↓
Do not retry indefinitely
```

---

## User disables notifications

Existing future notifications must be re-evaluated according to category and policy.

Already-read/history state should not be destroyed merely because delivery is disabled.

---

# 39. Rate Limiting

Notification-producing APIs and device-registration endpoints require rate limiting.

Examples:

```text
Device registration
Notification preference updates
Read/dismiss operations
Notification creation endpoints if externally exposed
```

Internal notification generation must also have category-level frequency controls.

---

# 40. Performance

The notification subsystem must avoid:

- synchronous provider calls inside normal user CRUD requests,
- N+1 endpoint resolution,
- repeated preference queries,
- duplicate notification generation,
- large notification payloads,
- unbounded notification history queries.

Use:

- pagination,
- indexed notification queries,
- cached stable preference data only where safe,
- batched endpoint resolution,
- async provider delivery,
- bounded payloads.

Never trade correctness for premature caching.

---

# 41. Transaction Boundaries

Notification persistence should follow the same transaction principles as the rest of the backend.

For state changes where notification creation must be reliable:

```text
Business State Change
        +
Notification Intent
        ↓
Atomic persistence boundary where appropriate
        ↓
Commit
        ↓
Async Delivery
```

For reliable event-to-job delivery, an outbox-style mechanism may be used.

Do not hold a database transaction open while waiting for FCM.

---

# 42. Outbox Pattern

Where notification creation and job publication must be atomic:

```text
BEGIN TRANSACTION
    |
    +-- Update business state
    |
    +-- Create notification
    |
    +-- Create outbox event
    |
COMMIT
    |
    v
Outbox Processor
    |
    v
Queue
    |
    v
Worker
```

The outbox is a reliability mechanism.

It does not become a second source of truth.

---

# 43. Notification + Scheduler Boundary

The scheduler decides:

```text
WHEN THE USER SHOULD WORK
```

Notification system decides:

```text
WHEN / HOW TO INFORM THE USER
```

These are different responsibilities.

Example:

```text
Scheduler:
Task scheduled at 15:00

Notification:
Reminder at 14:45
```

The notification subsystem cannot change `15:00` to `16:00`.

---

# 44. Notification + Calendar Boundary

Internal calendar/schedule state remains authoritative.

Google Calendar may receive or provide integration data, but notification logic must use normalized internal state.

Do not make notification behavior depend directly on provider-specific calendar objects.

---

# 45. Notification + n8n Boundary

n8n may trigger:

- external workflows,
- webhook-based automation,
- administrative workflows.

n8n must not bypass:

```text
Authentication
Authorization
NotificationService
Domain Rules
Audit
```

Correct:

```text
n8n
 ↓
Authenticated API / approved integration boundary
 ↓
Backend
 ↓
NotificationService
```

---

# 46. Notification + AI Boundary

AI may assist with:

- notification wording,
- summaries,
- prioritization suggestions,
- natural-language explanation.

AI must not:

- directly send FCM requests,
- bypass notification preferences,
- bypass authorization,
- expose private data,
- decide security notification policy,
- alter schedule state.

Generated text must be validated before delivery.

---

# 47. Communication Channels

Initial channels:

```text
FCM Push
Flutter Local Notifications
In-App Notifications
```

Future channels may include:

```text
Email
SMS
Other providers
```

Future channels must use the same internal notification intent boundary.

They must not create separate business logic.

---

# 48. Channel Abstraction

Conceptual interface:

```text
NotificationChannel
    ├── PushChannel
    ├── LocalChannel
    └── FutureChannel
```

Each channel receives a normalized delivery instruction.

Provider-specific details remain behind adapters.

---

# 49. In-App Notification Center

Flutter should provide a notification center with:

- unread count,
- notification list,
- category,
- timestamp,
- read/unread state,
- deep-link action,
- dismiss action,
- empty state,
- loading state,
- error/retry state.

The notification center reads authoritative notification state through the API.

---

# 50. UI State Requirements

Every notification-related screen must handle:

```text
Loading
Success
Empty
Error
Retry
Offline
Partial synchronization
```

Notification badges should not assume that a local count is authoritative forever.

---

# 51. Accessibility

Notification UI must support:

- readable typography,
- sufficient contrast,
- semantic labels,
- screen readers,
- touch target requirements,
- non-color-only status communication,
- accessible deep-link actions.

Notifications should not depend on color alone to communicate urgency.

---

# 52. Testing Architecture

## Unit Tests

Test:

- category rules,
- quiet hours,
- timezone conversion,
- deduplication,
- frequency limits,
- expiration,
- cancellation,
- retry classification,
- payload validation.

## Service Tests

Test:

- notification creation,
- preference application,
- notification cancellation,
- device registration,
- delivery orchestration.

## Repository Tests

Test:

- ownership,
- filtering,
- pagination,
- lifecycle updates,
- indexes/query behavior.

## Integration Tests

Test:

- FCM adapter contract,
- queue processing,
- worker retry behavior,
- outbox processing,
- stale-job recovery.

## Security Tests

Test:

- IDOR/BOLA,
- token exposure,
- unauthorized device registration,
- malicious deep links,
- preference tampering,
- payload injection.

## E2E Tests

Test:

```text
Task created
    ↓
Reminder generated
    ↓
Notification persisted
    ↓
Job queued
    ↓
Delivery simulated
    ↓
Flutter receives/displays
    ↓
User opens
    ↓
Deep link loads authorized task
    ↓
Notification marked read
```

---

# 53. Failure-Injection Tests

The system should explicitly test:

- FCM timeout,
- FCM rate limit,
- invalid token,
- queue unavailable,
- worker crash,
- database transient failure,
- duplicate job,
- stale notification,
- changed schedule,
- timezone change,
- notification preference change during retry.

---

# 54. Deployment

Notification infrastructure must be deployable independently where appropriate without changing business semantics.

Production components may include:

```text
FastAPI
Worker
Queue
PostgreSQL
FCM integration
Flutter client
Observability
```

Worker deployments must support:

- graceful shutdown,
- finishing or releasing active jobs safely,
- lease recovery,
- compatible job schemas,
- backward-compatible notification payload changes.

---

# 55. Schema Evolution

Notification jobs may outlive the application version that created them.

Therefore:

```text
Job Payload Version
```

should be considered where payload structure can evolve.

Prefer small job payloads containing identifiers and version information.

Do not place large serialized business objects into queue messages.

---

# 56. Agent Implementation Rules

An implementation agent must:

1. Inspect existing notification models before adding anything.
2. Inspect A10 database architecture before introducing persistence changes.
3. Inspect API specification before creating endpoints.
4. Reuse `NotificationService` ownership.
5. Never call FCM directly from domain logic.
6. Never bypass authorization.
7. Never put business logic in routers.
8. Never place provider SDK types in domain objects.
9. Use idempotent job handlers.
10. Treat queue delivery as at-least-once.
11. Never assume provider delivery means user read the notification.
12. Avoid sensitive push payloads.
13. Preserve timezone correctness.
14. Reconcile local reminders after synchronization.
15. Cancel stale reminders after schedule changes.
16. Never let notifications mutate scheduler state.
17. Update tests with behavior changes.
18. Update `context.md` after the module gate.
19. Record recurring notification bugs in `repeated bugs.md`.
20. Inspect final diff for unnecessary code.

---

# 57. Anti-Patterns

Never implement:

```text
TaskService → FCM SDK
```

```text
Flutter → FCM admin API
```

```text
Notification → schedule mutation
```

```text
AI → direct notification provider
```

```text
n8n → direct database mutation
```

```text
Notification job → duplicate business logic
```

```text
Push payload → sensitive private data
```

```text
Provider delivery → assumed read
```

```text
Local notification → authoritative schedule
```

---

# 58. Core Mermaid Architecture

```mermaid
flowchart TB

    EVENT["Business / Application Event"]

    NS["NotificationService"]
    PREF["Preference + Quiet Hours Rules"]
    DB["PostgreSQL\nNotification State"]
    DISP["Job Dispatcher"]
    OUTBOX["Outbox Processor"]
    QUEUE["Queue"]
    WORKER["Notification Worker"]
    DELIVERY["NotificationDeliveryService"]

    FCM_ADAPTER["FCM Adapter"]
    FCM["Firebase Cloud Messaging"]
    LOCAL["Flutter Local Notification System"]
    APP["Flutter App"]
    CENTER["In-App Notification Center"]

    EVENT --> NS
    NS --> PREF
    PREF --> NS
    NS --> DB

    DB --> OUTBOX
    OUTBOX --> DISP
    DISP --> QUEUE
    QUEUE --> WORKER
    WORKER --> DELIVERY

    DELIVERY --> FCM_ADAPTER
    FCM_ADAPTER --> FCM
    FCM --> APP

    DB --> CENTER
    APP --> CENTER
    APP --> LOCAL
```

---

# 59. End-to-End Communication Flow

```mermaid
flowchart LR

    A["Business Event"]
    B["Notification Eligibility"]
    C["Preference Check"]
    D["Deduplication"]
    E["Persist Notification"]
    F["Queue Job"]
    G["Worker"]
    H["Delivery Service"]
    I["Provider Adapter"]
    J["Provider"]
    K["Device"]
    L["Notification Center"]
    M["Read / Action"]

    A --> B
    B --> C
    C --> D
    D --> E
    E --> F
    F --> G
    G --> H
    H --> I
    I --> J
    J --> K
    E --> L
    K --> L
    L --> M
```

---

# 60. Notification State Ownership

```mermaid
flowchart TB

    SOURCE["Owning Business Module"]
    EVENT["Business Event"]
    NOTIFY["NotificationService"]
    STATE["PostgreSQL Notification State"]
    JOB["Async Delivery Job"]
    PROVIDER["Delivery Provider"]
    USER["User"]

    SOURCE --> EVENT
    EVENT --> NOTIFY
    NOTIFY --> STATE
    STATE --> JOB
    JOB --> PROVIDER
    PROVIDER --> USER

    USER --> NOTIFY
    NOTIFY --> STATE
```

The feedback path changes notification state, not the underlying business event unless an explicit authorized application action is performed.

---

# 61. Security Boundary

```mermaid
flowchart LR

    UNTRUSTED["External / Client Input"]
    AUTH["Authentication"]
    AUTHZ["Authorization"]
    VALIDATE["Validation"]
    OWNER["Ownership Check"]
    SERVICE["NotificationService"]
    DB["PostgreSQL"]
    JOB["Async Job"]
    ADAPTER["Provider Adapter"]
    PROVIDER["External Provider"]

    UNTRUSTED --> AUTH
    AUTH --> AUTHZ
    AUTHZ --> VALIDATE
    VALIDATE --> OWNER
    OWNER --> SERVICE
    SERVICE --> DB
    SERVICE --> JOB
    JOB --> ADAPTER
    ADAPTER --> PROVIDER
```

---

# 62. Frozen Architectural Invariants

The following rules are mandatory unless this document is intentionally revised.

1. PostgreSQL is the persistent source of truth for notification state.
2. FCM is a delivery provider, not a source of truth.
3. Flutter is not the authoritative notification database.
4. NotificationService owns notification business state.
5. NotificationDeliveryService owns delivery orchestration.
6. Provider SDKs never leak into domain models.
7. Business modules never directly call FCM.
8. AI never directly calls notification providers.
9. n8n never bypasses backend authorization/domain boundaries.
10. Notification intent and delivery are separate concepts.
11. Notification persistence should precede asynchronous delivery.
12. Delivery is treated as at-least-once.
13. Delivery handlers must be idempotent.
14. Retry behavior must be bounded.
15. Permanent failures must not be retried indefinitely.
16. Invalid device tokens must be invalidated.
17. Notification payloads must minimize sensitive data.
18. Deep links are navigation hints, not authorization.
19. Deep-link targets must be re-authorized.
20. SENT must not automatically mean DELIVERED.
21. DELIVERED must not automatically mean READ.
22. Provider limitations must be represented honestly.
23. Quiet hours must be timezone-aware.
24. User timezone must be respected.
25. Reminder timing must not change authoritative schedule state.
26. Scheduler remains schedule authority.
27. Stale reminders must be cancelled or invalidated.
28. Completed tasks must invalidate unnecessary reminders.
29. Changed schedules must reconcile future reminders.
30. Offline local notifications are not authoritative business state.
31. Local reminders must reconcile after synchronization.
32. Notification preferences must be respected.
33. Security notifications require stronger protection.
34. Notification history must be user-scoped.
35. RLS and backend authorization provide defense in depth.
36. Notification APIs must prevent IDOR/BOLA.
37. Provider failures must not corrupt business state.
38. External calls must not hold long database transactions.
39. Queue messages should remain small and reference state by ID.
40. Jobs must tolerate worker crashes.
41. Stale job leases must be recoverable.
42. Duplicate jobs must not cause duplicate logical notifications.
43. Notification frequency must be controlled.
44. Batching must not hide required user actions.
45. Notification creation must be observable.
46. Delivery failures must be measurable.
47. Sensitive content must not be unnecessarily logged.
48. Notification provider changes must be isolated behind adapters.
49. New channels must reuse the notification intent boundary.
50. No new notification persistence structure may be introduced without reconciling A10.
51. Notification logic must remain separate from core business ownership.
52. Routers must remain thin.
53. Repositories must not own notification policy.
54. Workers must invoke existing application capabilities.
55. AI-generated notification content must be validated.
56. Notification state transitions must be explicit.
57. Expired notifications must not be delivered.
58. Cancelled notifications must not be delivered.
59. Notification jobs must use correlation/request identifiers where applicable.
60. Production notification behavior must be covered by automated tests.

---

# 63. Definition of Done

The notification architecture is implementation-ready only when:

- notification ownership is explicit,
- database representation is reconciled with A10,
- API endpoints match the API specification,
- preference rules are defined,
- timezone behavior is tested,
- quiet hours are tested,
- deduplication is tested,
- FCM adapter is isolated,
- local notifications are isolated,
- background jobs are idempotent,
- retries are bounded,
- invalid tokens are handled,
- stale reminders are cancelled,
- deep links are authorized,
- sensitive payloads are minimized,
- observability exists,
- security tests pass,
- integration tests pass,
- E2E behavior is verified,
- context.md is updated,
- repeated bugs are recorded where applicable,
- feature branch is committed and pushed,
- integration reaches `test`,
- full integration tests pass,
- staging/manual review passes,
- only then is the feature eligible for `main`.

---

# 64. Final Architecture Principle

The notification system follows:

```text
BUSINESS STATE
      ↓
BUSINESS EVENT
      ↓
NOTIFICATION INTENT
      ↓
PREFERENCE + POLICY
      ↓
PERSIST
      ↓
ASYNC DELIVERY
      ↓
PROVIDER
      ↓
USER
      ↓
READ / ACTION
```

The fundamental separation is:

```text
BUSINESS MODULES → DECIDE WHAT HAPPENED

NOTIFICATION MODULE → DECIDES HOW TO INFORM

DELIVERY PROVIDERS → DELIVER

FLUTTER → PRESENT

POSTGRESQL → REMEMBER
```

Therefore:

> **Notifications communicate authoritative application state; they never become authoritative application state themselves.**
