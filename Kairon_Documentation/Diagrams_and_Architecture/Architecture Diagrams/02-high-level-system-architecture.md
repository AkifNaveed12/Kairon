# 02 — High-Level System Architecture

## Adaptive Personal Planning System

**Document type:** Architecture — High-Level System Architecture  
**Diagram ID:** A02  
**Status:** Baseline architecture  
**Depends on:** `01-system-context.md`  
**Purpose:** Define the major internal layers, modules, data flows, infrastructure services, trust boundaries, and dependency direction of the Adaptive Personal Planning System.

---

# 1. Purpose

This document expands the system-context diagram into the first meaningful internal architecture view.

It answers:

> **How are the major parts of the system organized, and how do they communicate?**

This is intentionally higher-level than the low-level backend architecture.

It defines:

- client architecture
- API boundary
- application/domain modules
- scheduler boundary
- AI boundary
- integration boundary
- persistence
- storage
- background processing
- notifications
- caching
- observability
- external providers
- dependency direction
- trust boundaries
- synchronous vs asynchronous communication

It does **not** define individual classes, database columns, API endpoints, or implementation-level functions. Those belong to later documents.

---

# 2. Relationship to A01

`01-system-context.md` defines:

```text
Who interacts with the system?
What is inside the system?
What is outside the system?
```

This document defines:

```text
How the internal system is organized.
```

The architecture here must remain consistent with A01.

If a future architectural decision changes a major system boundary, both documents must be reviewed together.

---

# 3. Architectural Style

The initial system uses a:

> **Modular monolith architecture with a mobile-first Flutter client and a stateless FastAPI backend.**

The system is intentionally **not** starting as a microservice architecture.

The backend is divided into strong logical modules while remaining deployable as one application.

Conceptually:

```text
Flutter
   ↓
FastAPI
   ↓
Application / Domain Modules
   ↓
Shared Infrastructure
   ↓
PostgreSQL / Storage / External Providers
```

This provides:

- clear boundaries
- simpler deployment
- simpler local development
- transactional consistency
- easier debugging
- lower operational complexity
- easier team development
- future extraction possibilities if a real scaling boundary appears

Microservices must not be introduced merely because separate modules exist.

---

# 4. High-Level Architecture Diagram

