# Adaptive Personal Planning System --- IDEA.md

**Status:** Product / Architecture Baseline\
**Document Type:** Product Idea + System Architecture + Engineering
Specification\
**Target:** Mobile-first, production-ready, scalable from day one\
**Initial Team:** 3 student developers / roommates\
**Primary Client:** Flutter mobile application\
**Backend:** Python + FastAPI\
**Database / Cloud Platform:** Supabase PostgreSQL\
**Automation:** n8n\
**Core Intelligence:** Deterministic scheduling engine + AI assistance\
**Initial Distribution:** Private Android APK testing; Play Store later

------------------------------------------------------------------------

## 1. Executive Summary

This project is a mobile-first adaptive personal planning system
designed to solve a problem that traditional calendars, to-do lists, and
static roadmaps do not solve well:

> A person's available time changes constantly, while their goals,
> deadlines, responsibilities, and learning roadmaps continue to evolve.

The system converts a user's:

-   fixed timetable,
-   recurring commitments,
-   study/work goals,
-   learning roadmaps,
-   learning resources,
-   weekly targets,
-   deadlines,
-   estimated task durations,
-   personal preferences,
-   actual progress,
-   and unexpected changes

into a realistic, executable schedule.

The schedule is **not a permanent plan**. It is a dynamically generated
representation of the user's current priorities and available time.

If a user misses a planned session, gains unexpected free time, receives
a new assignment, moves a deadline, or completes work earlier than
expected, the system can recalculate the affected schedule without
destroying the user's long-term roadmap.

The product is intentionally generic. It must not assume that the user
is a student, software engineer, AI learner, or any other specific type
of person. The initial team will validate it using their own
student/learning workflows, but the architecture must support many kinds
of goals and users.

The long-term product vision is:

> **An adaptive personal operating system that understands a user's
> commitments, goals, resources, constraints, and behavior, and
> continuously turns them into an achievable execution plan.**

------------------------------------------------------------------------

# 2. Problem Statement

Existing productivity systems generally specialize in one of the
following:

-   calendars,
-   task management,
-   note-taking,
-   habit tracking,
-   project management,
-   learning management,
-   or static roadmap tracking.

The user's actual problem crosses all of these boundaries.

A user may simultaneously have:

``` text
Fixed commitments
    ↓
University / job / meetings / gym / sleep / family / travel

Goals
    ↓
Learn a skill / complete a project / prepare for an exam / launch something

Resources
    ↓
Courses / playlists / books / documents / websites / projects

Deadlines
    ↓
Assignments / exams / project milestones / personal targets

Available time
    ↓
Different every day

Actual execution
    ↓
Sometimes less than planned
Sometimes more than planned
Sometimes completely interrupted
```

A static weekly plan cannot react intelligently to these changes.

The system therefore treats planning as a continuous loop:

``` text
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

The goal is not to make users follow an unrealistic schedule perfectly.

The goal is to continuously produce the **best feasible next plan given
the user's current reality**.

------------------------------------------------------------------------

# 3. Product Principles

## 3.1 Generic by design

The system must never hard-code:

-   AI engineering,
-   university,
-   programming,
-   a particular timetable structure,
-   a particular learning platform,
-   or a particular workflow.

"Learning Pandas" is only one possible task.

The data model should support:

``` text
Goal
 ├── Learning
 ├── Academic
 ├── Career
 ├── Personal
 ├── Fitness
 ├── Project
 └── Custom
```

The category system should remain extensible.

------------------------------------------------------------------------

## 3.2 The roadmap is not the schedule

A roadmap describes **what needs to happen**.

A schedule describes **when the work should happen**.

Example:

``` text
Roadmap
 └── Backend Development
      ├── Node.js
      ├── Express
      ├── REST APIs
      ├── Authentication
      └── Deployment
```

The scheduler may convert that into:

``` text
Monday
  8:30 PM → Node.js — 60 min

Tuesday
  9:00 PM → Express — 60 min

Wednesday
  8:30 PM → REST APIs — 90 min
```

The roadmap remains stable while the schedule can change daily.

------------------------------------------------------------------------

## 3.3 Fixed commitments are protected

Some events are non-negotiable:

-   sleep,
-   university,
-   work,
-   appointments,
-   fixed meetings,
-   recurring responsibilities.

The scheduler must not casually overwrite these.

These are treated as **hard constraints**.

------------------------------------------------------------------------

## 3.4 Preferences are different from constraints

Example:

``` text
Hard constraint:
Sleep 12:00 AM → 8:00 AM

Preference:
Prefer technical study before 10:30 PM
```

A hard constraint cannot be violated.

A preference can be violated when necessary.

This distinction is fundamental to the scheduler.

------------------------------------------------------------------------

## 3.5 The user remains in control

AI should assist with:

-   understanding input,
-   extracting structure,
-   explaining plans,
-   suggesting changes,
-   and identifying conflicts.

AI must not silently change important user data.

Important AI-generated changes should be:

``` text
Generated
    ↓
Shown to user
    ↓
Confirmed / edited
    ↓
Saved
```

------------------------------------------------------------------------

## 3.6 The scheduler owns the truth

The LLM is not the scheduling engine.

The architecture must be:

``` text
User / AI input
      ↓
Structured data
      ↓
Scheduling engine
      ↓
Validated schedule
```

Not:

``` text
User
 ↓
LLM
 ↓
Random schedule
```

This provides predictability, testability, and production reliability.

------------------------------------------------------------------------

# 4. Target Users

The first users are the three developers building the system.

However, the product must be designed for arbitrary users.

Possible user types include:

-   students,
-   university students,
-   working professionals,
-   developers,
-   researchers,
-   freelancers,
-   entrepreneurs,
-   exam candidates,
-   people following fitness plans,
-   people managing multiple projects.

The system should support multiple goals simultaneously.

------------------------------------------------------------------------

# 5. Core User Journey

## 5.1 First launch

The user creates an account.

The onboarding asks for:

1.  Basic profile/timezone.
2.  Typical sleep window.
3.  Fixed weekly commitments.
4.  Goals.
5.  Roadmaps.
6.  Resources.
7.  Deadlines.
8.  Weekly targets.
9.  Preferred work/study patterns.
10. Optional integrations.

The user may enter information manually or use voice input.

------------------------------------------------------------------------

# 6. Voice-First Roadmap Input

One of the product's important features is natural voice onboarding.

Example:

> "I want to learn backend development in six weeks. I am currently on
> lecture twelve of my Node.js playlist. I can give about two hours on
> weekdays and more time on weekends. I also have university from 8:30
> to 4:30 and gym on Monday, Wednesday and Friday. I don't want study
> sessions after 11:30 at night."

The system pipeline:

``` text
Voice
  ↓
