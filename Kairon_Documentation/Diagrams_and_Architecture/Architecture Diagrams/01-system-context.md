# 01 — System Context Diagram

## Adaptive Personal Planning System

**Document type:** Architecture — System Context  
**Diagram ID:** A01  
**Status:** Baseline architecture context  
**Purpose:** Define the system boundary, primary actors, major external systems, and high-level relationships before lower-level architecture is designed.

---

## 1. Purpose

This document defines the **highest-level system context** for the Adaptive Personal Planning System.

It answers one question:

> **What is our system, who/what interacts with it, and what information or actions cross the system boundary?**

This diagram intentionally does **not** describe internal classes, database tables, API routes, or individual backend modules. Those are covered by later architecture and UML diagrams.

The system context is the first architectural reference that all later diagrams must remain consistent with.

---

# 2. System Boundary

The system being developed is:

> **Adaptive Personal Planning System**

The production system consists primarily of:

```text
Flutter Mobile Client
        ↓
FastAPI Application Backend
        ↓
Application Domain + Scheduler + AI/Integration Services
        ↓
Persistent Data / Storage / Background Processing
```

External providers remain outside the system boundary.

The application is responsible for:

- user accounts and profiles
- goals
- roadmaps
- resources
- tasks
- availability
- fixed commitments
- calendar/schedule state
- weekly targets
- progress
- activity
- adaptive scheduling
- dynamic rescheduling
- notifications/orchestration
- AI-assisted understanding and proposals
- integration orchestration
- auditability
- authorization
- application business rules

External providers are responsible for their own infrastructure and APIs.

---

# 3. Primary Actor

## User

The user is the primary human actor.

The user can:

- register and authenticate
- configure profile and preferences
- define fixed commitments
- define availability
- create goals
- create or import roadmaps
- attach resources
- create tasks
- define deadlines and priorities
- generate schedules
- execute planned work
- record completion or partial completion
- review progress
- request rescheduling
- provide voice input
- import timetable information
- use AI-assisted planning
- connect external services
- receive notifications
- inspect and approve AI-generated proposals

The user remains the final authority over important personal planning decisions.

AI must not silently modify critical user state without the required validation and confirmation flow.

---

# 4. Internal System

## Adaptive Personal Planning System

The internal product boundary contains:

### Flutter Client

The mobile-first user interface.

Responsibilities include:

- authentication UI
- onboarding
- dashboard
- goals
- roadmaps
- resources
- tasks
- calendar
- schedule views
- progress
- notifications
- profile/settings
- AI interaction UI
- offline-aware presentation
- local state/cache where appropriate

The Flutter client must never contain:

- Supabase service-role credentials
- private provider secrets
- scheduler authority
- unrestricted database access
- sensitive backend credentials

---

## FastAPI Backend

The primary application/API boundary.

Responsibilities include:

- authentication verification
- authorization
- request validation
- business logic orchestration
- domain services
- persistence orchestration
- scheduler orchestration
- AI orchestration
- integration orchestration
- notification orchestration
- audit logging
- background-job submission
- rate limiting and security controls

The backend is the controlled entry point to application business operations.

---

## Scheduler / Planning Intelligence

The scheduler is a core internal subsystem.

It determines schedule decisions from structured application state.

Relevant inputs include:

- tasks
- remaining effort
- priorities
- deadlines
- dependencies
- fixed commitments
- availability
- weekly targets
- user preferences
- previous execution/progress
- existing schedule blocks

The scheduler is deterministic/domain-controlled.

The LLM is **not** the scheduler.

AI may propose or extract structured information, but scheduling decisions must pass through validated application/domain logic.

---

## AI Services

AI services provide assistance rather than unrestricted authority.

Possible capabilities include:

- voice understanding
- speech-to-text orchestration
- timetable extraction
- vision/OCR-assisted document understanding
- roadmap extraction
- planning assistance
- natural-language interaction
- structured information extraction

The AI pipeline follows the principle:

```text
Untrusted Input
      ↓
AI Processing
      ↓
Structured Output
      ↓
Schema Validation
      ↓
Domain Validation
      ↓
User Confirmation where required
      ↓
Application State
```

AI output is treated as untrusted until validated.

---

## Background Processing

Long-running or expensive operations should not unnecessarily block synchronous API requests.

Examples include:

- AI processing
- timetable extraction
- file processing
- external synchronization
- notification processing
- analytics
- scheduled background work

The exact queue/worker technology is an implementation decision covered by later architecture documents.

---

# 5. Primary Data and Infrastructure Services

## Supabase

Supabase is the primary managed data platform.

It provides:

### Supabase Auth

Used for:

- authentication
- session/token management
- identity

### PostgreSQL

The primary application database and source of truth for persistent product state.

### Supabase Storage

Used for private uploaded files such as:

- timetable images
- timetable PDFs
- other approved user files

Files must be protected by appropriate authorization and access policies.

The Flutter application must not receive the Supabase service-role key.

---

## Redis — Optional

Redis is an optional infrastructure component.

It may be introduced for justified use cases such as:

- caching
- rate limiting
- short-lived state
- coordination

It must not become an uncontrolled second source of truth for persistent application state.

Redis is introduced only after the actual performance/coordination requirement is established.

---

# 6. External AI / ML Providers

The system may connect to external AI providers for:

- LLM inference
- vision inference
- speech-to-text
- other AI capabilities

The application owns:

- provider abstraction
- request validation
- data minimization
- timeout handling
- retry policy
- structured output validation
- prompt/injection defenses
- error handling
- auditability where appropriate

Provider credentials must remain server-side.

The Flutter client must never directly receive private provider API keys.

---

# 7. Google Calendar

Google Calendar is an optional external integration.

It may be used for:

- importing calendar events
- synchronizing schedule information
- exporting application schedule blocks where explicitly supported
- detecting external fixed commitments

The application must maintain provider identifiers and synchronization state.

Google Calendar remains an external system and is not the primary source of truth for the application's core planning model.

The application's PostgreSQL database remains the product source of truth.

---

# 8. GitHub

GitHub is an optional external integration.

It may provide activity signals such as:

- commits
- repository activity
- contribution information

GitHub activity is treated as **evidence of activity**, not proof of learning or task completion.

The application must not automatically infer educational success merely from GitHub activity.

---

# 9. Notion

Notion is an optional integration.

It may support:

- resource/reference synchronization
- selected planning or content synchronization
- user-approved external data exchange

Notion is not the application's primary database.

---

# 10. YouTube

YouTube is an optional resource-related integration.

It may support:

- resource discovery
- video metadata
- learning-resource references

The application stores only the information required by its product use case.

---

# 11. n8n

n8n is an automation layer.

It may orchestrate:

- external automation
- notifications
- integration workflows
- scheduled automation
- operational workflows

n8n must not become the authoritative owner of core application business rules.

Core domain behavior remains in the FastAPI/application architecture.

n8n should call controlled application interfaces rather than bypassing domain validation.

---

# 12. Notification Infrastructure

The system may use:

- Firebase Cloud Messaging (FCM)
- local Flutter notifications
- other approved notification providers

Notifications may be triggered by:

- schedule reminders
- task reminders
- deadline warnings
- rescheduling events
- system events
- user preferences

Notification delivery is not the source of truth for the underlying event.

The application database remains authoritative.

---

# 13. Observability

Production observability may include:

- Sentry
- structured logs
- metrics
- request IDs
- health/readiness monitoring
- performance monitoring

Observability systems receive operational information from the application.

They must not become a dependency for normal core business correctness.

A temporary observability outage should not corrupt product state.

---

# 14. System Context Diagram