```mermaid
flowchart TB

    %% =========================================================
    %% CLIENT
    %% =========================================================

    subgraph CLIENT["Client Layer"]
        direction TB

        UI["Flutter Application<br/>Screens • Widgets • Navigation • Theme"]
        STATE["Client State<br/>Feature State • Session • UI State"]
        LOCAL["Local Persistence / Cache<br/>Offline-aware data • Local preferences"]
        API_CLIENT["API Client<br/>HTTPS • Auth Headers • Serialization"]
        NOTIFY_CLIENT["Notification Client<br/>Push • Local Notifications"]

        UI --> STATE
        STATE --> API_CLIENT
        STATE --> LOCAL
        NOTIFY_CLIENT --> STATE
    end

    %% =========================================================
    %% API / EDGE
    %% =========================================================

    subgraph EDGE["Application Edge"]
        direction TB

        HTTPS["HTTPS / API Boundary"]
        AUTH_MW["Authentication & Authorization"]
        VALIDATION["Request Validation<br/>Pydantic / Input Limits"]
        RATE["Rate Limiting / Abuse Controls"]
        ERRORS["Error Handling / Request IDs"]

        HTTPS --> AUTH_MW
        AUTH_MW --> VALIDATION
        VALIDATION --> RATE
        RATE --> ERRORS
    end

    %% =========================================================
    %% APPLICATION
    %% =========================================================

    subgraph APP["FastAPI Application — Modular Monolith"]
        direction TB

        ROUTERS["API Routers<br/>Thin transport layer"]

        subgraph CORE["Core Domain Modules"]
            direction LR

            PROFILE["Profile / Preferences"]
            GOALS["Goals"]
            ROADMAPS["Roadmaps"]
            RESOURCES["Resources"]
            TASKS["Tasks"]
            AVAILABILITY["Availability / Fixed Commitments"]
            CALENDAR["Calendar / Schedule"]
            TARGETS["Weekly Targets"]
            PROGRESS["Progress / Activity"]
            NOTIFICATIONS["Notifications"]
        end

        subgraph INTELLIGENCE["Planning & Intelligence"]
            direction LR

            SCHEDULER["Scheduler<br/>Planning • Allocation • Validation"]
            RESCHEDULER["Dynamic Rescheduling"]
            AI_ORCH["AI Orchestration"]
        end

        subgraph INTEGRATION["Integration Boundary"]
            direction LR

            GOOGLE["Google Calendar Adapter"]
            GH["GitHub Adapter"]
            NOTION["Notion Adapter"]
            YT["YouTube Adapter"]
        end

        subgraph PLATFORM["Platform Services"]
            direction LR

            FILES["File Processing"]
            JOBS["Background Job Orchestration"]
            AUDIT["Audit Logging"]
        end

        ROUTERS --> PROFILE
        ROUTERS --> GOALS
        ROUTERS --> ROADMAPS
        ROUTERS --> RESOURCES
        ROUTERS --> TASKS
        ROUTERS --> AVAILABILITY
        ROUTERS --> CALENDAR
        ROUTERS --> TARGETS
        ROUTERS --> PROGRESS
        ROUTERS --> NOTIFICATIONS

        TASKS --> SCHEDULER
        CALENDAR --> SCHEDULER
        AVAILABILITY --> SCHEDULER
        GOALS --> SCHEDULER
        ROADMAPS --> SCHEDULER
        TARGETS --> SCHEDULER
        PROGRESS --> RESCHEDULER

        SCHEDULER --> CALENDAR
        RESCHEDULER --> SCHEDULER

        AI_ORCH --> GOALS
        AI_ORCH --> ROADMAPS
        AI_ORCH --> TASKS
        AI_ORCH --> SCHEDULER

        GOOGLE --> CALENDAR
        GH --> PROGRESS
        NOTION --> RESOURCES
        YT --> RESOURCES

        FILES --> AI_ORCH
        JOBS --> AI_ORCH
        JOBS --> GOOGLE
        JOBS --> GH
        JOBS --> NOTION
        JOBS --> YT
        JOBS --> NOTIFICATIONS

        PROFILE --> AUDIT
        GOALS --> AUDIT
        ROADMAPS --> AUDIT
        TASKS --> AUDIT
        CALENDAR --> AUDIT
        AI_ORCH --> AUDIT
        INTEGRATION --> AUDIT
    end

    %% =========================================================
    %% SHARED INFRASTRUCTURE
    %% =========================================================

    subgraph INFRA["Shared Infrastructure"]
        direction TB

        REPOSITORIES["Repository / Data Access Layer"]
        DB[("Supabase PostgreSQL<br/>Primary Product Source of Truth")]
        STORAGE["Supabase Storage<br/>Private Files"]
        AUTH["Supabase Auth<br/>Identity / Sessions"]
        CACHE["Redis — Optional<br/>Cache / Rate Limits / Coordination"]
        WORKER["Worker Runtime / Background Processing"]
        OBS["Observability<br/>Logs • Metrics • Errors • Traces"]
    end

    %% =========================================================
    %% EXTERNAL
    %% =========================================================

    subgraph EXTERNAL["External Providers"]
        direction LR

        LLM["LLM / Vision / Speech Providers"]
        GCAL["Google Calendar"]
        GITHUB["GitHub"]
        NOTION_EXT["Notion"]
        YOUTUBE["YouTube"]
        N8N["n8n Automation"]
        FCM["Firebase Cloud Messaging"]
    end

    %% =========================================================
    %% CLIENT → EDGE
    %% =========================================================

    API_CLIENT -->|"HTTPS / JSON"| HTTPS
    HTTPS --> ROUTERS

    %% =========================================================
    %% AUTH
    %% =========================================================

    AUTH_MW -->|"Identity verification"| AUTH
    API_CLIENT -.->|"Session / token"| AUTH

    %% =========================================================
    %% APP → DATA ACCESS
    %% =========================================================

    CORE --> REPOSITORIES
    INTELLIGENCE --> REPOSITORIES
    INTEGRATION --> REPOSITORIES
    PLATFORM --> REPOSITORIES

    REPOSITORIES --> DB

    FILES --> STORAGE

    %% =========================================================
    %% CACHE
    %% =========================================================

    ROUTERS -.->|"Only where justified"| CACHE
    JOBS -.->|"Only where justified"| CACHE

    %% =========================================================
    %% BACKGROUND
    %% =========================================================

    JOBS --> WORKER
    WORKER --> AI_ORCH
    WORKER --> INTEGRATION
    WORKER --> NOTIFICATIONS
    WORKER --> REPOSITORIES

    %% =========================================================
    %% AI
    %% =========================================================

    AI_ORCH -->|"Validated server-side requests"| LLM

    %% =========================================================
    %% EXTERNAL INTEGRATIONS
    %% =========================================================

    GOOGLE --> GCAL
    GH --> GITHUB
    NOTION --> NOTION_EXT
    YT --> YOUTUBE

    ROUTERS -->|"Controlled automation API"| N8N
    N8N -->|"Approved callback / workflow"| ROUTERS

    NOTIFICATIONS --> FCM
    FCM --> NOTIFY_CLIENT

    %% =========================================================
    %% OBSERVABILITY
    %% =========================================================

    EDGE -.-> OBS
    APP -.-> OBS
    WORKER -.-> OBS
```