Speech-to-text
  ↓
LLM / structured extraction
  ↓
Structured planning objects
  ↓
Validation
  ↓
User confirmation
  ↓
Database
  ↓
Scheduler
```

The AI should extract:

-   goal,
-   target date/duration,
-   current progress,
-   resources,
-   constraints,
-   availability,
-   preferences,
-   task estimates,
-   and other relevant information.

The extracted result must be shown to the user before important data is
persisted.

------------------------------------------------------------------------

# 7. Timetable Import

The system should support:

-   manual timetable entry,
-   image upload,
-   PDF upload,
-   future calendar import.

For an uploaded timetable:

``` text
Timetable image/PDF
        ↓
Vision/OCR extraction
        ↓
Structured events
        ↓
Conflict validation
        ↓
User confirmation
        ↓
Recurring schedule
```

Example structured output:

``` json
{
  "title": "Software Engineering",
  "day": "Monday",
  "start": "08:30",
  "end": "10:00",
  "recurrence": "weekly",
  "is_fixed": true
}
```

AI extraction must never be trusted blindly. The user gets a review
screen.

------------------------------------------------------------------------

# 8. Goals and Roadmaps

A goal represents an outcome.

Example:

``` text
Goal:
Become comfortable with backend development
Target:
6 weeks
```

A roadmap decomposes a goal into ordered or unordered areas.

Example:

``` text
Backend Development
 ├── Node.js
 ├── Express
 ├── REST APIs
 ├── Authentication
 ├── Databases
 └── Deployment
```

Each roadmap item can contain:

-   title,
-   description,
-   estimated effort,
-   prerequisite,
-   priority,
-   resource,
-   progress,
-   status,
-   target date.

The system should support both:

### User-created roadmaps

and

### AI-imported roadmaps

The user always owns the final structure.

------------------------------------------------------------------------

# 9. Resources

A resource is a source through which a user intends to complete work.

Examples:

-   YouTube playlist,
-   YouTube video,
-   course,
-   PDF,
-   website,
-   book,
-   GitHub repository,
-   document,
-   custom URL.

A resource should contain:

``` text
id
title
type
url
provider
goal_id
roadmap_item_id
progress
metadata
```

Initially, progress may be manual.

Later, integrations can automate progress.

------------------------------------------------------------------------

# 10. Weekly Goals

Users can define weekly targets such as:

``` text
Complete 5 hours of Pandas
Complete 4 DSA sessions
Finish 3 lectures
Submit assignment
```

The system converts these into daily targets based on:

-   available time,
-   deadlines,
-   priority,
-   estimated duration,
-   existing fixed commitments,
-   and other scheduled work.

Weekly goals should remain outcome-oriented rather than forcing an
identical daily quota.

------------------------------------------------------------------------

# 11. Task System

Every executable unit becomes a task.

A task may contain:

``` text
id
user_id
goal_id
roadmap_item_id
title
description
estimated_minutes
remaining_minutes
priority
deadline
status
dependencies
preferred_time
energy_requirement
created_at
updated_at
```

Statuses:

``` text
TODO
IN_PROGRESS
COMPLETED
SKIPPED
CANCELLED
```

A task can be split into multiple scheduled sessions.

Example:

``` text
Task:
Learn Pandas GroupBy

Estimated:
120 minutes

Schedule:
Monday → 60 min
Wednesday → 60 min
```

------------------------------------------------------------------------

# 12. Scheduling Engine

This is the core intellectual component of the product.

The scheduler receives:

``` text
Fixed commitments
+
Available windows
+
Tasks
+
Deadlines
+
Priorities
+
Remaining effort
+
Dependencies
+
Preferences
+
User behavior
```

It produces:

``` text
Feasible schedule
```

## 12.1 Hard constraints

Examples:

-   Do not overlap fixed events.
-   Do not schedule during unavailable periods.
-   Respect sleep.
-   Respect manually locked events.
-   Respect task dependencies.
-   Do not schedule after a hard cutoff.
-   Do not schedule impossible durations.

## 12.2 Soft constraints

Examples:

-   Prefer preferred study hours.
-   Prefer longer sessions for deep work.
-   Avoid too many context switches.
-   Prefer user's preferred session duration.
-   Spread work across the week.
-   Prefer earlier completion for high-priority tasks.

Soft constraints are scored rather than treated as absolute rules.

------------------------------------------------------------------------

# 13. Scheduling Algorithm Strategy

The first version can use deterministic heuristics.

Example:

``` text
1. Generate available time slots.
2. Remove hard conflicts.
3. Calculate task urgency.
4. Calculate priority.
5. Respect dependencies.
6. Allocate tasks to suitable slots.
7. Split tasks when necessary.
8. Validate the resulting schedule.
9. Persist the schedule.
```

As the product becomes more advanced, use constraint optimization such
as **Google OR-Tools** through Python.

This allows:

-   hard constraints,
-   soft constraints,
-   weighted objectives,
-   resource allocation,
-   deadline optimization,
-   and better scheduling quality.

The scheduling engine must be isolated behind an interface so that the
implementation can evolve without changing the rest of the application.

Example:

``` python
class SchedulingEngine:
    def generate_schedule(self, planning_context):
        ...
