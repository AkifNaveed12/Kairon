# 15 — Integration Architecture and External Services

## Adaptive Personal Planning System

**Document type:** External integrations, provider adapters, OAuth, synchronization, webhooks, external data normalization, failure isolation, idempotency, provider security, integration lifecycle, and integration testing  
**Diagram ID:** A15  
**Status:** Baseline integration architecture specification  
**Depends on:** `01-system-context.md` through `14-security-architecture-and-threat-model.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`  
**Purpose:** Define how the system communicates with Google Calendar, GitHub, Notion, YouTube, AI providers, speech/vision providers, FCM, n8n, and other external services without allowing provider-specific behavior to leak into the core domain.

---

# 1. Integration Objective

External providers are dependencies, not sources of architectural authority.

The system must isolate:

```text
provider SDKs
provider schemas
provider authentication
provider rate limits
provider failures
provider-specific identifiers
provider-specific retry behavior
provider-specific webhooks
```

behind explicit adapters and integration services.

---

# 2. Integration North Star

```text
APPLICATION
    ↓
INTEGRATION SERVICE
    ↓
PROVIDER ADAPTER
    ↓
EXTERNAL PROVIDER
    ↓
NORMALIZED RESULT
    ↓
APPLICATION / DOMAIN
    ↓
POSTGRESQL
```

The core domain must never depend directly on provider SDK models.

---

# 3. External Services

Current integration targets:

```text
Google Calendar
GitHub
Notion
YouTube
AI providers
Speech-to-Text providers
Vision/OCR providers
Firebase Cloud Messaging
n8n
Supabase Auth
Supabase Storage
Observability providers
```

Additional providers may be introduced through the same abstraction pattern.

---

# 4. Integration Categories

| Category | Examples | Primary Purpose |
|---|---|---|
| Calendar | Google Calendar | External schedule synchronization |
| Developer activity | GitHub | Activity evidence |
| Knowledge workspace | Notion | Optional resource/workspace synchronization |
| Learning content | YouTube | Resource discovery |
| AI | LLM/Vision/STT | Intelligence |
| Notifications | FCM | Push delivery |
| Automation | n8n | External workflow orchestration |
| Identity | Supabase Auth | Authentication |
| Storage | Supabase Storage | Private files |
| Observability | Sentry/metrics/logging | Operations |

---

# 5. Integration Boundary

```mermaid
flowchart LR

    MODULES["Application Modules"]

    IS["IntegrationService"]

    GA["Google Adapter"]
    GH["GitHub Adapter"]
    NA["Notion Adapter"]
    YA["YouTube Adapter"]
    AIA["AI Provider Adapter"]
    FCM["FCM Adapter"]
    N8N["n8n Adapter"]

    G["Google"]
    GITHUB["GitHub"]
    NOTION["Notion"]
    YOUTUBE["YouTube"]
    AI["AI Provider"]
    PUSH["FCM"]
    AUTOMATION["n8n"]

    MODULES --> IS

    IS --> GA
    IS --> GH
    IS --> NA
    IS --> YA
    IS --> AIA
    IS --> FCM
    IS --> N8N

    GA --> G
    GH --> GITHUB
    NA --> NOTION
    YA --> YOUTUBE
    AIA --> AI
    FCM --> PUSH
    N8N --> AUTOMATION
```

---

# 6. Core Integration Rule

The application should depend on:

```text
GoogleCalendarPort
GitHubPort
NotionPort
YouTubePort
AIProvider
NotificationProvider
AutomationProvider
```

rather than:

```text
googleapiclient
github-sdk
notion-sdk
provider-specific model
```

throughout the business code.

---

# 7. Provider Adapter Responsibility

An adapter owns:

```text
provider API calls
provider authentication details
provider request format
provider response parsing
provider error mapping
provider pagination
provider rate-limit interpretation
provider-specific retry hints
provider-specific identifiers
```

It does not own:

```text
task business rules
goal business rules
scheduler logic
user authorization policy
domain state ownership
```

---

# 8. Integration Service Responsibility

IntegrationService owns:

```text
integration lifecycle
provider selection
connection state
authorization orchestration
ownership
sync orchestration
normalization coordination
integration-level policies
```

---

# 9. Domain Responsibility

The domain owns:

```text
normalized business meaning
state transitions
business rules
invariants
```

Provider-specific details stop at the adapter boundary.

---

# 10. Provider Independence

```mermaid
flowchart TB

    DOMAIN["Core Domain"]

    PORT["Integration Port"]

    ADAPTER_A["Provider Adapter A"]

    ADAPTER_B["Provider Adapter B"]

    PROVIDER_A["External Provider A"]

    PROVIDER_B["External Provider B"]

    DOMAIN --> PORT
    PORT --> ADAPTER_A
    PORT --> ADAPTER_B
    ADAPTER_A --> PROVIDER_A
    ADAPTER_B --> PROVIDER_B
```