---

# 5. Architectural Layers

The system is divided into the following conceptual layers:

```text
1. Client Layer
2. Application Edge
3. Application/API Layer
4. Domain Modules
5. Intelligence Layer
6. Integration Layer
7. Platform Services
8. Persistence / Infrastructure
9. External Providers
10. Observability
```

The layers are logical boundaries.

They do not necessarily mean separate deployments.

---

# 6. Layer 1 — Flutter Client

The Flutter client is the user-facing application.

Major responsibilities:

```text
UI
Navigation
User interaction
Local presentation state
Authentication presentation
Offline-aware UX
Local cache
Notification handling
API communication
```

The Flutter client should not own server-side business authority.

---

## 6.1 Flutter responsibilities

The client may:

- display data
- collect input
- perform local validation
- manage transient UI state
- cache approved data
- queue offline-safe operations where designed
- render loading/error/empty states
- display scheduler results
- request scheduler operations
- display AI proposals
- request user confirmation
- receive notifications

The client must not independently decide authoritative schedule state.

---

# 7. Layer 2 — Application Edge

The application edge sits between the client and the internal application.

Conceptually:

```text
Flutter
  ↓
HTTPS
  ↓
Authentication
  ↓
Authorization
  ↓
Validation
  ↓
Rate Limiting
  ↓
Application Router
```

Responsibilities include:

- authentication context
- authorization context
- request validation
- payload limits
- rate limiting
- request IDs
- consistent error handling
- security headers where applicable
- CORS where applicable
- observability hooks

The edge must fail closed for protected operations.

---

# 8. Layer 3 — FastAPI Application

FastAPI is the application's primary API boundary.

Routers should remain thin.

Conceptually:

```text
Router
  ↓
Schema Validation
  ↓
Service / Domain Operation
  ↓
Repository / Integration
  ↓
Persistence / Provider
```

A router must not become a large business-logic file.

---

# 9. Layer 4 — Core Domain Modules

The core product modules are:

```text
Profile
Goals
Roadmaps
Resources
Tasks
Availability
Calendar / Schedule
Weekly Targets
Progress / Activity
Notifications
```

Each module should have a clear ownership boundary.

A module owns its business rules and coordinates with other modules through defined service/domain interfaces.

---

# 10. Profile / Preferences Module

Responsible for:

- user profile
- planning preferences
- preferred working periods
- personalization settings
- notification preferences
- application preferences

It must not directly manipulate unrelated domain state.

---

# 11. Goals Module

Responsible for:

- goal creation
- goal updates
- goal deadlines
- goal status
- goal metadata
- goal progress relationships

Goals provide strategic intent.

They do not directly become schedule blocks.

The scheduler consumes validated goal/task context.

---

# 12. Roadmaps Module

Responsible for:

- roadmap creation
- roadmap structure
- roadmap items
- ordering
- relationships to goals
- progress context

Roadmaps describe:

> **What needs to happen.**

They do not directly determine:

> **When it happens.**

Scheduling remains the scheduler's responsibility.

---

# 13. Resources Module

Responsible for:

- learning/resource metadata
- resource types
- resource references
- resource relationships
- optional external resource integrations

Resources may be associated with:

```text
Goals
Roadmaps
Roadmap items
Tasks
```

The resource module must not become a general-purpose content management system unless explicitly required.

---