```

The initial implementation can be heuristic.

A later implementation can use OR-Tools.

------------------------------------------------------------------------

# 14. Dynamic Rescheduling

This is one of the most important features.

Suppose:

``` text
Monday:
Pandas → 60 min
DSA → 60 min
```

The user completes only 30 minutes of Pandas.

The system records:

``` text
Pandas remaining:
30 min
```

It does not simply mark the session as failed.

It recalculates the affected plan.

If Tuesday has:

``` text
1 hour free
```

and Saturday has:

``` text
3 hours free
```

the scheduler can redistribute remaining work.

The system should preserve:

-   deadlines,
-   fixed commitments,
-   priority,
-   dependencies,
-   and reasonable workload.

------------------------------------------------------------------------

# 15. "Minimum Viable Day"

The product should support different workload levels.

Example:

``` text
Minimum day: 45 minutes
Normal day: 2 hours
Deep-work day: 4 hours
```

If a user has a difficult university/work day, the scheduler should be
capable of producing a smaller plan rather than treating the entire day
as a failure.

This should be configurable per user.

------------------------------------------------------------------------

# 16. Calendar System

The application has its own internal scheduling model.

Google Calendar is an **integration**, not the application's source of
truth.

Architecture:

``` text
Flutter
   ↓
FastAPI
   ↓
Scheduling Engine
   ↓
PostgreSQL
   ↓
Google Calendar synchronization
```

The system should eventually support:

### App → Google Calendar

Generated schedule blocks become calendar events.

### Google Calendar → App

External calendar events become unavailable/blocked time.

This enables dynamic rescheduling.

------------------------------------------------------------------------

# 17. Calendar UI

The Flutter application should provide:

-   daily view,
-   weekly view,
-   monthly overview,
-   agenda view,
-   task blocks,
-   fixed events,
-   flexible work sessions,
-   completed sessions,
-   overdue items,
-   rescheduled items.

The UI should clearly distinguish:

``` text
Fixed
Planned
Completed
Missed
Rescheduled
Overdue
```

A calendar UI package can be used rather than implementing calendar
rendering from scratch.

------------------------------------------------------------------------

# 18. GitHub Integration

GitHub is an optional activity integration.

Users can connect GitHub and select repositories relevant to their
goals.

The system may track:

-   commits,
-   pull requests,
-   repository activity,
-   contribution activity.

Example:

``` text
Goal:
Backend Development

Repositories:
- backend-practice
- task-manager
- personal-api
```

GitHub activity should be treated as **evidence of activity**, not proof
of learning.

The system must not claim:

> "You learned X because you committed code."

Instead:

> "You had GitHub activity related to this goal."

------------------------------------------------------------------------

# 19. Notion Integration

Notion should be an optional integration.

Notion should not become the primary database.

The application's source of truth remains PostgreSQL.

Possible future features:

-   import selected pages,
-   import task databases,
-   export notes,
-   sync selected resources,
-   connect a Notion workspace to a goal.

Avoid creating a dependency where the application cannot function
without Notion.

------------------------------------------------------------------------

# 20. YouTube / Learning Resource Integration

Initially:

``` text
User adds URL
```

Later:

``` text
YouTube API
 ↓
Playlist metadata
 ↓
Videos
 ↓
Progress
```

The system can eventually track:

-   current video,
-   completed videos,
-   playlist progress,
-   duration,
-   resource metadata.

This integration should be optional.

------------------------------------------------------------------------

# 21. n8n Automation Layer

n8n is an automation layer, not the core application backend.

Good n8n responsibilities:

``` text
Scheduled synchronization
GitHub activity retrieval
Calendar synchronization
Notifications
External service workflows
Periodic analytics
Email automation
Webhook-driven integrations
```

Core business logic must remain in FastAPI.

Do not put the scheduling engine inside n8n.

Architecture:

``` text
FastAPI
  ├── Core business logic
  ├── Scheduler
  ├── AI orchestration
  └── Database

n8n
  └── External automation
```

------------------------------------------------------------------------

# 22. AI Layer

AI should be used where language, vision, speech, or unstructured
information is involved.

## AI responsibilities

### Voice understanding

Convert natural language into structured planning information.

### Timetable extraction

Understand uploaded timetable images/PDFs.

### Roadmap extraction

Convert unstructured roadmaps into structured goals/topics.

### Planning assistant

Allow users to ask:

> "I missed today's study session. What should I do?"

The assistant sends structured information to the scheduler.

### Explanation

The AI can explain why the system changed the plan.

------------------------------------------------------------------------

# 23. AI Must Not Own Critical State

The LLM must not directly:

-   modify the database without validation,
-   override fixed commitments,
-   silently move deadlines,
-   delete tasks,
-   create arbitrary schedules,
-   or make irreversible changes.

Recommended flow:

``` text
User
 ↓
AI
 ↓
Structured proposal
 ↓
Validation
 ↓
Business logic
 ↓
Scheduler
 ↓
Database
```

This makes the system safer and testable.

------------------------------------------------------------------------

# 24. Personalization / Adaptive User Model

The system should gradually understand the user's behavior through
actual data.

Possible observations:

``` text
Typical session duration
Completion rate
Preferred study times
Average task under/over-estimation
Missed-session frequency
Weekend availability
Preferred break duration
```

Example:

``` text
Planned:
90 minutes

Actual:
65 minutes
```

Repeated observations can influence future scheduling.

However, personalization should be explainable.

The user should be able to understand:

> "Your recent sessions average 65 minutes, so longer tasks are being
> split into smaller blocks."

------------------------------------------------------------------------

# 25. Database Architecture

Primary database:

**Supabase PostgreSQL**

Core tables/entities:

``` text
users
profiles
goals
roadmaps
roadmap_items
resources
tasks
task_dependencies
availability_rules
calendar_events
schedule_blocks
weekly_targets
progress_records
activity_records
integrations
integration_tokens
notifications
ai_interactions
audit_logs
```

Relationships should use stable UUID identifiers.

Avoid embedding large amounts of application state inside JSON when
relational structures are more appropriate.

JSON fields can be used for flexible metadata.

------------------------------------------------------------------------

# 26. Multi-Tenant Design

The system must be multi-user from day one.

Every user-owned record must have an ownership boundary.

Example:

``` text
users
  │
  ├── goals
  ├── tasks
  ├── resources
  ├── schedules
  └── integrations