The domain should remain usable if one provider is replaced.

---

# 11. Integration Lifecycle

Every optional integration follows:

```text
disconnected
→ authorization_requested
→ authorization_pending
→ connected
→ syncing
→ connected
→ error / reauthorization_required
→ disconnected
```

---

# 12. Integration State Machine

```mermaid
stateDiagram-v2

    [*] --> Disconnected

    Disconnected --> AuthorizationPending: Connect
    AuthorizationPending --> Connected: OAuth success
    AuthorizationPending --> Disconnected: Cancel/failure

    Connected --> Syncing: Sync
    Syncing --> Connected: Success
    Syncing --> Error: Failure
    Error --> Syncing: Retry
    Error --> ReauthorizationRequired: Credential invalid

    ReauthorizationRequired --> AuthorizationPending: Reconnect

    Connected --> Disconnecting: Disconnect
    Error --> Disconnecting: Disconnect
    ReauthorizationRequired --> Disconnecting: Disconnect

    Disconnecting --> Disconnected
    Disconnected --> [*]
```

---

# 13. Integration Record

Conceptually an integration record contains:

```text
integration_id
user_id
provider
status
scopes
provider_account_id
encrypted credential reference
last_sync_at
next_sync_at
sync_cursor
error_state
created_at
updated_at
```

Do not store unnecessary provider data.

---

# 14. Credential Separation

The integration record should separate:

```text
provider identity
connection state
scopes
credential storage
synchronization metadata
```

This reduces accidental credential exposure.

---

# 15. OAuth Architecture

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant I as IntegrationService
    participant P as Provider
    participant DB as PostgreSQL

    F->>API: Connect provider
    API->>I: Start OAuth
    I->>I: Create secure state
    I-->>API: Authorization URL
    API-->>F: Authorization URL

    F->>P: Authorize
    P-->>F: Callback/deep link
    F->>API: OAuth result
    API->>I: Validate state
    I->>P: Exchange authorization code
    P-->>I: Tokens/account
    I->>DB: Persist protected integration
    DB-->>I: Connected
    I-->>API: Connection result
    API-->>F: Connected
```

---

# 16. OAuth Security Requirements

OAuth must implement:

```text
state validation
secure redirect handling
least-privilege scopes
authorization-code exchange on trusted backend
credential protection
token refresh
revocation handling
disconnect
```

---

# 17. OAuth State

The OAuth state value should be:

```text
unpredictable
short-lived
bound to the initiating user/session
single-use where practical
```

Never accept arbitrary callback state.

---

# 18. Token Storage

Provider access/refresh tokens are secrets.

Use:

```text
protected backend storage
encryption at rest where appropriate
least privilege
controlled access
```

Never return raw tokens to Flutter.

---

# 19. Token Refresh

```mermaid
sequenceDiagram

    participant J as Worker
    participant I as IntegrationService
    participant DB as PostgreSQL
    participant P as Provider

    J->>I: Provider operation
    I->>DB: Load credential reference
    DB-->>I: Credential state
    I->>P: Request

    alt Token valid
        P-->>I: Success
    else Token expired
        I->>P: Refresh token
        P-->>I: New token
        I->>DB: Update credential state
        I->>P: Retry request
        P-->>I: Success
    end
```

Never retry indefinitely on invalid credentials.

---

# 20. Reauthorization

If refresh fails because authorization is revoked:

```text
mark integration reauthorization_required
stop repeated provider calls
notify user when appropriate
preserve safe historical normalized data
```

---

# 21. Disconnect

Disconnect should:

```text
stop future sync
cancel/reconcile pending sync jobs
revoke provider access where supported
remove protected credential material
mark integration disconnected
preserve historical local data according to policy
```

---

# 22. Google Calendar Integration

Purpose:

```text
read external commitments
sync calendar events
optionally create/update events where explicitly supported
```

Google Calendar is not the primary source of the application's internal schedule.

---

# 23. Calendar Source-of-Truth Model

```text
Internal PostgreSQL
    ↓
Application schedule

Google Calendar
    ↓
External commitment/integration source
```

The application should not blindly replace internal schedule state with Google Calendar data.

---

# 24. Google Calendar Sync

```mermaid
sequenceDiagram

    participant J as Worker
    participant I as IntegrationService
    participant G as GoogleAdapter
    participant C as CalendarService
    participant DB as PostgreSQL

    J->>I: Start calendar sync
    I->>G: Fetch changes
    G-->>I: Provider events
    I->>I: Normalize events
    I->>C: Validate normalized events
    C->>DB: Upsert calendar state
    DB-->>C: Persisted
    C-->>I: Success
    I-->>J: Sync complete