# 14. Tasks Module

Tasks represent actionable work.

Relevant information may include:

```text
Task
Goal
Roadmap item
Resource
Priority
Deadline
Estimated effort
Remaining effort
Dependencies
Status
Completion
```

Tasks are one of the primary inputs to the scheduler.

---

# 15. Availability / Fixed Commitments Module

This module represents time constraints.

Examples:

```text
University classes
Work
Meetings
Sleep
Travel
Recurring commitments
User-defined unavailable periods
```

The distinction is critical:

```text
Fixed commitment
    = hard scheduling constraint

Preference
    = soft scheduling preference
```

The scheduler must respect hard constraints.

---

# 16. Calendar / Schedule Module

This module owns application schedule state.

It manages:

```text
Calendar events
Schedule blocks
Scheduled task sessions
Fixed commitments
Schedule metadata
```

It receives decisions from the scheduler.

The scheduler calculates.

The calendar/schedule module persists and exposes the resulting schedule.

---

# 17. Weekly Targets Module

Weekly targets represent medium-term workload intentions.

Examples:

```text
Study 10 hours
Complete 5 tasks
Finish roadmap milestone
Practice DSA 4 times
```

Targets can influence scheduling.

They are not equivalent to fixed calendar events.

---

# 18. Progress / Activity Module

This module records what actually happened.

Examples:

```text
Task completed
Task partially completed
Task skipped
Actual duration
Session started
Session ended
Activity evidence
Progress update
```

This is essential for adaptive planning.

The system compares:

```text
planned
vs
actual
```

and uses the result for future scheduling.

---

# 19. Notification Module

The notification module owns application-level notification intent.

It determines:

```text
What should be notified?
When should it be notified?
Which user preference applies?
Which delivery channel is appropriate?
```

Delivery may be delegated to:

```text
FCM
Local Flutter notifications
```

The notification provider is not the owner of application state.

---

# 20. Layer 5 — Planning and Intelligence

The intelligence layer contains:

```text
Scheduler
Dynamic Rescheduler
AI Orchestration
```

These are intentionally separated.

---

# 21. Scheduler

The scheduler is a domain authority for schedule generation.

High-level flow:

```text
Planning Context
      ↓
Hard Constraints
      ↓
Task Prioritization
      ↓
Slot Suitability
      ↓
Allocation
      ↓
Validation
      ↓
Schedule
```

The scheduler must remain deterministic for equivalent inputs unless a documented later design intentionally introduces stochastic behavior.

---

# 22. Dynamic Rescheduler

Dynamic rescheduling reacts to changes such as:

```text
Missed task
Partial completion
New task
Deadline changed
Availability changed
Fixed event added
Actual duration differs from estimate
```

Conceptually:

```text
Actual Event
     ↓
Progress Update
     ↓
Planning Context Refresh
     ↓
Constraint Revalidation
     ↓
Selective Recalculation
     ↓
New Schedule
```

The system should avoid unnecessarily regenerating the entire plan when only a small affected region needs recalculation.

---

# 23. AI Orchestration

AI is an internal capability boundary.

It may perform:

```text
Natural-language understanding
Structured extraction
Voice processing
Vision/OCR processing
Roadmap extraction
Planning assistance
Explanation generation
```

AI output must pass through validation.

The high-level contract is:

```text
Input
 ↓
AI
 ↓
Structured Output
 ↓
Schema Validation
 ↓
Domain Validation
 ↓
User Confirmation if required
 ↓
Persistent State
```

AI must not bypass the domain layer.

---

# 24. Layer 6 — Integration Layer

External services must be isolated behind integration adapters/services.

Examples:

```text
GoogleCalendarAdapter
GitHubAdapter
NotionAdapter
YouTubeAdapter
```

This prevents provider-specific API details from spreading through the domain.

Conceptually:

```text
Domain
  ↓
Integration Service
  ↓
Provider Adapter
  ↓
External API
```

The domain should depend on application-level integration contracts rather than provider-specific implementation details.

---

# 25. Google Calendar Integration

Responsibilities may include:

```text
OAuth
Calendar read
Event import
Event synchronization
Provider IDs
Sync state
Conflict handling
Retry
```

Google Calendar does not become the application's core source of truth.

---

# 26. GitHub Integration

GitHub activity may be used as supplemental evidence.

Examples:

```text
Commit activity
Repository activity
Contribution signals
```

Do not interpret activity as automatic proof of task completion.

---

# 27. Notion Integration

Notion can provide approved external resource/content synchronization.

Keep provider-specific logic inside the integration boundary.

---

# 28. YouTube Integration

YouTube may provide resource discovery and metadata.

It must not become a core planning authority.

---

# 29. Layer 7 — Platform Services

Platform services support the application without becoming domain authorities.

They include:

```text
File Processing
Background Jobs
Audit Logging
```

Additional infrastructure services may be introduced later if justified.

---

# 30. File Processing

File processing handles approved uploads such as:

```text
PDF
Image
Timetable
```

The pipeline is conceptually:

```text
Upload
 ↓
Authorization
 ↓
File Validation
 ↓
Private Storage
 ↓
Processing
 ↓
Structured Extraction
 ↓
Validation
 ↓
User Confirmation
 ↓
Domain State
```

Files must not be trusted simply because they came from the authenticated user.

---

# 31. Background Jobs

Background jobs are used when an operation is:

- slow
- expensive
- externally dependent
- retryable
- not required to complete within the initial request

Examples:

```text
AI extraction
Timetable processing
External synchronization
Notifications
Analytics
Periodic maintenance
```

The exact queue technology is intentionally deferred.

---

# 32. Audit Logging

Audit logging captures important security and state-changing events.

Examples:

```text
Authentication-related events
Permission-sensitive operations
Critical state changes
Integration connection changes
AI-assisted state changes
Administrative actions
```

Audit logs should not contain unnecessary sensitive information.

---

# 33. Layer 8 — Persistence

## PostgreSQL

Supabase PostgreSQL is the primary persistent source of truth.

All core product state ultimately depends on it.

Examples:

```text
Users / profiles
Goals
Roadmaps
Resources
Tasks
Dependencies
Availability
Calendar events
Schedule blocks
Weekly targets
Progress
Activities
Notifications
Integrations
AI interactions
Audit logs
```

The exact physical schema is defined later by the database documents.

---

# 34. Repository / Data Access Layer

The application should not scatter raw database queries throughout routers and UI-facing services.

Conceptually:

```text
Service
  ↓
Repository
  ↓
Database
```

Repositories own data-access mechanics.

Services own business rules.

---

# 35. Supabase Auth

Supabase Auth provides identity/session capabilities.

The application must still enforce authorization.

Authentication answers:

> Who is this user?

Authorization answers:

> Is this user allowed to perform this operation on this resource?

Both are required.

---

# 36. Supabase Storage

Storage is used for private user files.

Application authorization must determine who may access the file.

Do not expose private storage objects through unrestricted public URLs.

Use appropriate private access/signed access mechanisms where required.

---

# 37. Redis

Redis is optional.

Potential uses:

```text
Caching
Rate limiting
Short-lived state
Coordination
```

Redis must not replace PostgreSQL as the persistent source of truth.

Do not introduce Redis simply because the system is "production grade."

Introduce it when measured or clearly established requirements justify it.

---

# 38. Layer 9 — External Providers

External systems include:

```text
AI providers
Google Calendar
GitHub
Notion
YouTube
n8n
FCM
```

Every external provider must be considered unreliable.

Possible failures include:

```text
timeout
rate limit
authentication failure
provider outage
malformed response
partial response
quota exhaustion
API version change
```

The application must fail gracefully.

External failure must not corrupt core product state.

---

# 39. n8n Boundary

n8n is an automation system.

It can coordinate:

```text
Scheduled automation
External workflows
Notifications
Integration actions
Operational workflows
```

But core business rules remain inside the application.

Bad:

```text
n8n
 ↓
direct database mutation
```

Preferred:

```text
n8n
 ↓
authenticated application API
 ↓
domain validation
 ↓
database
```

---

# 40. Notification Flow

High-level:

```text
Application Event
      ↓
Notification Service
      ↓
Background Job where appropriate
      ↓
FCM / Local Notification
      ↓
Flutter
```

Notification failure must not change whether the underlying task/event actually exists.

---

# 41. Observability

Observability is cross-cutting.

Relevant components:

```text
Flutter
FastAPI
Workers
Integrations
Database operations
Scheduler
AI
```

may emit:

```text
structured logs
metrics
errors
request IDs
timing information
```