```

Never rely only on frontend filtering.

Authorization must be enforced server-side and at the database/security
layer where appropriate.

Supabase Row Level Security should be used for data that is directly
exposed through Supabase.

------------------------------------------------------------------------

# 27. Authentication

Recommended initial approach:

**Supabase Auth**

Support:

-   email/password,
-   OAuth providers later,
-   secure session handling.

FastAPI should validate authenticated requests.

Do not store plaintext passwords.

Do not implement custom authentication unnecessarily.

------------------------------------------------------------------------

# 28. Authorization

Use explicit authorization rules.

Example:

``` text
User A
 └── can access User A data

User B
 └── cannot access User A data
```

For shared features later:

``` text
Workspace
 ├── owner
 ├── member
 └── permissions
```

Permissions should be role-based.

------------------------------------------------------------------------

# 29. Secrets Management

Never store secrets in:

-   Flutter source code,
-   GitHub,
-   public configuration,
-   client-side environment files.

Secrets include:

-   database credentials,
-   Google OAuth secrets,
-   GitHub secrets,
-   Notion credentials,
-   AI provider keys,
-   n8n credentials.

Use environment variables or the secret-management mechanism provided by
the deployment platform.

`.env` files must be excluded from Git.

------------------------------------------------------------------------

# 30. Token Security

OAuth tokens must be treated as sensitive credentials.

Store them server-side.

Prefer encrypted-at-rest storage for long-lived integration credentials.

Never send provider access tokens to the Flutter client unless a
provider's architecture explicitly requires it.

Use least-privilege OAuth scopes.

------------------------------------------------------------------------

# 31. API Security

FastAPI should include:

-   authentication middleware/dependencies,
-   authorization checks,
-   request validation using Pydantic,
-   rate limiting,
-   input size limits,
-   file upload limits,
-   consistent error handling,
-   audit logging for sensitive operations.

Every endpoint should validate:

``` text
Who is making the request?
What resource are they accessing?
Are they allowed to access it?
Is the payload valid?
```

------------------------------------------------------------------------

# 32. File Upload Security

Uploaded:

-   timetable images,
-   PDFs,
-   roadmap files,
-   documents

must be treated as untrusted input.

Controls:

-   file size limits,
-   MIME/type validation,
-   extension validation,
-   virus/malware scanning where appropriate,
-   private storage buckets,
-   signed temporary URLs,
-   safe file names,
-   no executable content,
-   controlled processing pipelines.

Do not expose private uploaded files through public URLs by default.

------------------------------------------------------------------------

# 33. AI Security

AI input may contain private information.

Rules:

1.  Send only required data to an AI provider.
2.  Avoid unnecessary personal data.
3.  Never expose another user's information.
4.  Validate model-generated structured output.
5.  Do not execute arbitrary model output.
6.  Use strict schemas.
7.  Log AI operations without unnecessarily logging sensitive content.
8.  Provide deletion mechanisms for AI-related user data.

AI should be treated as an **untrusted processor**, not an authority.

------------------------------------------------------------------------

# 34. Privacy

The application may eventually contain:

-   personal schedules,
-   study patterns,
-   goals,
-   calendar events,
-   work activity,
-   behavioral analytics.

Therefore privacy must be designed from the beginning.

Principles:

``` text
Data minimization
Least privilege
Private by default
Explicit integrations
User-controlled deletion
Secure storage
No unnecessary collection
```

Users should be able to disconnect integrations and delete their
application data.

------------------------------------------------------------------------

# 35. Production-Grade API Architecture

Use a versioned API:

``` text
/api/v1/
```

Example:

``` text
/api/v1/auth
/api/v1/users
/api/v1/goals
/api/v1/roadmaps
/api/v1/tasks
/api/v1/resources
/api/v1/calendar
/api/v1/schedule
/api/v1/progress
/api/v1/integrations
/api/v1/ai
```

Keep domain logic separated.

Suggested FastAPI structure:

``` text
backend/
├── app/
│   ├── api/
│   │   └── v1/
│   │       ├── routes/
│   │       └── dependencies/
│   ├── core/
│   ├── models/
│   ├── schemas/
│   ├── repositories/
│   ├── services/
│   ├── integrations/
│   ├── scheduler/
│   ├── ai/
│   ├── workers/
│   └── main.py
├── tests/
├── migrations/
└── pyproject.toml
```

------------------------------------------------------------------------

# 36. Service Layer

Do not put business logic directly inside route functions.

Bad:

``` text
POST /tasks
    ↓
50 lines of business logic
```

Better:

``` text
Route
 ↓
Service
 ↓
Repository
 ↓
Database
```

Example:

``` text
TaskRouter
    ↓
TaskService
    ↓
TaskRepository
    ↓
PostgreSQL
```

This makes the code easier to test and scale.

------------------------------------------------------------------------

# 37. Scheduler Isolation

The scheduler should be its own domain.

Example:

``` text
scheduler/
├── models.py
├── constraints.py
├── scoring.py
├── heuristics.py
├── optimizer.py
├── validator.py
└── engine.py
```

This is important because the scheduling algorithm will likely evolve
substantially.

The rest of the application should not care whether the scheduler uses:

-   heuristics,
-   OR-Tools,
-   another optimizer,
-   or a future custom algorithm.

------------------------------------------------------------------------

# 38. Caching Strategy

Caching must be deliberate.

Do not cache data simply because caching exists.

Good candidates:

-   static configuration,
-   public resource metadata,
-   AI-extracted resource metadata,
-   external API responses,
-   expensive calculations,
-   frequently requested dashboard summaries.

Do not blindly cache rapidly changing user state.

Potential architecture:

``` text
FastAPI
   ↓
Redis
   ↓