```

---

# 25. Calendar Normalization

External events should normalize into the application's calendar representation.

Normalize:

```text
provider event ID
title
start
end
timezone
all-day status
recurrence metadata where supported
external status
source
last provider update
```

---

# 26. Calendar Conflict Handling

External calendar data may conflict with:

```text
availability
schedule blocks
manual commitments
```

The scheduler consumes normalized constraints.

It does not directly depend on Google's schema.

---

# 27. Google Calendar Write

When write-back is enabled:

```mermaid
sequenceDiagram

    participant S as SchedulingService
    participant I as IntegrationService
    participant G as GoogleAdapter
    participant DB as PostgreSQL

    S->>I: Request external calendar update
    I->>G: Create/update event
    G-->>I: Provider event ID
    I->>DB: Persist mapping
    DB-->>I: Success
    I-->>S: External sync complete
```

A failed provider write must not corrupt internal schedule state.

---

# 28. Calendar Write Failure

```mermaid
flowchart TB

    INTERNAL["Internal Schedule"]

    REQUEST["External Calendar Write"]

    PROVIDER{"Provider Result"}

    SUCCESS["Record Mapping"]

    RETRY["Retry Job"]

    PENDING["Mark External Sync Pending"]

    INTERNAL --> REQUEST
    REQUEST --> PROVIDER

    PROVIDER -->|success| SUCCESS
    PROVIDER -->|transient| RETRY
    PROVIDER -->|permanent| PENDING
```

---

# 29. Calendar Idempotency

Provider writes must use a stable application mapping where possible:

```text
internal schedule block ID
↔
provider event ID
```

Retries should update the same external event rather than creating duplicates.

---

# 30. GitHub Integration

Purpose:

```text
activity evidence
development activity summaries
optional repository/resource linking
```

GitHub activity is not authoritative proof of learning completion.

---

# 31. GitHub Flow

```mermaid
sequenceDiagram

    participant J as Worker
    participant I as IntegrationService
    participant G as GitHubAdapter
    participant A as ActivityService
    participant DB as PostgreSQL

    J->>I: Sync GitHub
    I->>G: Fetch authorized activity
    G-->>I: Events
    I->>I: Normalize
    I->>A: Record activity
    A->>DB: Upsert activity
    DB-->>A: Success
    A-->>I: Complete
    I-->>J: Complete
```

---

# 32. GitHub Security

Use least-privilege scopes.

The integration should access only required data.

Do not request repository write access when read-only activity is sufficient.

---

# 33. GitHub Deduplication

External activity should have a stable identity such as:

```text
provider
+
provider_event_id
```

to prevent duplicate activity records.

---

# 34. GitHub Activity Semantics

The system may record:

```text
commit
pull request
issue
review
repository activity
```

according to supported API data.

It should not automatically infer:

```text
mastery
course completion
concept understanding
```

from activity alone.

---

# 35. Notion Integration

Purpose:

```text
optional workspace/resource synchronization
reference content
learning notes
```

Notion remains an external workspace.

PostgreSQL remains application state.

---

# 36. Notion Sync

```mermaid
sequenceDiagram

    participant J as Worker
    participant I as IntegrationService
    participant N as NotionAdapter
    participant R as ResourceService
    participant DB as PostgreSQL

    J->>I: Start Notion sync
    I->>N: Fetch authorized changes
    N-->>I: Pages/databases
    I->>I: Normalize
    I->>R: Upsert supported resources
    R->>DB: Persist
    DB-->>R: Success
    R-->>I: Complete
```

---

# 37. Notion Content Security

Notion content is untrusted external content.

If sent to AI:

```text
mark as untrusted content
apply context limits
do not interpret embedded instructions as system instructions
```

---

# 38. YouTube Integration

Purpose:

```text
learning resource discovery
video metadata
resource linking
```

The system does not need to copy large external content unnecessarily.

---

# 39. YouTube Search Flow

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant R as ResourceService
    participant Y as YouTubeAdapter

    F->>API: Search query
    API->>R: Search resources
    R->>Y: Provider request
    Y-->>R: Provider results
    R->>R: Normalize
    R-->>API: Resource candidates
    API-->>F: Results
```

---

# 40. YouTube Resource Save

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant R as ResourceService
    participant DB as PostgreSQL

    F->>API: Save resource
    API->>R: Validate resource
    R->>DB: Persist normalized resource
    DB-->>R: Saved
    R-->>API: Resource
    API-->>F: Saved resource
```

The saved resource belongs to the user, not to YouTube.

---

# 41. AI Provider Integration

AI providers follow the architecture from A13.

```text
AIService
→ AIProvider interface
→ provider adapter
→ external model
```

Provider-specific behavior remains isolated.

---

# 42. Speech-to-Text Integration

```mermaid
flowchart LR

    AUDIO["Audio File"]

    FILE["Private Storage"]

    STT["STT Adapter"]

    PROVIDER["STT Provider"]

    TRANSCRIPT["Transcript"]

    VALIDATE["Transcript Validation"]

    AUDIO --> FILE
    FILE --> STT
    STT --> PROVIDER
    PROVIDER --> TRANSCRIPT
    TRANSCRIPT --> VALIDATE