Sensitive data must be minimized.

Observability systems should not be required for core correctness.

---

# 42. Synchronous vs Asynchronous Operations

A major architectural distinction:

## Synchronous

Suitable for operations requiring immediate response:

```text
Read task
Create simple task
Update profile
Read dashboard
Read schedule
Mark task complete
```

## Asynchronous

Suitable for operations that are expensive or externally dependent:

```text
AI extraction
Timetable processing
Large synchronization
Bulk imports
Notification batches
Analytics
Long-running processing
```

The exact classification is determined per feature.

---

# 43. Primary Data Flow

The standard request path is:

```text
Flutter
  ↓
HTTPS
  ↓
Authentication
  ↓
Authorization
  ↓
Validation
  ↓
Router
  ↓
Application Service
  ↓
Repository
  ↓
PostgreSQL
  ↓
Response
  ↓
Flutter
```

For business operations:

```text
Router
  ↓
Service
  ↓
Domain Rule
  ↓
Repository
  ↓
Database
```

---

# 44. Scheduler Data Flow

```text
Flutter / Trigger
       ↓
FastAPI
       ↓
Planning Context Builder
       ↓
Tasks
Goals
Roadmaps
Availability
Fixed Events
Deadlines
Dependencies
Preferences
Weekly Targets
Progress
       ↓
Hard Constraint Validation
       ↓
Task Prioritization
       ↓
Slot Allocation
       ↓
Schedule Validation
       ↓
Persistence
       ↓
Flutter
```

---

# 45. AI Data Flow

```text
Flutter / File / Voice
          ↓
FastAPI
          ↓
Input Validation
          ↓
AI Orchestration
          ↓
External AI Provider
          ↓
Structured Output
          ↓
Schema Validation
          ↓
Domain Validation
          ↓
User Confirmation where required
          ↓
Application Service
          ↓
PostgreSQL
```

No direct:

```text
LLM → Database
```

relationship is permitted.

---

# 46. External Integration Data Flow

```text
Application Domain
       ↓
Integration Service
       ↓
Provider Adapter
       ↓
External Provider
       ↓
Normalized Result
       ↓
Validation
       ↓
Domain Service
       ↓
PostgreSQL
```

Provider-specific response formats should not leak throughout the domain.

---

# 47. File Processing Data Flow

```text
Flutter
  ↓
Upload Request
  ↓
Authentication / Authorization
  ↓
File Validation
  ↓
Private Storage
  ↓
Background Processing
  ↓
OCR / Vision / Parsing
  ↓
Structured Result
  ↓
Validation
  ↓
User Confirmation
  ↓
Application State
```

---

# 48. Dependency Direction

The preferred dependency direction is:

```text
Presentation
    ↓
Application
    ↓
Domain
    ↓
Infrastructure Abstractions
    ↓
Infrastructure Implementations
```

For the backend:

```text
Router
  ↓
Service
  ↓
Repository / Adapter
  ↓
Infrastructure
```

Avoid reverse dependencies such as:

```text
Repository
  ↓
Router
```

or:

```text
Database model
  ↓
Flutter UI
```

---

# 49. Domain Independence

The core domain should not become tightly coupled to:

- Flutter
- a particular AI provider
- Google Calendar
- GitHub
- Notion
- YouTube
- n8n
- Redis
- a specific deployment provider

This allows infrastructure to change without rewriting the product's core logic.

---

# 50. Security Boundaries

Major boundaries include:

```text
User Device
      ↓
Internet / HTTPS
      ↓
API Boundary
      ↓
Authenticated Application
      ↓
Domain
      ↓
Persistence / External Providers
```

At each boundary:

```text
Authenticate
Authorize
Validate
Limit
Observe
Fail safely
```

---

# 51. Multi-Tenant Isolation

The application is logically multi-tenant.

A user's records must not become visible or mutable by another user.

Isolation must be enforced through multiple layers where appropriate:

```text
Authentication
      ↓
Application Authorization
      ↓
Resource Ownership
      ↓
Database RLS
```

Never rely solely on a client-provided `user_id`.

The authenticated identity must be the basis for ownership checks.

---

# 52. Error Handling

Errors should follow:

```text
External/Client Error
        ↓
Validated Application Error
        ↓
Consistent Error Response
        ↓
Request ID
        ↓
Structured Log
```