```mermaid
flowchart LR

    %% =========================
    %% PRIMARY ACTOR
    %% =========================

    USER["👤 User<br/>Primary human actor"]

    %% =========================
    %% SYSTEM BOUNDARY
    %% =========================

    subgraph SYSTEM["Adaptive Personal Planning System"]
        direction TB

        FLUTTER["Flutter Mobile Client<br/>UI • Navigation • Local State • Offline-aware UX"]

        API["FastAPI Application Backend<br/>Auth • Authorization • Validation • Business Logic • API"]

        DOMAIN["Application Domain<br/>Goals • Roadmaps • Tasks • Resources • Progress • Calendar • Notifications"]

        SCHED["Adaptive Scheduler<br/>Planning • Constraint Validation • Allocation • Rescheduling"]

        AI["AI Orchestration<br/>LLM • Vision • Speech • Extraction • Planning Assistance"]

        WORKERS["Background Processing<br/>Workers • Async Jobs • Scheduled Jobs"]

        INTEGRATION["Integration Layer<br/>Google Calendar • GitHub • Notion • YouTube"]

        FLUTTER --> API
        API --> DOMAIN
        DOMAIN --> SCHED
        API --> AI
        API --> INTEGRATION
        API --> WORKERS
        WORKERS --> AI
        WORKERS --> INTEGRATION
    end

    %% =========================
    %% DATA / INFRASTRUCTURE
    %% =========================

    subgraph DATA["Managed Data & Infrastructure"]
        AUTH["Supabase Auth<br/>Identity • Sessions"]
        DB[("Supabase PostgreSQL<br/>Primary Application Source of Truth")]
        STORAGE["Supabase Storage<br/>Private User Files"]
        REDIS["Redis<br/>Optional Cache / Rate Limit / Coordination"]
    end

    %% =========================
    %% EXTERNAL SYSTEMS
    %% =========================

    subgraph EXTERNAL["External Providers / Integrations"]
        LLM["External AI Providers<br/>LLM / Vision / Speech"]
        GCAL["Google Calendar"]
        GITHUB["GitHub"]
        NOTION["Notion"]
        YOUTUBE["YouTube"]
        N8N["n8n<br/>Automation Layer"]
        FCM["Firebase Cloud Messaging<br/>Push Notifications"]
        OBS["Observability<br/>Sentry / Metrics / Logs"]
    end

    %% =========================
    %% USER INTERACTION
    %% =========================

    USER -->|"Uses application"| FLUTTER

    %% =========================
    %% AUTH
    %% =========================

    FLUTTER -->|"Authenticate / session"| AUTH
    API -->|"Verify identity / authorization context"| AUTH

    %% =========================
    %% DATA
    %% =========================

    DOMAIN -->|"Read / write product state"| DB
    API -->|"Controlled persistence"| DB
    WORKERS -->|"Async persistence"| DB

    FLUTTER -->|"Authorized file access"| STORAGE
    API -->|"Validate / authorize file operations"| STORAGE
    WORKERS -->|"Process approved files"| STORAGE

    API -.->|"Use only when justified"| REDIS
    WORKERS -.->|"Use only when justified"| REDIS

    %% =========================
    %% AI
    %% =========================

    AI -->|"Validated server-side requests"| LLM

    %% =========================
    %% INTEGRATIONS
    %% =========================

    INTEGRATION -->|"OAuth / API"| GCAL
    INTEGRATION -->|"OAuth / API"| GITHUB
    INTEGRATION -->|"OAuth / API"| NOTION
    INTEGRATION -->|"API"| YOUTUBE

    %% =========================
    %% AUTOMATION
    %% =========================

    API -->|"Controlled automation interfaces"| N8N
    N8N -->|"Approved workflows / callbacks"| API

    %% =========================
    %% NOTIFICATIONS
    %% =========================

    API -->|"Notification requests"| FCM
    WORKERS -->|"Scheduled notification delivery"| FCM
    FCM -->|"Push notifications"| FLUTTER

    %% =========================
    %% OBSERVABILITY
    %% =========================

    FLUTTER -.->|"Client telemetry / errors where configured"| OBS
    API -.->|"Logs / metrics / errors"| OBS
    WORKERS -.->|"Logs / metrics / errors"| OBS
```