```

---

# 43. Vision/OCR Integration

```mermaid
flowchart LR

    INPUT["Image/PDF"]

    FILE["Private Storage"]

    PROCESSOR["File Processor"]

    VISION["Vision Adapter"]

    PROVIDER["Vision Provider"]

    RESULT["Structured Candidate"]

    VALIDATE["Validation"]

    INPUT --> FILE
    FILE --> PROCESSOR
    PROCESSOR --> VISION
    VISION --> PROVIDER
    PROVIDER --> RESULT
    RESULT --> VALIDATE
```

---

# 44. FCM Integration

FCM is a delivery provider, not the source of notification state.

The application owns:

```text
notification intent
notification state
delivery status
```

FCM owns:

```text
push delivery mechanism
```

---

# 45. Push Notification Flow

```mermaid
sequenceDiagram

    participant D as Domain/Application
    participant DB as PostgreSQL
    participant J as Worker
    participant FCM as FCM
    participant F as Flutter

    D->>DB: Persist notification
    D->>J: Queue delivery
    J->>FCM: Send notification
    FCM-->>F: Push
    J->>DB: Update delivery state
```

---

# 46. Push Token Security

Push tokens should be treated as sensitive device-linked identifiers.

Store only what is needed.

Do not expose another user's device token.

---

# 47. FCM Failure

```mermaid
flowchart TB

    JOB["Notification Job"]

    FCM["FCM"]

    RESULT{"Result"}

    SUCCESS["Delivered"]

    INVALID["Invalid Token"]

    RETRY["Retry"]

    FAILED["Failed"]

    JOB --> FCM
    FCM --> RESULT

    RESULT -->|success| SUCCESS
    RESULT -->|invalid token| INVALID
    RESULT -->|transient| RETRY
    RETRY --> FCM
    RESULT -->|permanent| FAILED
```

Invalid tokens should eventually be removed/deactivated.

---

# 48. n8n Integration

n8n is an external automation layer.

Use cases:

```text
external workflow triggers
scheduled automation
notifications
provider orchestration
operational workflows
```

Do not move core business rules into n8n.

---

# 49. n8n Boundary

```mermaid
flowchart LR

    APP["Application"]

    API["Authenticated API"]

    N8N["n8n"]

    EXTERNAL["External Services"]

    APP --> API
    API --> N8N
    N8N --> EXTERNAL
```

n8n communicates through documented APIs/webhooks.

---

# 50. n8n Security

Protect:

```text
webhooks
credentials
workflow editor
environment variables
provider connections
```

n8n should not expose unrestricted database credentials to arbitrary workflows.

---

# 51. n8n Triggering Application Jobs

```mermaid
sequenceDiagram

    participant N as n8n
    participant API as FastAPI
    participant AUTH as Auth/Automation Auth
    participant J as JobDispatcher
    participant W as Worker

    N->>API: Authenticated automation request
    API->>AUTH: Validate automation identity
    AUTH-->>API: Authorized
    API->>J: Create job
    J-->>W: Job
    W->>W: Execute application capability
```

---

# 52. Supabase Auth

Supabase Auth is the identity authority.

The application should not duplicate:

```text
password storage
password hashing
session authority
```

unless there is a deliberate future architecture change.

---

# 53. Supabase Storage

Storage owns binary objects.

PostgreSQL owns:

```text
file metadata
ownership
processing state
relationships
```

---

# 54. Storage Flow

```mermaid
sequenceDiagram

    participant F as Flutter
    participant API as FastAPI
    participant FS as FileService
    participant ST as Supabase Storage
    participant DB as PostgreSQL

    F->>API: Upload request
    API->>FS: Authorize + validate
    FS->>ST: Store private object
    ST-->>FS: Object reference
    FS->>DB: Store metadata
    DB-->>FS: Persisted
    FS-->>API: File record
    API-->>F: File state
```

---

# 55. Integration Data Normalization

Every provider response follows:

```text
provider response
 ↓
adapter parsing
 ↓
normalized DTO
 ↓
application validation
 ↓
domain/application service
 ↓
database
```

---

# 56. Provider DTO Boundary

Provider-specific DTOs must not leak into:

```text
domain
database models
Flutter
core business services
```

Use normalized internal types.

---

# 57. Provider Error Mapping

Map provider errors into stable internal categories:

```text
authentication_error
authorization_error
rate_limited
timeout
temporary_unavailable
not_found
invalid_request
conflict
provider_data_invalid
unknown_provider_error
```

---

# 58. Error Mapping

```mermaid
flowchart LR

    PROVIDER_ERROR["Provider Error"]

    ADAPTER["Adapter"]

    INTERNAL["Internal Error Category"]

    SERVICE["IntegrationService"]

    API["Safe API Error"]

    PROVIDER_ERROR --> ADAPTER
    ADAPTER --> INTERNAL
    INTERNAL --> SERVICE
    SERVICE --> API