PostgreSQL
```

Redis can be introduced when needed.

For V1, PostgreSQL plus proper indexing may be enough.

The application should be designed so Redis can be added without
rewriting the domain logic.

------------------------------------------------------------------------

# 39. Database Performance

Use indexes on:

-   `user_id`,
-   `goal_id`,
-   `deadline`,
-   `status`,
-   `start_time`,
-   `end_time`,
-   frequently queried foreign keys.

Avoid N+1 query patterns.

Use pagination for lists.

Do not load an entire user's history when the dashboard only needs the
current week.

Use database transactions for multi-step operations that must remain
consistent.

------------------------------------------------------------------------

# 40. Background Jobs

Some operations should not block the mobile request:

-   AI processing,
-   timetable extraction,
-   roadmap extraction,
-   large imports,
-   GitHub synchronization,
-   calendar synchronization,
-   notification generation,
-   analytics aggregation.

Architecture:

``` text
Flutter
 ↓
FastAPI
 ↓
Create job
 ↓
Background worker
 ↓
Process
 ↓
Update database
 ↓
Flutter receives status
```

n8n may handle some external workflows, while application-critical jobs
should remain under the backend's control.

------------------------------------------------------------------------

# 41. Idempotency

External integrations and background jobs must be safe to retry.

Example:

If Google Calendar sync runs twice, it must not create duplicate events.

Use:

-   provider event IDs,
-   unique constraints,
-   idempotency keys,
-   sync state.

This is essential for production reliability.

------------------------------------------------------------------------

# 42. Observability

Production systems need visibility.

Use:

### Logs

Structured logs with:

-   timestamp,
-   request ID,
-   user-safe identifiers,
-   endpoint,
-   status,
-   latency,
-   error category.

Never log secrets.

### Metrics

Track:

-   API latency,
-   error rate,
-   scheduler execution time,
-   job failures,
-   AI latency,
-   external API failures,
-   database performance.

### Error monitoring

Integrate a service such as Sentry when the application reaches
real-user deployment.

------------------------------------------------------------------------

# 43. Health Checks

Expose endpoints such as:

``` text
/health
/ready
```

Health checks should verify that the service is running.

Readiness checks can verify required dependencies.

This helps deployment platforms determine whether the backend is
healthy.

------------------------------------------------------------------------

# 44. Rate Limiting

Rate-limit:

-   authentication attempts,
-   AI endpoints,
-   file uploads,
-   expensive scheduling requests,
-   public API endpoints.

Different endpoints can have different limits.

AI endpoints should have especially strict controls because they can
generate significant cost.

------------------------------------------------------------------------

# 45. AI Cost Control

AI calls must not happen unnecessarily.

Use:

-   caching,
-   structured extraction,
-   smaller models where sufficient,
-   request limits,
-   batching,
-   deduplication,
-   token limits,
-   background processing.

Example:

If the same timetable has already been processed, don't repeatedly send
it to the vision model.

Store the extracted structured result.

------------------------------------------------------------------------

# 46. Offline / Poor Connectivity Strategy

Because this is a mobile application, the client should tolerate
temporary connectivity problems.

Flutter can maintain a local cache of:

-   today's schedule,
-   recent tasks,
-   user preferences,
-   basic progress.

The app should remain usable for core read operations when temporarily
offline.

Writes can use a synchronization queue.

Example:

``` text
Offline
 ↓
User completes task
 ↓
Local state updated
 ↓
Sync queue
 ↓
Connection returns
 ↓
FastAPI
 ↓
Server state reconciled
```

Conflict resolution must be defined explicitly.

------------------------------------------------------------------------

# 47. Deployment Architecture

Initial production-oriented architecture:

``` text
                Google Play / APK
                       │
                       ▼
                 Flutter App
                       │
                    HTTPS
                       │
                       ▼
                FastAPI Backend
                       │
        ┌──────────────┼──────────────┐
        ▼              ▼              ▼
   Supabase DB     AI Provider       n8n
        │              │              │
        └──────────────┼──────────────┘
                       ▼
                External APIs
```

The backend can initially be deployed to:

-   Railway,
-   Render,
-   or another container-capable cloud provider.

The exact provider should be chosen based on current pricing, regional
latency, reliability, and project requirements.

------------------------------------------------------------------------

# 48. Flutter Distribution

The mobile application is not deployed through Vercel.

For Android:

``` text
Flutter
 ↓
APK / AAB
 ↓
Android
```

During private development:

``` text
flutter build apk --release
```

The APK can be installed directly on the team's devices.

Later:

``` text
Flutter
 ↓
AAB
 ↓
Google Play Console
 ↓
Production
```

The Play Store is therefore a distribution channel, not the
application's backend hosting environment.

------------------------------------------------------------------------

# 49. Environment Separation

Maintain:

``` text
Development
Staging
Production
```

Example:

``` text
.env.development
.env.staging
.env.production
```

Do not mix:

-   production database,
-   development database,
-   production OAuth credentials,
-   development API keys.

Each environment should have separate credentials.

------------------------------------------------------------------------

# 50. CI/CD

Use GitHub Actions.

Pipeline:

``` text
Developer pushes code
        ↓
GitHub
        ↓
Tests
        ↓
Lint
        ↓
Type/static checks
        ↓
Build
        ↓
Security checks
        ↓
Deploy staging
        ↓
Manual approval
        ↓
Production
```

No direct production deployment from an unreviewed local machine.

------------------------------------------------------------------------

# 51. Testing Strategy

Testing must exist from the beginning.

## Unit tests

Test:

-   scheduler calculations,
-   task prioritization,
-   time-slot generation,
-   deadline calculations,
-   validation,
-   utility functions.

## Integration tests

Test:

-   FastAPI + database,
-   authentication,
-   task creation,
-   schedule generation,
-   calendar synchronization.

## End-to-end tests

Test critical flows:

``` text
Register
 ↓
Create schedule
 ↓
Create goal
 ↓
Create tasks
 ↓
Generate plan
 ↓
Complete task
 ↓
Recalculate
```

## AI tests

AI extraction should be tested against fixed example inputs.

The model output must be validated against schemas.

------------------------------------------------------------------------

# 52. Database Migrations

Use proper migrations from the beginning.

Do not manually change production tables.

Every schema change should be represented as a migration.

This allows:

``` text
Development
 ↓
Migration
 ↓
Staging
 ↓
Migration
 ↓