---

# 15. Relationship Rules

The following relationships are architectural rules.

## User → Flutter

The user interacts primarily with the Flutter application.

The user should not directly access:

- PostgreSQL
- Redis
- worker infrastructure
- private AI provider APIs
- service-role credentials

---

## Flutter → FastAPI

Normal product operations should flow through the application's API layer.

The Flutter client must not bypass backend authorization to access protected application operations.

---

## FastAPI → Domain

FastAPI handles transport concerns.

Domain/application services handle business behavior.

Do not place complex business rules directly inside route handlers.

---

## Domain → PostgreSQL

PostgreSQL is the primary persistent source of truth.

Core product state must be transactionally managed.

---

## Scheduler → Domain State

The scheduler consumes validated application state.

The scheduler must not directly accept arbitrary LLM output as authoritative scheduling instructions.

---

## AI → Domain

AI produces proposals/extracted structures.

The application validates them before they can affect persistent state.

---

## Integration Layer → External Providers

All external integrations should pass through controlled adapters/services.

Provider-specific implementation should not leak throughout the domain.

---

## n8n → Application

n8n is an automation mechanism.

It must not bypass:

- authentication
- authorization
- validation
- domain rules
- audit requirements

---

# 16. Trust Boundaries

The system contains several important trust boundaries.

```text
User Device
    │
    │ HTTPS
    ▼
Application/API Boundary
    │
    ├── Authentication
    ├── Authorization
    ├── Validation
    └── Rate Limiting
    │
    ▼
Application Domain
    │
    ├── Database
    ├── Storage
    ├── AI Providers
    └── External Integrations
```

External input must be considered untrusted.

This includes:

- user text
- uploaded files
- imported timetable data
- voice transcripts
- LLM output
- vision output
- external API responses
- webhooks
- third-party metadata

Every such input must be validated before entering trusted application state.

---

# 17. Source-of-Truth Rules

The following hierarchy must remain consistent across all architecture diagrams.

## Product State

```text
PostgreSQL
    ↓
Primary source of truth
```

## Authentication Identity

```text
Supabase Auth
    ↓
Authentication identity/session authority
```

## Schedule Decisions

```text
Validated Scheduler
    ↓
Application schedule authority
```

## External Calendar

```text
Google Calendar
    ↓
External source/integration
```

It does not replace the application's internal planning model.

## AI

```text
AI
    ↓
Proposal / extraction / assistance
```

It is not the source of truth.

## n8n

```text
n8n
    ↓
Automation
```

It is not the source of truth.

## Redis

```text
Redis
    ↓
Temporary/derived operational state
```

It is not the source of truth for persistent product data.

---

# 18. Core Product Loop

The system context exists to support the product's central adaptive loop:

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

More concretely:

```text
User goals + roadmap + tasks + availability
                    ↓
              Scheduler
                    ↓
                Schedule
                    ↓
                 User
                    ↓
              Execution
                    ↓
           Progress / Activity
                    ↓
          Actual vs Planned
                    ↓
          Rescheduling Engine
                    ↓
             New Schedule
```

This loop is a core architectural characteristic of the product.

---

# 19. What Is Intentionally NOT in This Diagram

This diagram does not define:

- individual API endpoints
- database tables/columns
- SQL indexes
- RLS policies
- individual Flutter widgets
- detailed backend classes
- scheduler algorithms
- exact queue technology
- exact Redis strategy
- exact deployment provider
- exact AI model
- individual sequence interactions

Those are intentionally deferred to later documents.

This prevents the system-context diagram from becoming an unreadable implementation diagram.

---

# 20. Architectural Constraints for Future Diagrams

Every future architecture/UML/workflow diagram must preserve these constraints:

1. Flutter is the primary client.
2. FastAPI is the primary application API.
3. PostgreSQL is the primary product source of truth.
4. Supabase Auth handles authentication identity/session concerns.
5. Supabase Storage handles approved private files.
6. Scheduler owns scheduling decisions.
7. AI assists but does not silently own critical application state.
8. External integrations are isolated behind integration services/adapters.
9. n8n is an automation layer, not the domain authority.
10. Redis is optional and never the primary persistent source of truth.
11. Expensive work may move to background processing.
12. Security validation happens at application boundaries.
13. User authorization and tenant isolation are mandatory.
14. External provider failure must not corrupt core product state.
15. The architecture remains a modular monolith unless a later documented decision changes this.
16. Flutter must never contain server-side secrets.
17. Provider credentials remain server-side.
18. Core domain logic must not be duplicated across Flutter, n8n, AI prompts, and API routes.
19. The application remains user-controlled: important AI-generated changes require appropriate validation/confirmation.
20. Later diagrams must not introduce a contradictory second source of truth.

---

# 21. Diagram Consistency Rule

This document is the **A01 system context baseline**.

If a later diagram introduces a component that changes the system boundary or introduces a new authoritative subsystem, the change must be reflected here.

Do not silently create architecture in a lower-level diagram that contradicts this document.

The intended dependency direction is:

```text
System Context
      ↓
High-Level Architecture
      ↓
Low-Level Architecture
      ↓
Domain / Database
      ↓
UML / Sequences
      ↓
Implementation
```

---

# 22. Agent Instructions

When an AI coding agent needs to understand the overall product architecture, it should read this document before inspecting individual modules.

Use this document to answer:

- What is the product?
- Who is the primary actor?
- What is inside the system?
- What is outside the system?
- Which systems are external?
- Which component owns scheduling?
- Where is persistent product state stored?
- Where does authentication happen?
- Where does AI fit?
- Where do integrations fit?
- What is n8n allowed to do?
- What must remain server-side?
- What are the major trust boundaries?

Do not use this document to infer detailed implementation that belongs to later architecture documents.

---

# 23. Final Context Model

```text
                         ┌─────────────────────┐
                         │        USER         │
                         └──────────┬──────────┘
                                    │
                                    ▼
                         ┌─────────────────────┐
                         │   FLUTTER CLIENT    │
                         └──────────┬──────────┘
                                    │ HTTPS
                                    ▼
                    ┌──────────────────────────────┐
                    │       FASTAPI BACKEND        │
                    │ Auth • Validation • Services  │
                    └──────────────┬───────────────┘
                                   │
              ┌────────────────────┼────────────────────┐
              ▼                    ▼                    ▼
       ┌─────────────┐      ┌─────────────┐      ┌──────────────┐
       │   DOMAIN    │      │  SCHEDULER  │      │ AI / WORKERS │
       └──────┬──────┘      └─────────────┘      └──────┬───────┘
              │                                          │
              ▼                                          ▼
       ┌─────────────┐                            ┌──────────────┐
       │ PostgreSQL  │                            │ AI Providers │
       │ SOURCE OF   │                            └──────────────┘
       │   TRUTH     │
       └─────────────┘
              │
              ├────────── Supabase Storage
              │
              ├────────── Optional Redis
              │
              └────────── Audit / Product State

       Integration Layer
              │
       ┌──────┼────────┬────────┐
       ▼      ▼        ▼        ▼
    Google  GitHub   Notion   YouTube

       Automation
              │
             n8n

       Notifications
              │
             FCM

       Observability
              │
       Sentry / Metrics / Logs
```

---

# 24. Engineering North Star

The system should always be understood as:

> **A secure, modular, user-controlled adaptive planning platform in which Flutter provides the client experience, FastAPI orchestrates application behavior, PostgreSQL owns persistent product state, the scheduler owns planning decisions, AI provides validated assistance, and external services remain controlled integrations.**

This is the baseline that all subsequent architecture, UML, database, workflow, AI, security, and deployment diagrams must refine without contradicting.