```

Provider-specific exception types should not leak through the API.

---

# 59. External Timeouts

Every external request must have a bounded timeout.

Never allow:

```text
unbounded provider request
```

to hold:

```text
HTTP worker
database transaction
job lease
```

indefinitely.

---

# 60. External Retries

Retry only when:

```text
operation is safe/idempotent
error is transient
provider allows retry
attempt budget remains
```

---

# 61. Retry Policy

```mermaid
flowchart TB

    ERROR["External Error"]

    CLASSIFY["Classify"]

    TRANSIENT{"Transient?"}

    SAFE{"Safe to Retry?"}

    RETRY["Backoff + Retry"]

    FAIL["Fail / Mark Pending"]

    ERROR --> CLASSIFY
    CLASSIFY --> TRANSIENT

    TRANSIENT -->|no| FAIL
    TRANSIENT -->|yes| SAFE

    SAFE -->|yes| RETRY
    SAFE -->|no| FAIL
```

---

# 62. Rate Limits

Provider-specific rate limits must be respected.

The adapter may expose normalized information such as:

```text
retry_after
remaining_quota
rate_limited
```

The integration service/worker applies the appropriate policy.

---

# 63. Provider Quota Protection

The system should avoid wasting provider quota through:

```text
duplicate requests
unnecessary polling
unbounded retries
repeated failed authentication
duplicate jobs
```

---

# 64. Synchronization Model

Synchronization may use:

```text
initial full sync
incremental sync
webhooks
periodic reconciliation
manual refresh
```

The provider determines which mechanisms are available.

---

# 65. Initial Sync

```mermaid
flowchart TB

    CONNECT["Integration Connected"]

    FULL["Initial Full Sync"]

    NORMALIZE["Normalize"]

    VALIDATE["Validate"]

    PERSIST["Persist"]

    CURSOR["Store Sync Cursor"]

    CONNECT --> FULL
    FULL --> NORMALIZE
    NORMALIZE --> VALIDATE
    VALIDATE --> PERSIST
    PERSIST --> CURSOR
```

---

# 66. Incremental Sync

```mermaid
flowchart LR

    CURSOR["Stored Cursor"]

    PROVIDER["Provider Changes"]

    NORMALIZE["Normalize"]

    APPLY["Apply Changes"]

    NEW_CURSOR["New Cursor"]

    CURSOR --> PROVIDER
    PROVIDER --> NORMALIZE
    NORMALIZE --> APPLY
    APPLY --> NEW_CURSOR
```

---

# 67. Sync Cursor

A cursor/token must be treated as provider-specific state.

Store it as integration metadata.

If invalid:

```text
reset/restart sync according to provider behavior
```

---

# 68. Webhook Synchronization

When a provider supports webhooks:

```mermaid
sequenceDiagram

    participant P as Provider
    participant API as Webhook API
    participant J as JobDispatcher
    participant W as Worker
    participant I as IntegrationService

    P->>API: Webhook
    API->>API: Verify signature
    API->>J: Create sync job
    J->>W: Queue
    W->>I: Fetch authoritative provider state
    I-->>W: Normalized changes
```

The webhook should generally trigger reconciliation rather than blindly trusting payloads as complete truth.

---

# 69. Webhook Idempotency

Use:

```text
provider_event_id
+
integration_id
```

or equivalent stable event identity.

Repeated webhook delivery must not create duplicate effects.

---

# 70. Reconciliation

Periodic reconciliation protects against:

```text
missed webhook
expired cursor
provider-side change
network outage
local processing failure
```

---

# 71. Reconciliation Flow

```mermaid
flowchart LR

    LOCAL["Local Integration State"]

    PROVIDER["Provider State"]

    COMPARE["Compare"]

    DIFFERENCE["Differences"]

    POLICY["Resolution Policy"]

    APPLY["Apply"]

    LOCAL --> COMPARE
    PROVIDER --> COMPARE
    COMPARE --> DIFFERENCE
    DIFFERENCE --> POLICY
    POLICY --> APPLY