Production
```

with reproducible database state.

------------------------------------------------------------------------

# 53. API Documentation

FastAPI automatically provides OpenAPI documentation.

Maintain:

``` text
/api/docs
/api/redoc
```

for development/staging.

Production API documentation should be controlled appropriately.

Every API should document:

-   request schema,
-   response schema,
-   authentication requirements,
-   errors,
-   examples.

------------------------------------------------------------------------

# 54. Flutter Architecture

Recommended structure:

``` text
lib/
├── core/
│   ├── networking/
│   ├── storage/
│   ├── theme/
│   ├── routing/
│   └── utilities/
│
├── features/
│   ├── auth/
│   ├── onboarding/
│   ├── dashboard/
│   ├── calendar/
│   ├── tasks/
│   ├── goals/
│   ├── roadmaps/
│   ├── resources/
│   ├── progress/
│   ├── integrations/
│   └── settings/
│
└── main.dart
```

Use a consistent state-management approach.

Avoid putting application-wide state directly inside UI widgets.

------------------------------------------------------------------------

# 55. UI / Stitch Phase

Before implementation, the team will design the major mobile screens
using Stitch/inspiration workflows.

Initial screens:

``` text
1. Splash
2. Welcome
3. Authentication
4. Onboarding
5. Timetable import
6. Goal setup
7. Roadmap setup
8. Resource setup
9. Schedule generation
10. Dashboard
11. Daily schedule
12. Weekly calendar
13. Task details
14. Goal details
15. Roadmap progress
16. Resource details
17. Voice input
18. Rescheduling explanation
19. Notifications
20. Integrations
21. Profile/settings
```

The UI design must reflect the product principle:

> The application should feel like a planning assistant, not another
> overwhelming task-management dashboard.

------------------------------------------------------------------------

# 56. Dashboard Concept

The primary dashboard should answer:

``` text
What do I need to do today?
Why does it matter?
How much time do I have?
Am I on track?
What changed?
```

Example structure:

``` text
Good evening, Hamza

Today
────────────────────
8:30 PM
Backend Development
60 min

10:00 PM
Assignment
45 min

Progress
────────────────────
Weekly goals
72%

Upcoming
────────────────────
Quiz — Wednesday
Assignment — Thursday
```

The exact visual design will be finalized during the Stitch phase.

------------------------------------------------------------------------

# 57. Notifications

Notifications should be useful rather than excessive.

Examples:

``` text
Your next planned session starts in 15 minutes.

You have 40 minutes of unfinished work from today.

Your deadline is tomorrow.

Your schedule changed because a new event was added.
```

Users should control notification categories.

------------------------------------------------------------------------

# 58. Analytics

Initial analytics should focus on useful execution data:

``` text
Planned time
Completed time
Completion rate
Goal progress
Missed sessions
Rescheduled sessions
Available vs used time
```

Avoid vanity metrics.

Analytics should help the user understand their planning behavior.

------------------------------------------------------------------------

# 59. Shared / Roommate Features

The initial product can be used independently by each of the three
developers.

A future shared workspace can support:

``` text
Workspace
 ├── members
 ├── shared goals
 ├── shared sessions
 └── accountability
```

The personal schedule must remain private by default.

Sharing should be explicit.

------------------------------------------------------------------------

# 60. Scalability Strategy

The application should begin as a **modular monolith**, not a
microservice architecture.

This is intentional.

Initial:

``` text
Flutter
   ↓
FastAPI modular monolith
   ↓
PostgreSQL
```

Internally:

``` text
Auth module
Goals module
Tasks module
Scheduling module
AI module
Integration module
Notification module
```

As scale increases, individual workloads can be extracted.

Potential future architecture:

``` text
API Service
Scheduler Worker
AI Worker
Integration Worker
Notification Worker
```

Only extract services when there is a real scaling or ownership reason.

------------------------------------------------------------------------

# 61. Horizontal Scaling

The FastAPI application should remain stateless where possible.

That means:

``` text
Instance 1
Instance 2
Instance 3
```

can serve the same application.

Persistent state lives in:

-   PostgreSQL,
-   object storage,
-   Redis if introduced,
-   external services.

Do not depend on local server memory for critical state.

------------------------------------------------------------------------

# 62. Queue-Based Scaling

Expensive operations should eventually use a job queue.

Example:

``` text
FastAPI
 ↓
Queue
 ↓
Worker 1
Worker 2
Worker 3
```

Useful for:

-   AI processing,
-   file extraction,
-   synchronization,
-   notifications,
-   analytics.

This prevents long-running jobs from blocking API requests.

------------------------------------------------------------------------

# 63. Storage Scalability

User-uploaded files should not live permanently on the API server
filesystem.

Use object storage:

``` text
Supabase Storage
```

or an S3-compatible provider.

The database stores metadata.

Example:

``` text
Database:
file_id
user_id
storage_path
mime_type
size
created_at
```

Storage contains the actual file.

------------------------------------------------------------------------

# 64. Production Data Lifecycle

Every important entity should have:

-   creation timestamp,
-   update timestamp,
-   ownership,
-   status where appropriate.

For deletion-sensitive records, consider soft deletion where
appropriate.

Do not retain unnecessary personal data forever.

------------------------------------------------------------------------

# 65. Auditability

Sensitive actions should be traceable.

Examples:

``` text
Goal deleted
Calendar integration connected
Calendar event imported
Schedule regenerated
Task deadline changed
AI-generated plan accepted
```

Audit logs should not contain unnecessary sensitive information.

------------------------------------------------------------------------

# 66. Error Handling

API responses should be consistent.

Example:

``` json
{
  "success": false,
  "error": {
    "code": "SCHEDULE_CONFLICT",
    "message": "The requested time conflicts with a fixed event."
  }
}
```

Do not expose stack traces or internal implementation details to users.

------------------------------------------------------------------------

# 67. External API Failure Strategy

External services can fail.

Examples:

``` text
Google unavailable
GitHub rate limited
AI provider timeout
Notion unavailable
```

The core application should continue functioning where possible.

For example:

``` text
Google Calendar unavailable
        ↓
Local schedule still works
        ↓