Do not expose:

- stack traces
- SQL statements
- secrets
- provider credentials
- internal file paths
- unnecessary infrastructure details

to clients.

---

# 53. Failure Isolation

A failure in one external capability should not unnecessarily break the core application.

Examples:

```text
Google Calendar unavailable
    ↓
Core planning still works
```

```text
YouTube unavailable
    ↓
Existing resources still work
```

```text
AI provider unavailable
    ↓
Manual planning still works
```

```text
FCM unavailable
    ↓
Underlying schedule/task state remains correct
```

This is a major production-readiness requirement.

---

# 54. Scalability Strategy

The initial architecture is designed to scale vertically first and horizontally when needed.

FastAPI should remain as stateless as practical.

Persistent state belongs in:

```text
PostgreSQL
Storage
approved external systems
```

rather than local application memory.

This allows multiple backend instances to serve requests without depending on local process state.

---

# 55. Horizontal Scaling Model

Conceptually:

```text
                 Load Balancer / Platform
                         │
          ┌──────────────┼──────────────┐
          ▼              ▼              ▼
      FastAPI #1      FastAPI #2      FastAPI #3
          │              │              │
          └──────────────┼──────────────┘
                         ▼
                    PostgreSQL
```

Background workers can similarly scale independently if actual workload requires it.

---

# 56. Performance Principles

The architecture should prevent common performance problems:

```text
No unbounded queries
No N+1 data access
No huge synchronous requests
No unnecessary polling
No expensive AI work inside normal request paths
No unnecessary database round trips
No blind caching
No oversized mobile payloads
```

Measure before introducing additional infrastructure.

---

# 57. Caching Principles

Caching may exist at multiple levels:

```text
Flutter local cache
        ↓
Optional Redis
        ↓
PostgreSQL
```

But cache ownership and invalidation must be explicit.

Never blindly cache mutable security-sensitive data.

Never treat stale cache as authoritative for critical state.

---

# 58. API Contract Principle

The Flutter client and backend communicate through explicit API contracts.

The contract should define:

```text
Request
Response
Validation
Errors
Authentication
Authorization expectations
Pagination
Filtering
Sorting
Idempotency where applicable
```

The API specification is the authoritative detailed contract.

---

# 59. Team Development Boundaries

The high-level architecture supports parallel development.

Conceptually:

```text
Frontend Team
    ↓
Flutter

Backend Team
    ↓
FastAPI / Domain / Database

Intelligence / Automation
    ↓
Scheduler / AI / Integrations / n8n
```

But all teams must follow the same:

```text
Architecture
API contracts
Database schema
Design system
Testing gates
Git workflow
```

---

# 60. Git / Environment Relationship

The engineering workflow is:

```text
feature/*
    ↓
test
    ↓
dev
    ↓
main
```

Conceptual environment mapping:

```text
feature/*
    ↓
Developer local environment

test
    ↓
Integration / automated validation

dev
    ↓
Staging / manual system validation

main
    ↓
Production
```

The exact CI/CD implementation belongs to the later DevOps diagrams.

---

# 61. What This Diagram Does Not Decide

This architecture intentionally does not freeze:

- exact Flutter state-management package
- exact queue implementation
- exact Redis deployment
- exact worker framework
- exact AI provider/model
- exact hosting provider
- exact monitoring vendor
- exact API route names
- exact SQL schema
- exact scheduler algorithm
- exact OR-Tools integration point

Those should be decided in their corresponding architecture/design documents.

---

# 62. Future Extraction Boundaries

Although the initial system is a modular monolith, some boundaries may later become independent services if real operational needs justify it.

Potential future extraction candidates:

```text
AI Processing
Background Jobs
Notification Processing
Integration Synchronization
Analytics
Scheduler
```

Do not extract them prematurely.

A future extraction must be based on:

- measured load
- deployment independence
- scaling needs
- failure isolation
- team ownership
- operational justification

not architectural fashion.

---

# 63. Agent Context Rules

An AI coding agent should use this document to understand:

### Where UI belongs

```text
Flutter
```

### Where API transport belongs

```text
FastAPI routers
```

### Where business logic belongs

```text
Application/domain services
```

### Where persistence belongs

```text
Repositories → PostgreSQL
```

### Where schedule decisions belong

```text
Scheduler
```

### Where AI processing belongs