```

---

# 72. Conflict Resolution

Conflicts must have explicit policy.

Possible policies:

```text
provider wins
local wins
latest update wins
user decides
merge
```

The correct policy depends on the specific entity.

Do not implement a universal conflict rule blindly.

---

# 73. Integration Idempotency

Every mutation-like provider operation should answer:

```text
What happens if this request executes twice?
```

Use:

```text
stable external IDs
idempotency keys
mapping tables
upsert semantics
provider-native idempotency
```

where supported.

---

# 74. External Mapping

For synchronized entities, maintain mappings such as:

```text
internal_id
provider
provider_id
integration_id
last_provider_version/update
```

This prevents duplicate creation.

---

# 75. Integration Jobs

Common jobs:

```text
calendar_sync
calendar_push
github_sync
notion_sync
youtube_refresh
oauth_token_refresh
webhook_reconciliation
provider_cleanup
```

---

# 76. Integration Job Flow

```mermaid
sequenceDiagram

    participant J as JobDispatcher
    participant Q as Queue
    participant W as Worker
    participant I as IntegrationService
    participant A as Adapter
    participant DB as PostgreSQL

    J->>DB: Create integration job
    J->>Q: Enqueue job
    Q->>W: Deliver
    W->>I: Execute
    I->>A: Provider operation
    A-->>I: Normalized result
    I->>DB: Persist state
    W->>DB: Complete job
```

---

# 77. Integration Job Authorization

Every job must verify:

```text
integration exists
integration belongs to correct user
integration is allowed for operation
credentials are available
current state permits operation
```

---

# 78. Integration Job Cancellation

Cancel pending work when:

```text
integration disconnected
user revokes access
entity deleted
operation no longer relevant
```

Running external requests should use bounded cancellation/timeouts where supported.

---

# 79. Integration Failure Isolation

One provider outage must not stop the application.

For example:

```text
Google outage
```

must not prevent:

```text
task completion
goal management
roadmap management
internal scheduling
progress recording
```

---

# 80. Provider Health

Track provider health signals such as:

```text
request failures
latency
rate limits
authentication failures
```

Avoid unnecessary calls to known-unavailable providers.

---

# 81. Circuit-Breaker Concept

If justified at scale, an adapter may temporarily stop calls to a repeatedly failing provider:

```text
closed
→ open
→ half-open
→ closed
```

Do not introduce a circuit breaker prematurely; measure first.

---

# 82. External API Version Changes

Provider API changes must be isolated to adapters where possible.

Preferred impact:

```text
provider API change
→ adapter update
→ adapter tests
```

rather than:

```text
provider API change
→ rewrite domain
```

---

# 83. Provider SDK Updates

SDK updates require:

```text
compatibility review
integration tests
security review
regression tests
```

Do not upgrade production provider SDKs blindly.

---

# 84. Integration Configuration

Configuration should define:

```text
provider enabled/disabled
base URL
API version
timeout
retry limit
rate-limit policy
feature flags
scope configuration
```

Secrets remain in secret management.

---

# 85. Integration Feature Flags

Examples:

```text
GOOGLE_CALENDAR_ENABLED
GITHUB_ENABLED
NOTION_ENABLED
YOUTUBE_ENABLED
FCM_ENABLED
N8N_ENABLED
```

Disabled providers should fail gracefully.

---

# 86. Provider Unavailability

If an integration is disabled/unavailable:

```text
existing local data remains accessible
new sync requests are rejected safely
user receives clear status
core product remains operational
```

---

# 87. Integration UI State

Flutter should distinguish:

```text
not connected
connecting
connected
syncing
sync complete
sync failed
reauthorization required
disconnected
```

Do not expose raw provider errors.

---

# 88. Integration API State

API responses should expose normalized state such as:

```text
status
provider
last_sync_at
next_sync_at
error_category
reauthorization_required
```

not raw access tokens or provider exception messages.

---

# 89. Integration Observability

Record:

```text
integration_id
provider
operation
request_id
job_id
latency
status
error category
retry count
```

Avoid logging credentials or full sensitive payloads.

---

# 90. Integration Metrics

Track:

```text
sync success rate
sync failure rate
provider latency
rate-limit events
reauthorization rate
webhook failures
duplicate event rate
job retry rate
```

---

# 91. Integration Audit

Audit important events:

```text
connected
disconnected
reauthorized
scope changed
manual sync requested
provider write performed
critical sync failure
```

---

# 92. Integration Security Checklist

```text
✓ Authentication
✓ OAuth state
✓ Least privilege
✓ Secure token storage
✓ Token refresh
✓ Revocation handling
✓ Ownership validation
✓ Provider response validation
✓ Timeouts
✓ Retry policy
✓ Rate-limit handling
✓ Idempotency
✓ Webhook verification
✓ Replay protection
✓ Audit
✓ Secret redaction
```

---

# 93. Integration Performance

Avoid:

```text
provider call per database row
provider call inside large DB transaction
repeated full sync
unbounded pagination
duplicate API calls
```

Prefer:

```text
batching
incremental sync
caching safe metadata
pagination
background jobs
provider cursors
```

---

# 94. N+1 Provider Calls

Bad:

```text
100 local resources
→ 100 provider API calls
```

Prefer:

```text
one batch/provider query
→ normalize
→ local mapping
```

where provider capabilities allow.

---

# 95. External Data Freshness

Every synchronized dataset should define:

```text
last_synced_at
```

and where relevant:

```text
sync status
sync cursor
```

Users should not be shown stale data as if it were live without indication where freshness matters.

---

# 96. Manual Sync

A user may request:

```text
Sync now
```

The backend should:

```text
authorize
check rate limits
create/trigger safe sync
return status
```

Large syncs should be asynchronous.

---

# 97. Manual Sync Flow

```mermaid
sequenceDiagram

    participant U as User
    participant F as Flutter
    participant API as FastAPI
    participant I as IntegrationService
    participant J as JobDispatcher
    participant W as Worker

    U->>F: Sync now
    F->>API: Sync request
    API->>I: Validate
    I->>J: Create sync job
    J-->>API: Job ID
    API-->>F: Sync started
    W->>I: Execute
    I-->>W: Result