Sync later
```

This is why integrations must not be tightly coupled to the core
scheduler.

------------------------------------------------------------------------

# 68. Security-by-Design Checklist

Before production:

``` text
[ ] HTTPS everywhere
[ ] Secure authentication
[ ] Server-side authorization
[ ] Supabase RLS
[ ] Secrets outside Git
[ ] OAuth tokens protected
[ ] File upload validation
[ ] Rate limiting
[ ] Input validation
[ ] SQL injection protection through ORM/parameterized queries
[ ] XSS-safe rendering
[ ] CORS configured correctly
[ ] Secure error responses
[ ] Audit logging
[ ] Dependency updates
[ ] Security scanning
[ ] Backup strategy
[ ] Data deletion process
[ ] Privacy policy before public launch
```

------------------------------------------------------------------------

# 69. Performance Checklist

``` text
[ ] Database indexes
[ ] Pagination
[ ] Avoid N+1 queries
[ ] Cache expensive external calls
[ ] Async external requests
[ ] Background jobs
[ ] Image/file size limits
[ ] Lazy loading
[ ] Flutter local caching
[ ] API response compression where appropriate
[ ] Efficient schedule queries
[ ] Avoid unnecessary AI calls
```

------------------------------------------------------------------------

# 70. Implementation Roadmap

## Phase 0 --- Documentation

Deliverables:

``` text
IDEA.md
ARCHITECTURE.md
API specification
Database schema
Security model
Development conventions
```

------------------------------------------------------------------------

## Phase 1 --- UI / UX

Use Stitch and design inspiration.

Deliver:

-   onboarding,
-   dashboard,
-   calendar,
-   tasks,
-   goals,
-   roadmap,
-   resources,
-   voice input,
-   settings.

No backend dependency is required for initial visual prototypes.

------------------------------------------------------------------------

## Phase 2 --- Project Foundation

Set up:

``` text
Flutter
FastAPI
Supabase
GitHub
CI
Environment management
Testing
Code conventions
```

Create:

``` text
development
staging
production
```

environments.

------------------------------------------------------------------------

## Phase 3 --- Authentication + User Profile

Implement:

-   registration,
-   login,
-   session management,
-   profile,
-   timezone,
-   preferences.

------------------------------------------------------------------------

## Phase 4 --- Fixed Schedule

Implement:

-   recurring events,
-   fixed commitments,
-   availability,
-   calendar rendering.

------------------------------------------------------------------------

## Phase 5 --- Goals + Roadmaps + Resources

Implement:

-   goals,
-   roadmap hierarchy,
-   resources,
-   progress,
-   weekly targets.

------------------------------------------------------------------------

## Phase 6 --- Task Engine

Implement:

-   tasks,
-   deadlines,
-   estimates,
-   priorities,
-   dependencies,
-   completion.

------------------------------------------------------------------------

## Phase 7 --- Scheduler V1

Implement deterministic scheduling.

Input:

``` text
availability
+
tasks
+
deadlines
+
constraints
+
preferences
```

Output:

``` text
daily/weekly schedule
```

------------------------------------------------------------------------

## Phase 8 --- Dynamic Rescheduling

Implement:

-   missed sessions,
-   partial completion,
-   new tasks,
-   deadline changes,
-   schedule regeneration.

This phase proves the main product concept.

------------------------------------------------------------------------

## Phase 9 --- Voice + AI

Implement:

-   speech-to-text,
-   roadmap extraction,
-   timetable extraction,
-   structured AI output,
-   validation,
-   confirmation flow.

------------------------------------------------------------------------

## Phase 10 --- Integrations

Add:

1.  Google Calendar
2.  GitHub
3.  n8n
4.  Notion
5.  YouTube

Integrations should be modular.

------------------------------------------------------------------------

## Phase 11 --- Optimization

Evaluate the heuristic scheduler.

If required:

``` text
Heuristics
    ↓
OR-Tools
    ↓
Improved optimization
```

Add behavioral personalization.

------------------------------------------------------------------------

## Phase 12 --- Production Hardening

Complete:

-   security review,
-   performance testing,
-   load testing,
-   crash monitoring,
-   analytics,
-   backups,
-   logging,
-   error monitoring,
-   CI/CD,
-   documentation.

------------------------------------------------------------------------

## Phase 13 --- Private Beta

Deploy to:

``` text
Akif
Hamza
Roommate 3
```

Use real schedules and real goals.

Measure:

-   schedule usefulness,
-   completion rate,
-   rescheduling accuracy,
-   onboarding friction,
-   AI extraction accuracy,
-   notification usefulness.

------------------------------------------------------------------------

## Phase 14 --- Public Release

After successful private testing:

``` text
Android AAB
 ↓
Google Play
 ↓
Closed testing
 ↓