```text
AI Orchestration
```

### Where provider-specific code belongs

```text
Integration adapters
```

### Where expensive asynchronous work belongs

```text
Background jobs/workers
```

This prevents responsibility leakage.

---

# 64. Agent Must Not Infer These Incorrectly

The following assumptions are prohibited:

```text
"AI can directly modify the database."
```

Incorrect.

```text
"Flutter can directly access PostgreSQL."
```

Incorrect.

```text
"n8n owns scheduling."
```

Incorrect.

```text
"Google Calendar is the application's source of truth."
```

Incorrect.

```text
"Redis stores permanent product state."
```

Incorrect.

```text
"Every module must become a microservice."
```

Incorrect.

```text
"The API router can contain all business logic."
```

Incorrect.

---

# 65. High-Level Architecture Summary

```text
                    USER
                      │
                      ▼
              ┌───────────────┐
              │ FLUTTER CLIENT│
              └───────┬───────┘
                      │ HTTPS
                      ▼
              ┌───────────────┐
              │ FASTAPI EDGE  │
              │ Auth / Valid. │
              └───────┬───────┘
                      │
                      ▼
       ┌─────────────────────────────────┐
       │       MODULAR MONOLITH          │
       │                                 │
       │ Profile / Goals / Roadmaps      │
       │ Resources / Tasks / Calendar    │
       │ Availability / Progress        │
       │ Notifications                  │
       │                                 │
       │ Scheduler / Rescheduler        │
       │ AI Orchestration               │
       │ Integration Layer              │
       │ Background Jobs                │
       └───────────────┬─────────────────┘
                       │
             ┌─────────┼───────────┐
             ▼         ▼           ▼
       PostgreSQL   Storage      Optional
       Source of    Private       Redis
         Truth       Files
             │
             └──────────┬─────────────┐
                        ▼             ▼
                  External APIs    Observability
```

---

# 66. Architectural North Star

The complete high-level architecture can be summarized as:

> **A mobile-first Flutter client communicates through a secure FastAPI boundary with a modular-monolith application. Core domain modules own product behavior, PostgreSQL remains the persistent source of truth, the scheduler owns schedule decisions, AI provides validated assistance, integrations are isolated behind adapters, expensive work is moved to background processing, and infrastructure remains replaceable wherever practical.**

The system should remain:

```text
Secure
Modular
Testable
Observable
Stateless where practical
Scalable
Maintainable
User-controlled
```

without introducing unnecessary infrastructure or complexity.

---

# 67. Consistency Contract With Future Diagrams

All future architecture, UML, database, workflow, AI, security, and DevOps diagrams must preserve the following high-level dependency model:

```text
Flutter
   ↓
FastAPI
   ↓
Application Services
   ↓
Domain Modules
   ↓
Repositories / Adapters
   ↓
Infrastructure / Providers
```

With cross-cutting capabilities:

```text
Authentication
Authorization
Validation
Security
Observability
Background Processing
```

And core intelligence:

```text
Domain State
     ↓
Scheduler
     ↓
Schedule
     ↓
Execution
     ↓
Progress
     ↓
Rescheduling
```

And AI:

```text
Input
 ↓
AI
 ↓
Structured Output
 ↓
Validation
 ↓
Domain
```

Any later diagram that contradicts these relationships must trigger an architecture review before implementation.

---

# 68. Definition of Done for A02

This document is complete when the development team and AI agents can use it to answer:

```text
✓ What are the major system layers?
✓ What belongs in Flutter?
✓ What belongs in FastAPI?
✓ What belongs in domain modules?
✓ What belongs in the scheduler?
✓ What belongs in AI?
✓ What belongs in integrations?
✓ What belongs in workers?
✓ Where is persistent state stored?
✓ How does data move?
✓ What is synchronous?
✓ What is asynchronous?
✓ Where are trust boundaries?
✓ How is tenant isolation conceptually enforced?
✓ What is the source of truth?
✓ How does the architecture scale?
✓ What dependencies are prohibited?
```

If a lower-level implementation decision is not defined here, it must be decided in the appropriate lower-level document rather than guessed.

---

# 69. Final Rule

> **Keep the architecture simple enough to operate, modular enough to evolve, strict enough to protect boundaries, and explicit enough that both humans and AI agents can understand where every responsibility belongs.**