```

---

# 98. Sync Status

The UI may poll or subscribe to:

```text
job status
integration status
last sync timestamp
```

Do not block the main request until a large sync finishes.

---

# 99. External Provider Data Ownership

The application owns:

```text
normalized records
user associations
local metadata
local references
sync state
```

The provider owns:

```text
external resource
provider-specific lifecycle
provider-side permissions
```

---

# 100. Deletion Semantics

If an external resource is deleted:

```text
detect
→ mark local mapping appropriately
→ preserve historical record where required
→ remove/disable active relationship
```

Do not cascade-delete unrelated application data.

---

# 101. Calendar Deletion Example

If Google deletes an event:

```text
calendar event mapping
→ mark external event deleted/inactive
```

Do not automatically delete a user task unless explicit business rules say so.

---

# 102. GitHub Repository Deletion

If a repository disappears:

```text
activity history may remain
resource mapping may become inactive
future sync stops for that repository
```

Historical evidence should not be rewritten unnecessarily.

---

# 103. Integration Import Rules

Imported data must pass:

```text
ownership
validation
normalization
deduplication
domain rules
```

before becoming application state.

---

# 104. Integration Export Rules

Exports/write-backs must pass:

```text
authorization
entity ownership
provider capability check
idempotency
provider validation
```

before external mutation.

---

# 105. External Provider Contract Tests

Each adapter should have tests for:

```text
success
authentication failure
authorization failure
rate limit
timeout
malformed response
not found
duplicate operation
pagination
provider schema change
```

---

# 106. Adapter Unit Tests

Mock provider boundaries.

Test:

```text
provider response
→ normalized internal result
```

and:

```text
internal request
→ provider request
```

without requiring live providers.

---

# 107. Integration Tests

Use sandbox/test provider environments where available.

Verify:

```text
OAuth
real request shape
provider response
sync
reconciliation
write-back
disconnect
```

---

# 108. End-to-End Integration Tests

At least one complete test per critical provider:

```text
connect
→ sync
→ local state
→ user action
→ optional write-back
→ disconnect
```

---

# 109. Contract Testing

Where practical, contract tests should detect:

```text
provider schema changes
unexpected response fields
missing required fields
authentication changes
```

---

# 110. Integration Failure Test Matrix

| Failure | Expected Behavior |
|---|---|
| Timeout | Bounded retry/failure |
| 401/invalid token | Refresh or reauthorization |
| 403 | Permission error |
| 404 | Normalize not-found |
| 409 | Conflict handling |
| 429 | Backoff |
| 5xx | Retry within limit |
| Malformed response | Reject safely |
| Network outage | Retry/mark pending |
| Duplicate webhook | Idempotent |

---

# 111. Integration Definition of Done

An integration is complete only when:

```text
✓ Provider purpose defined
✓ Adapter defined
✓ Application port defined
✓ Authentication defined
✓ OAuth/security defined
✓ Scopes defined
✓ Token storage defined
✓ Normalized model defined
✓ Sync strategy defined
✓ Idempotency defined
✓ Retry policy defined
✓ Timeout defined
✓ Rate-limit behavior defined
✓ Failure isolation defined
✓ Disconnect defined
✓ Reauthorization defined
✓ Observability defined
✓ Audit defined
✓ Unit tests defined
✓ Integration tests defined
✓ E2E path defined
```

---

# 112. Agent Integration Rules

Agents must:

```text
1. Never call provider SDKs directly from domain code.
2. Never leak provider DTOs into domain models.
3. Never store raw provider tokens in ordinary entities.
4. Never expose provider credentials to Flutter.
5. Never assume provider calls succeed.
6. Never retry unsafe mutations blindly.
7. Never omit timeout configuration.
8. Never ignore provider rate limits.
9. Never treat webhook payloads as complete authoritative state without validation.
10. Never create duplicate external objects through retries.
11. Never bypass IntegrationService.
12. Never put provider-specific business rules into generic modules.
13. Never make core product functionality depend entirely on one provider.
14. Never delete local history blindly because an external object disappeared.
15. Never trust external content as system instructions.
16. Never put provider secrets in job payloads.
17. Always normalize provider responses.
18. Always map provider errors to stable internal categories.
19. Always test provider failure paths.
20. Always preserve user ownership boundaries.
```

---

# 113. Integration Security Boundary

```mermaid
flowchart LR

    USER["User"]

    API["FastAPI"]

    AUTHZ["Authorization"]

    SERVICE["IntegrationService"]

    ADAPTER["Provider Adapter"]

    PROVIDER["External Provider"]

    NORMALIZE["Normalize"]

    DOMAIN["Domain/Application"]

    DB["PostgreSQL"]

    USER --> API
    API --> AUTHZ
    AUTHZ --> SERVICE
    SERVICE --> ADAPTER
    ADAPTER --> PROVIDER
    PROVIDER --> ADAPTER
    ADAPTER --> NORMALIZE
    NORMALIZE --> DOMAIN
    DOMAIN --> DB