Production
```

Expand gradually.

------------------------------------------------------------------------

# 71. Team Development Strategy

The three developers should work through clearly separated ownership
areas.

## Developer A --- Mobile / Flutter

Responsibilities:

-   UI,
-   navigation,
-   state management,
-   calendar,
-   local storage,
-   notifications,
-   onboarding.

## Developer B --- Backend / Platform

Responsibilities:

-   FastAPI,
-   PostgreSQL,
-   authentication,
-   API architecture,
-   integrations,
-   deployment,
-   CI/CD.

## Developer C --- Intelligence / Automation

Responsibilities:

-   scheduling engine,
-   optimization,
-   AI extraction,
-   voice pipeline,
-   n8n,
-   personalization.

All three should participate in architecture decisions and code review.

------------------------------------------------------------------------

# 72. Git Workflow

Use:

``` text
main
develop
feature/*
fix/*
```

Example:

``` text
feature/flutter-onboarding
feature/task-api
feature/scheduler-v1
feature/google-calendar
```

Pull requests should include:

-   description,
-   screenshots where relevant,
-   tests,
-   migration notes,
-   API changes.

Protect `main`.

Require CI before merge.

------------------------------------------------------------------------

# 73. Definition of Done

A feature is not complete simply because it works locally.

A production-ready feature should have:

``` text
Implementation
Tests
Validation
Error handling
Logging where appropriate
Documentation
Security review
Database migration if needed
API schema
UI states
Loading state
Empty state
Error state
Offline behavior where relevant
```

------------------------------------------------------------------------

# 74. V1 Scope

The first working product should include:

``` text
✓ User authentication
✓ User profile
✓ Fixed timetable
✓ Availability
✓ Goals
✓ Roadmaps
✓ Resources
✓ Weekly targets
✓ Tasks
✓ Deadlines
✓ Daily schedule
✓ Weekly schedule
✓ Scheduler
✓ Dynamic rescheduling
✓ Progress tracking
✓ Basic notifications
✓ Mobile offline cache
```

V1 should already be generic.

It must not contain hard-coded personal roadmaps.

------------------------------------------------------------------------

# 75. V1 Exclusions

Do not let V1 become an everything-app.

Avoid initially:

``` text
✗ Full social network
✗ Complex roommate competition
✗ Advanced collaboration
✗ Large marketplace
✗ Excessive integrations
✗ Complex recommendation system
✗ Custom ML model training
✗ Microservice architecture
```

The product's first proof is:

> Can the system consistently turn a real person's changing constraints
> and goals into a useful schedule?

------------------------------------------------------------------------

# 76. Future Expansion

Possible future modules:

``` text
Shared workspaces
Team planning
Study groups
Habit tracking
Advanced analytics
Calendar intelligence
AI coaching
Automatic resource discovery
Learning progress detection
Adaptive workload prediction
Cross-platform support
Wearable integrations
Desktop application
Enterprise/team planning
```

These must not influence the initial architecture unnecessarily.

The architecture should remain extensible without implementing
everything.

------------------------------------------------------------------------

# 77. Core Product Loop

The entire application can ultimately be summarized as:

``` text
             USER CONTEXT
                  │
        ┌─────────┼─────────┐
        ↓         ↓         ↓
    Schedule     Goals    Resources
        │         │         │
        └─────────┼─────────┘
                  ↓
             CONSTRAINTS
                  ↓
             SCHEDULER
                  ↓
             DAILY PLAN
                  ↓
               EXECUTE
                  ↓
              PROGRESS
                  ↓
              OBSERVE
                  ↓
            RESCHEDULE
                  │
                  └──────────────→ SCHEDULER
```

This loop is the heart of the product.

------------------------------------------------------------------------

# 78. Architectural North Star

The project should follow these principles throughout development:

### 1. Mobile-first

Flutter is the primary client.

### 2. Backend-first security

The client is never trusted with authorization decisions.

### 3. Scheduler-first intelligence

The deterministic scheduler owns scheduling decisions.

### 4. AI as an assistant

AI interprets and assists; it does not own critical state.

### 5. PostgreSQL as the source of truth

External integrations are synchronized into the system rather than
becoming the core database.

### 6. Modular monolith first

Avoid premature microservices.

### 7. Stateless backend

Keep API instances horizontally scalable.

### 8. Async for expensive operations

AI, imports, synchronization, and long jobs should not block normal
requests.

### 9. Cache intentionally

Cache expensive or stable data; do not blindly cache mutable user state.

### 10. Security from day one

Authentication, authorization, secrets, privacy, validation, and logging
are foundational features.

### 11. Observable from day one

Errors and performance problems must be discoverable.

### 12. Integrations are optional

The application must remain functional if Google, GitHub, Notion,
YouTube, or another external provider is unavailable.

------------------------------------------------------------------------

# 79. Final Technology Stack

  -----------------------------------------------------------------------
  Layer                               Technology
  ----------------------------------- -----------------------------------
  Mobile                              Flutter + Dart

  Backend                             Python + FastAPI

  Database                            Supabase PostgreSQL

  Authentication                      Supabase Auth

  Storage                             Supabase Storage

  ORM / DB layer                      SQLAlchemy

  Validation                          Pydantic

  Scheduling                          Python heuristic engine → OR-Tools

  AI                                  LLM + Vision + Speech-to-Text

  Automation                          n8n

  Calendar                            Google Calendar API

  Developer activity                  GitHub API

  Knowledge integration               Notion API

  Learning integration                YouTube API

  Notifications                       Firebase Cloud Messaging + local
                                      notifications

  Cache                               Redis when justified

  Background processing               Worker/queue architecture

  Monitoring                          Sentry + structured logs/metrics

  CI/CD                               GitHub Actions

  Backend deployment                  Railway / Render / equivalent
                                      container platform

  Mobile distribution                 APK initially → Google Play

  Source control                      GitHub
  -----------------------------------------------------------------------

------------------------------------------------------------------------

# 80. Final Product Definition

The project is a **generic, mobile-first adaptive planning platform**.

It accepts:

``` text
Who I am
+
What I have to do
+
What I want to achieve
+
How I want to achieve it
+
When I am available
+
What constraints I have
+
What I actually completed
```

and continuously produces:

``` text
What I should do next
+
When I should do it
+
Why it is scheduled there
+
What changed
+
How my plan should adapt
```

The system should never force the user into a predefined productivity
methodology.

Instead:

> **The methodology adapts to the user.**

The first implementation should prove this principle with the three
founding users. Once the system can reliably handle three different
people with different schedules, goals, resources, priorities, and
behavior, the foundation is strong enough to expand toward a broader
product.

------------------------------------------------------------------------

# 81. Immediate Next Steps

The project should now proceed in this order:

``` text
1. Freeze IDEA.md
        ↓
2. Design system architecture
        ↓
3. Design database schema
        ↓
4. Define API contracts
        ↓
5. Design Flutter screens in Stitch
        ↓
6. Create repository structure
        ↓
7. Set up Flutter + FastAPI + Supabase
        ↓
8. Implement authentication
        ↓
9. Implement fixed schedule
        ↓
10. Implement goals/tasks/resources
        ↓
11. Implement Scheduler V1
        ↓
12. Implement dynamic rescheduling
        ↓
13. Add AI/voice
        ↓
14. Add integrations
        ↓
15. Production hardening
        ↓
16. Private beta
        ↓
17. Iterate
```

**This document is the product and architecture baseline.** Future
planning documents should derive implementation tasks from this baseline
rather than silently changing the product direction.