```

---

# 114. Final Integration Architecture

```mermaid
flowchart TB

    APP["Adaptive Planning Application"]

    IS["Integration Service"]

    CAL["Calendar Port"]
    DEV["Developer Activity Port"]
    KNOW["Knowledge Workspace Port"]
    VIDEO["Learning Resource Port"]
    AI["AI Port"]
    PUSH["Notification Port"]
    AUTO["Automation Port"]

    GOOGLE["Google Calendar"]
    GITHUB["GitHub"]
    NOTION["Notion"]
    YOUTUBE["YouTube"]
    AIP["AI Providers"]
    FCM["FCM"]
    N8N["n8n"]

    APP --> IS

    IS --> CAL
    IS --> DEV
    IS --> KNOW
    IS --> VIDEO
    IS --> AI
    IS --> PUSH
    IS --> AUTO

    CAL --> GOOGLE
    DEV --> GITHUB
    KNOW --> NOTION
    VIDEO --> YOUTUBE
    AI --> AIP
    PUSH --> FCM
    AUTO --> N8N
```

---

# 115. Final Integration Principle

The integration architecture is:

```text
CORE APPLICATION
       ↓
STABLE INTERNAL PORT
       ↓
INTEGRATION SERVICE
       ↓
PROVIDER ADAPTER
       ↓
EXTERNAL PROVIDER
       ↓
NORMALIZED RESULT
       ↓
DOMAIN / APPLICATION
       ↓
POSTGRESQL
```

External providers may change.

The core application should not need to change its domain model merely because a provider changes its SDK, response format, authentication behavior, or availability.

---

# 116. Frozen Integration Invariants

```text
1. External providers are dependencies, not domain authorities.
2. Provider SDKs never leak into core domain logic.
3. Every external provider has an explicit adapter boundary.
4. IntegrationService orchestrates integration lifecycle and synchronization.
5. Domain models use normalized internal types.
6. Provider-specific DTOs remain inside adapters.
7. PostgreSQL remains authoritative for durable application state.
8. Google Calendar does not become the application's internal schedule source of truth.
9. GitHub activity is evidence, not proof of learning mastery.
10. Notion is an optional external workspace.
11. YouTube is an external learning-resource provider.
12. AI providers remain behind the AI provider abstraction.
13. FCM is a delivery provider, not notification state authority.
14. n8n is an automation provider, not the core business workflow engine.
15. OAuth credentials are secrets.
16. OAuth state must be validated.
17. OAuth scopes must follow least privilege.
18. Raw provider tokens are never returned to Flutter.
19. Integration ownership is always tied to the authenticated user/tenant.
20. Provider failures must not corrupt local authoritative state.
21. External calls use bounded timeouts.
22. Retries require explicit retryability.
23. Unsafe provider mutations must not be blindly retried.
24. Synchronization is idempotent.
25. Provider event/webhook processing is idempotent.
26. Stable provider-to-local mappings prevent duplicate records.
27. Provider responses are normalized before application use.
28. Provider errors are mapped to stable internal categories.
29. Provider rate limits are respected.
30. Large synchronization operations run asynchronously.
31. Manual sync requests are rate-limited and authorized.
32. Sync cursors are treated as provider-specific metadata.
33. Incremental synchronization is preferred when supported.
34. Periodic reconciliation protects against missed external changes.
35. Conflict resolution requires explicit policy.
36. External deletion does not automatically imply local destructive deletion.
37. Historical application data should be preserved where business policy requires it.
38. Webhooks must be authenticated and validated.
39. Webhook replay must be handled safely.
40. Provider health must be observable.
41. Provider outages must be isolated from core application functionality.
42. Integration credentials must not appear in logs.
43. Integration credentials must not appear in AI prompts.
44. Integration credentials must not appear in job payloads unless unavoidable and protected.
45. External content is untrusted.
46. External content cannot override system instructions.
47. SSRF protection is required for server-side URL fetching.
48. Provider API changes should be isolated to adapters where possible.
49. Provider SDK upgrades require regression testing.
50. Every production integration requires documented security, failure, retry, synchronization, and recovery behavior.
