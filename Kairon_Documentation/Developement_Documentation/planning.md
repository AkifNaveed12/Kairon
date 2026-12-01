# Adaptive Personal Planning System — PLANNING.md

**Derived From:** `IDEA.md`  
**Purpose:** Step-by-step implementation plan derived strictly from the product and architecture defined in `IDEA.md`.  
**Scope:** Implementation, testing, security, integration, quality gates, Git workflow, and production readiness.  
**Primary Client:** Flutter + Dart  
**Backend:** Python + FastAPI  
**Database/Auth/Storage:** Supabase PostgreSQL + Supabase Auth + Supabase Storage  
**Core Scheduling:** Python deterministic scheduler → OR-Tools when justified  
**Automation:** n8n  
**AI:** LLM + Vision + Speech-to-Text  
**Initial Distribution:** Private Android APK → Google Play later

---

# 1. Purpose of This Document

`PLANNING.md` is **not a second product-definition document**.

`IDEA.md` defines:

- what the product is,
- what modules exist,
- what technologies are used,
- how the system is conceptually structured,
- and what the long-term product should become.

`PLANNING.md` defines:

- exactly how we will build it,
- in what order,
- how each module will be divided into small implementation units,
- what must be completed before moving forward,
- how every feature will be tested,
- how security will be verified,
- how integration will be performed,
- how code quality will be maintained,
- how context will be preserved for future agents,
- and how code moves through Git branches toward production.

**No implementation step in this document is allowed to silently introduce a different product architecture from `IDEA.md`.**

If a new requirement appears during development, it must first be classified as:

1. already covered by `IDEA.md`,
2. an implementation detail,
3. a necessary security/quality improvement,
4. or a genuine product/architecture change.

A genuine product or architecture change must be documented before implementation.

---

# 2. Non-Negotiable Engineering Rules

These rules apply to the entire repository.

## 2.1 No direct commits to `main`

`main` represents production.

Developers must never directly commit to `main`.

All production changes must pass through the defined workflow.

---

## 2.2 Feature branches are mandatory

Every feature or isolated fix gets its own branch.

Examples:

```text
feature/flutter-foundation
feature/auth
feature/fixed-schedule
feature/goals
feature/roadmaps
feature/resources
feature/tasks
feature/scheduler-v1
feature/dynamic-rescheduling
feature/voice-input
feature/timetable-ai
feature/google-calendar
feature/github
feature/notion
feature/youtube
feature/notifications
fix/calendar-sync-duplicate-events
fix/task-progress-calculation
```

A feature branch must contain only work belonging to that feature.

---

## 2.3 Three controlled environments/branches

The repository will use:

```text
feature/*
    ↓
test
    ↓
dev
    ↓
main
```

### `feature/*`

Development of one feature or isolated fix.

### `test`

Integration environment.

All completed feature branches are merged here after their feature-level quality gate.

The purpose of `test` is to verify that independently developed components work together.

### `dev`

Staging/manual verification environment.

The team manually tests the integrated application here, including:

- UI consistency,
- real workflows,
- mobile behavior,
- navigation,
- user experience,
- external integrations,
- and regression behavior.

### `main`

Production.

Only code that has successfully passed the `test` and `dev` gates may reach `main`.

---

# 3. Standard Feature Lifecycle

Every feature must follow this lifecycle.

```text
1. Understand requirement
        ↓
2. Inspect IDEA.md
        ↓
3. Inspect ARCHITECTURE.md / existing code
        ↓
4. Create feature branch
        ↓
5. Implement smallest correct solution
        ↓
6. Write tests while implementing
        ↓
7. Run feature-level test/security/optimization gate
        ↓
8. Review entire feature for consistency and exposure
        ↓
9. Update context.md
        ↓
10. Merge feature branch → test
        ↓
11. Run integration/component/system tests on test
        ↓
12. Resolve integration regressions
        ↓
13. Merge test → dev
        ↓
14. Manual end-to-end/UI/staging validation
        ↓
15. Approve release candidate
        ↓
16. Merge dev → main
        ↓
17. Deploy / tag release
```

The final three gates of **every feature/module implementation** are mandatory:

### Third-last step — Quality Gate

Detailed testing, integration verification, security/vulnerability checks, performance checks, and optimization.

### Second-last step — Consistency Review

Re-read the feature and affected system as a whole. Verify:

- no exposed keys,
- no duplicated logic,
- no unnecessary code,
- no broken existing behavior,
- no architectural inconsistency,
- no accidental API changes,
- no untracked migration,
- no incomplete TODOs,
- no debug code,
- no temporary files,
- no security regression.

### Last step — Context + Git Gate

Before merging to `test`:

- update `context.md`,
- update `repeated bugs.md` when applicable,
- commit the feature,
- push the feature branch,
- create/merge the PR into `test`,
- preserve test evidence.

---

# 4. Code Quality Rules

The repository must remain clean.

## 4.1 Prefer simple logic

If a correct implementation requires 5–10 clear lines, do not create 100 lines of unnecessary abstraction.

However, "shorter" does not mean "clever."

The preferred code is:

> minimal, readable, testable, maintainable, and correct.

---

## 4.2 No duplicate logic

Before adding a function:

1. Search the repository.
2. Determine whether the behavior already exists.
3. Reuse or refactor the existing implementation if appropriate.
4. Do not create duplicate utilities.

---

## 4.3 No dead code

Do not leave:

- unused imports,
- unused functions,
- unused classes,
- abandoned experiments,
- commented-out old implementations,
- temporary debugging code.

---

## 4.4 No premature abstraction

Do not create an abstraction simply because it might be useful later.

Create abstractions when:

- duplication exists,
- a boundary is architecturally meaningful,
- testing requires isolation,
- or a future replacement is explicitly part of the architecture.

---

## 4.5 No hard-coded personal logic

Never hard-code:

```text
Akif
Hamza
Pandas
DSA
University
COMSATS
specific timetable
specific roadmap
```

into the core product.

The three founders are test users, not product assumptions.

---

# 5. Centralized Agent Context System

The repository will contain:

```text
context.md
repeated bugs.md
```

These files are part of the engineering workflow.

---

# 6. `context.md`

`context.md` is the centralized short-term engineering memory.

It should contain concise, high-value context.

Whenever a feature is ready to move from its feature branch into `test`, update `context.md`.

Each entry should normally be 3–4 lines.

Recommended format:

```text
## [DATE] — [FEATURE]

Changed:
[What was implemented.]

Issue / Root Cause:
[What problem was found and why it happened.]

Resolution:
[What was changed and why this logic was selected.]

Affected:
[Files/modules/API/schema affected.]
```

Example:

```text
## 2026-09-25 — Calendar Sync

Changed:
Added Google Calendar event synchronization.

Issue / Root Cause:
Duplicate events were created because the sync process did not persist the
provider event ID before retrying.

Resolution:
Added provider_event_id uniqueness and idempotent synchronization.

Affected:
calendar service, calendar_events table, Google integration.
```

The purpose is not to create a diary.

The purpose is to allow a new agent/model/developer to understand:

- what was recently changed,
- why it was changed,
- what problem was encountered,
- and where the change lives.

---

# 7. `repeated bugs.md`

This file records recurring architectural or implementation failures.

It should not contain every ordinary bug.

It should contain bugs that indicate a pattern.

Example:

```text
# Repeated Bugs

## Calendar State Regression

Problem:
Changing calendar rendering repeatedly breaks task-block positioning.

Why it keeps happening:
Calendar UI and scheduling state are coupled inside the same widget.

Recurring Fix:
Separate calendar presentation from schedule state and consume a stable
calendar view model.

Permanent Action:
Refactor the calendar boundary before adding more rendering features.
```

Before testing a new feature:

1. Read `repeated bugs.md`.
2. Identify relevant recurring failure patterns.
3. Add regression tests where applicable.
4. Confirm the current change does not reproduce them.

After V1, perform a dedicated repeated-bug review.

---

# 8. Project Phase 0 — Documentation and Design Freeze

Before writing application code, establish the engineering foundation.

## Step 0.1 — Freeze `IDEA.md`

Verify that:

- product purpose is clear,
- stack is clear,
- modules are clear,
- scheduler ownership is clear,
- AI boundaries are clear,
- external integrations are optional,
- mobile-first architecture is clear.

Do not implement before resolving major ambiguity.

## Step 0.2 — Create architecture documentation

Create:

```text
ARCHITECTURE.md
```

It should define:

- system components,
- boundaries,
- data flow,
- module ownership,
- API boundaries,
- scheduler boundary,
- AI boundary,
- integration boundary,
- deployment topology.

## Step 0.3 — Create database specification

Create:

```text
DATABASE_SCHEMA.md
```

Define:

- tables,
- columns,
- types,
- relationships,
- indexes,
- ownership,
- constraints,
- migration strategy.

## Step 0.4 — Create API specification

Create:

```text
API_SPECIFICATION.md
```

Define:

- endpoints,
- request models,
- response models,
- authentication,
- authorization,
- error codes,
- pagination,
- idempotency.

## Step 0.5 — Create security baseline

Document:

- authentication model,
- authorization model,
- RLS strategy,
- secrets strategy,
- file upload security,
- AI security,
- OAuth security,
- logging restrictions.

### Third-last — Phase 0 Quality Gate

Review all architecture documents against `IDEA.md`.

Confirm:

- no conflicting stack,
- no duplicate system,
- no new product behavior without justification,
- all core modules are represented.

### Second-last — Phase 0 Consistency Review

Read the documents as one system.

Check:

- database entities support all modules,
- API contracts match database concepts,
- security rules match deployment,
- Flutter responsibilities do not duplicate backend responsibilities,
- scheduler remains deterministic,
- AI remains an assistant.

### Last — Phase 0 Git Gate

Create the documentation branch, review it, update `context.md`, and merge into `test`.

---

# 9. Project Phase 1 — Repository Foundation

## Step 1.1 — Create repository

Create the GitHub repository with protected branches:

```text
main
dev
test
```

Set `main` and `dev` branch protection according to team policy.

## Step 1.2 — Establish repository structure

Recommended:

```text
adaptive-planner/
├── mobile/
├── backend/
├── workflows/
├── docs/
├── tests/
├── context.md
├── repeated bugs.md
├── IDEA.md
├── PLANNING.md
├── README.md
├── .gitignore
└── .github/
    └── workflows/
```

## Step 1.3 — Configure Flutter project

Create the Flutter application inside `mobile/`.

Configure:

- package identity,
- environments,
- linting,
- formatting,
- test structure.

## Step 1.4 — Configure FastAPI project

Create the backend inside `backend/`.

Configure:

```text
app/
tests/
migrations/
pyproject.toml
```

## Step 1.5 — Establish configuration system

Separate:

```text
development
test
staging/dev
production
```

Never commit secrets.

## Step 1.6 — Establish CI

CI should initially run:

- Flutter formatting,
- Flutter analyzer,
- Flutter tests,
- Python linting,
- Python formatting,
- Python tests,
- dependency checks.

### Third-last — Phase 1 Quality Gate

Verify:

- clean checkout works,
- Flutter builds,
- FastAPI starts,
- CI passes,
- test commands are reproducible,
- no secrets appear in repository history/files,
- environment separation works.

### Second-last — Phase 1 Consistency Review

Check repository structure for:

- duplicate configuration,
- unnecessary dependencies,
- generated junk,
- temporary files,
- inconsistent naming,
- incorrect environment references.

### Last — Phase 1 Git Gate

Update `context.md`, record the foundation, push the feature branch, and merge into `test`.

---

# 10. Project Phase 2 — Authentication and User Profile

## Step 2.1 — Configure Supabase project

Create environment-specific Supabase projects/configuration.

Do not use production credentials during development.

## Step 2.2 — Configure authentication

Implement:

- registration,
- login,
- logout,
- session restoration,
- session expiration handling.

## Step 2.3 — Connect Flutter authentication

Build:

```text
Welcome
 ↓
Login/Register
 ↓
Authenticated App
```

Handle:

- loading,
- invalid credentials,
- network failure,
- expired session.

## Step 2.4 — Add profile

Store:

- user ID,
- display name,
- timezone,
- preferences,
- created/updated timestamps.

## Step 2.5 — Implement backend authentication verification

FastAPI must validate authenticated requests.

Never trust a user ID supplied by the client when it can be derived from the authenticated session.

## Step 2.6 — Implement ownership boundaries

Every user-owned resource must be associated with the authenticated user.

Configure appropriate Supabase RLS policies.

### Third-last — Authentication Quality Gate

Test:

- registration,
- login,
- logout,
- session restoration,
- invalid credentials,
- expired sessions,
- unauthorized API access,
- cross-user data access,
- RLS,
- token handling,
- error handling,
- rate limits.

Perform security checks for:

- token leakage,
- secrets in source,
- insecure storage,
- IDOR-style access,
- missing authorization.

### Second-last — Authentication Consistency Review

Inspect:

- Flutter auth state,
- FastAPI auth dependencies,
- Supabase policies,
- database ownership,
- environment configuration.

Confirm that no endpoint accidentally trusts client-provided ownership identifiers.

### Last — Authentication Git Gate

Update `context.md`, record any root causes/fixes, update `repeated bugs.md` if the issue is recurring, and merge the feature into `test`.

---

# 11. Project Phase 3 — Fixed Schedule and Availability

## Step 3.1 — Define schedule data model

Implement entities for:

- recurring commitments,
- calendar events,
- availability rules,
- fixed events.

## Step 3.2 — Implement recurring rules

Support recurring patterns without duplicating thousands of records unnecessarily.

The system should represent recurrence rules and generate the required time range when needed.

## Step 3.3 — Implement manual schedule creation

Allow users to create:

- fixed event,
- flexible event,
- recurring event,
- blocked time.

## Step 3.4 — Implement availability calculation

Given:

```text
fixed events
+
availability rules
```

calculate free windows.

## Step 3.5 — Implement conflict detection

Detect:

- overlapping fixed events,
- invalid time ranges,
- impossible recurrence,
- events outside valid boundaries.

## Step 3.6 — Build Flutter calendar foundation

Implement:

- daily view,
- weekly view,
- event display,
- fixed-event styling,
- free-time visualization.

### Third-last — Schedule Quality Gate

Test:

- recurring events,
- overlapping events,
- timezone boundaries,
- daylight-saving behavior where relevant,
- midnight crossings,
- weekly recurrence,
- availability generation,
- conflict detection,
- user ownership,
- database constraints.

Security checks:

- cross-user schedule access,
- unauthorized modifications,
- malformed recurrence payloads,
- oversized inputs.

Performance checks:

- weekly schedule query,
- large event sets,
- recurrence expansion efficiency.

### Second-last — Schedule Consistency Review

Confirm:

- calendar UI matches backend state,
- fixed events remain fixed,
- availability calculation is deterministic,
- no duplicate scheduling logic exists,
- timezone handling is centralized.

### Last — Schedule Git Gate

Update `context.md`, record recurring issues, merge the feature branch into `test`.

---

# 12. Project Phase 4 — Goals

## Step 4.1 — Create goal model

Support:

- title,
- description,
- category,
- target date,
- priority,
- status.

## Step 4.2 — Build goal API

Implement CRUD operations with authorization.

## Step 4.3 — Build Flutter goal UI

Implement:

- goal list,
- goal details,
- create/edit,
- progress display.

## Step 4.4 — Connect goals to user ownership

A user can only access their own goals unless shared-workspace functionality is explicitly implemented later.

## Step 4.5 — Add target validation

Validate:

- dates,
- priorities,
- supported categories,
- ownership.

### Third-last — Goal Quality Gate

Test:

- CRUD,
- authorization,
- validation,
- deletion,
- progress,
- target dates,
- empty states,
- offline behavior.

Security:

- IDOR,
- unauthorized updates,
- malformed requests,
- data leakage.

### Second-last — Goal Consistency Review

Check that:

- goal categories remain generic,
- no personal roadmap is hard-coded,
- API/database/UI representations agree.

### Last — Goal Git Gate

Update context and repeated-bug records where applicable, then merge into `test`.

---

# 13. Project Phase 5 — Roadmaps and Roadmap Items

## Step 5.1 — Create roadmap hierarchy

Implement:

```text
Goal
 ↓
Roadmap
 ↓
Roadmap Item
```

Support nested or ordered items where justified by the data model.

## Step 5.2 — Implement roadmap CRUD

Create:

- roadmap,
- item,
- edit,
- reorder,
- progress,
- status.

## Step 5.3 — Implement dependencies/prerequisites

Allow roadmap items to define prerequisites.

Prevent invalid dependency cycles.

## Step 5.4 — Connect roadmap items to resources

Each item may reference one or more learning resources.

## Step 5.5 — Build Flutter roadmap UI

Provide:

- tree/list representation,
- progress,
- item details,
- resource references.

### Third-last — Roadmap Quality Gate

Test:

- CRUD,
- ordering,
- dependencies,
- cycle prevention,
- authorization,
- progress updates,
- large roadmaps,
- malformed hierarchy.

Security:

- cross-user access,
- unauthorized modification,
- malicious nesting payloads.

### Second-last — Roadmap Consistency Review

Confirm:

- roadmap remains separate from schedule,
- scheduler consumes roadmap/task information rather than owning roadmap structure,
- no duplicate progress models exist.

### Last — Roadmap Git Gate

Update `context.md` and merge the feature branch into `test`.

---

# 14. Project Phase 6 — Resources

## Step 6.1 — Implement resource model

Support:

- title,
- URL,
- type,
- provider,
- goal relation,
- roadmap relation,
- progress,
- metadata.

## Step 6.2 — Implement resource CRUD

Add secure validation.

## Step 6.3 — Implement resource association

Allow resources to connect to:

- goals,
- roadmap items,
- tasks.

## Step 6.4 — Implement manual progress

Initially support:

- percentage,
- current item,
- notes/status.

Automated provider tracking comes later.

## Step 6.5 — Build resource UI

Implement:

- resource list,
- resource details,
- add/edit,
- progress.

### Third-last — Resource Quality Gate

Test:

- URL validation,
- resource CRUD,
- ownership,
- progress,
- malformed URLs,
- large metadata,
- external link handling.

Security:

- malicious URLs,
- script injection in displayed metadata,
- unauthorized access.

### Second-last — Resource Consistency Review

Confirm resource data is reusable by:

- goals,
- roadmaps,
- tasks,
- future YouTube/Notion integrations.

Avoid provider-specific assumptions in the core model.

### Last — Resource Git Gate

Update context, record recurring bugs, and merge into `test`.

---

# 15. Project Phase 7 — Weekly Targets

## Step 7.1 — Define weekly target model

A target should represent an outcome or measurable workload.

Examples:

```text
5 hours of Pandas
4 DSA sessions
3 lectures
1 assignment
```

## Step 7.2 — Connect targets to goals/tasks

Targets should reference the underlying work rather than duplicating task state.

## Step 7.3 — Calculate target progress

Use actual completed work.

Do not manually maintain duplicate progress numbers.

## Step 7.4 — Build weekly target UI

Display:

- target,
- progress,
- remaining amount,
- deadline/week boundary.

### Third-last — Weekly Target Quality Gate

Test:

- week boundaries,
- timezone,
- progress calculations,
- task association,
- partial completion,
- duplicate target prevention.

Security and authorization checks must be included.

### Second-last — Weekly Target Consistency Review

Ensure weekly targets do not become a second task system.

The target must summarize/organize work, not duplicate it.

### Last — Weekly Target Git Gate

Update context and merge into `test`.

---

# 16. Project Phase 8 — Task Engine

## Step 8.1 — Implement task model

Fields must support:

- title,
- description,
- goal,
- roadmap item,
- estimated minutes,
- remaining minutes,
- priority,
- deadline,
- status,
- preferred time,
- energy requirement.

## Step 8.2 — Implement task CRUD

Create:

- create,
- edit,
- complete,
- skip,
- cancel,
- restore where appropriate.

## Step 8.3 — Implement remaining effort

A task must distinguish:

```text
original estimate
remaining effort
actual completed effort
```

This is essential for rescheduling.

## Step 8.4 — Implement dependencies

Prevent a dependent task from being scheduled before its prerequisites when the dependency is active.

## Step 8.5 — Implement task sessions

A task can be split across multiple schedule blocks.

## Step 8.6 — Build task UI

Implement:

- list,
- details,
- status,
- deadline,
- completion,
- session progress.

### Third-last — Task Quality Gate

Test:

- CRUD,
- completion,
- partial completion,
- remaining effort,
- dependencies,
- deadlines,
- authorization,
- concurrent updates,
- offline synchronization.

Security:

- ownership,
- malformed IDs,
- unauthorized task modification,
- input validation.

Performance:

- task list pagination,
- indexed queries.

### Second-last — Task Consistency Review

Check:

- no duplicated progress logic,
- tasks remain separate from calendar blocks,
- tasks remain separate from goals and roadmaps,
- scheduler can consume tasks cleanly.

### Last — Task Git Gate

Update `context.md`, update `repeated bugs.md` if needed, then merge into `test`.

---

# 17. Project Phase 9 — Scheduler V1

This is the core feature and should be implemented incrementally.

## Step 9.1 — Define scheduler input contract

Create a stable `PlanningContext` containing:

```text
User preferences
Fixed events
Availability
Tasks
Goals
Deadlines
Dependencies
Weekly targets
Existing schedule
```

## Step 9.2 — Generate free time slots

Input:

```text
fixed events
availability
```

Output:

```text
available windows
```

## Step 9.3 — Build hard constraint validator

Reject:

- overlapping fixed events,
- unavailable time,
- sleep conflicts,
- locked-event conflicts,
- dependency violations.

## Step 9.4 — Build task scoring

Create deterministic scoring for:

- deadline urgency,
- priority,
- remaining effort,
- dependency importance,
- overdue state.

Do not use an LLM for scoring.

## Step 9.5 — Build slot suitability scoring

Consider:

- preferred time,
- energy requirement,
- session duration,
- context switching,
- user preferences.

## Step 9.6 — Allocate tasks

Generate schedule blocks.

Tasks may be split.

## Step 9.7 — Validate generated schedule

Run the generated plan through the same hard-constraint validator.

## Step 9.8 — Persist schedule

Use transactions.

Do not partially save a schedule.

## Step 9.9 — Build schedule generation API

Example conceptual endpoint:

```text
POST /api/v1/schedule/generate
```

## Step 9.10 — Build schedule UI

Display:

- generated blocks,
- task relation,
- duration,
- reason/context where appropriate,
- conflicts.

### Third-last — Scheduler Quality Gate

This gate must be extensive.

Test:

- fixed commitments,
- availability,
- deadlines,
- priority,
- dependencies,
- task splitting,
- hard constraints,
- soft constraints,
- empty availability,
- overloaded workloads,
- impossible deadlines,
- timezone,
- midnight boundaries,
- repeated generation,
- deterministic results,
- transaction safety.

Run unit tests for every scheduler component.

Run integration tests against real database models.

Run property/edge-case tests where practical.

Security:

- authorization,
- malicious task payloads,
- resource exhaustion,
- schedule-generation rate limits,
- cross-user data isolation.

Performance:

- schedule generation latency,
- large task sets,
- large recurring-event sets.

Optimization:

- remove duplicate scoring calculations,
- avoid repeated database queries,
- keep scheduling logic deterministic and readable.

### Second-last — Scheduler Consistency Review

Read the entire scheduling flow:

```text
Database
 ↓
PlanningContext
 ↓
Availability
 ↓
Constraints
 ↓
Scoring
 ↓
Allocation
 ↓
Validation
 ↓
Persistence
 ↓
UI
```

Confirm every layer has one responsibility.

Confirm no scheduling decisions exist in Flutter or LLM prompts.

Confirm no hard-coded user behavior exists.

### Last — Scheduler Git Gate

Document:

- algorithm,
- edge cases,
- known limitations,
- fixes,
- test results

in `context.md`.

If a recurring scheduler bug was discovered, add it to `repeated bugs.md`.

Merge into `test`.

---

# 18. Project Phase 10 — Dynamic Rescheduling

## Step 10.1 — Record actual execution

Capture:

- planned duration,
- actual duration,
- completion status,
- remaining effort.

## Step 10.2 — Detect missed sessions

A missed session should become a rescheduling input.

## Step 10.3 — Detect partial completion

Example:

```text
Planned: 60 min
Completed: 35 min
Remaining: 25 min
```

## Step 10.4 — Add new tasks/deadlines as schedule events

The scheduler must be able to regenerate affected periods.

## Step 10.5 — Implement selective recalculation

Do not regenerate the user's entire history unnecessarily.

Recalculate the smallest affected planning horizon that preserves correctness.

## Step 10.6 — Preserve locked/fixed events

Dynamic rescheduling must never silently move hard constraints.

## Step 10.7 — Add rescheduling explanation

The user should see:

```text
Schedule updated because:
- today's task was partially completed,
- assignment deadline is tomorrow,
- 45 minutes became available Wednesday.
```

### Third-last — Dynamic Scheduling Quality Gate

Test:

- missed task,
- partial task,
- newly created task,
- moved deadline,
- unexpected fixed event,
- reduced availability,
- increased availability,
- overloaded week,
- impossible deadline,
- repeated rescheduling,
- idempotency.

Security:

- user ownership,
- schedule manipulation,
- concurrent updates,
- race conditions.

Performance:

- recalculation scope,
- repeated regeneration,
- database queries.

### Second-last — Dynamic Scheduling Consistency Review

Confirm:

- old schedule history is not corrupted,
- completed work remains completed,
- fixed events remain fixed,
- roadmap remains unchanged,
- only affected future work moves,
- no duplicate schedule blocks are created.

### Last — Dynamic Scheduling Git Gate

Update context and recurring bug documentation, then merge into `test`.

---

# 19. Project Phase 11 — Minimum Viable Day and Personal Preferences

## Step 11.1 — Add user workload preferences

Support:

- minimum day,
- normal day,
- deep-work day,
- preferred session duration,
- preferred breaks,
- latest work time.

## Step 11.2 — Integrate preferences into soft scoring

Preferences should influence scheduling but must not override hard constraints.

## Step 11.3 — Implement overloaded-day behavior

When workload exceeds availability:

- prioritize urgent work,
- preserve fixed commitments,
- split tasks,
- move lower-priority flexible work,
- clearly report unscheduled work.

### Third-last — Preference Quality Gate

Test conflicting preferences, overloaded days, impossible settings, and default behavior.

Security and authorization must be verified.

### Second-last — Preference Consistency Review

Confirm preferences do not create hidden hard constraints.

Confirm the scheduler remains deterministic.

### Last — Preference Git Gate

Update context and merge into `test`.

---

# 20. Project Phase 12 — Flutter Offline Cache and Synchronization

## Step 12.1 — Define locally cached entities

Start with:

- today's schedule,
- recent tasks,
- preferences,
- basic progress.

## Step 12.2 — Implement local storage

Use a structured local persistence mechanism.

Do not store secrets in plain local storage.

## Step 12.3 — Implement read fallback

When offline:

```text
Network request
 ↓
Fails
 ↓
Local cached state
```

## Step 12.4 — Implement offline write queue

Example:

```text
Complete task offline
 ↓
Local mutation
 ↓
Pending sync
 ↓
Connection restored
 ↓
Server synchronization
```

## Step 12.5 — Implement conflict handling

Define which version wins and when.

Prefer explicit server timestamps/versioning rather than hidden assumptions.

### Third-last — Offline Quality Gate

Test:

- offline launch,
- offline read,
- offline task completion,
- reconnect,
- duplicate sync,
- conflict,
- partial network failure,
- stale cache,
- cache invalidation.

Security:

- local sensitive data exposure,
- unauthorized device access considerations,
- token handling.

### Second-last — Offline Consistency Review

Confirm offline behavior never creates duplicate tasks/schedule blocks or corrupts server state.

### Last — Offline Git Gate

Update context and merge into `test`.

---

# 21. Project Phase 13 — Voice Input

## Step 13.1 — Implement Flutter microphone permission flow

Handle:

- granted,
- denied,
- permanently denied,
- unavailable.

## Step 13.2 — Capture audio

Use a controlled audio pipeline.

## Step 13.3 — Speech-to-text

Send audio through the selected speech-to-text provider.

Avoid storing raw audio unless explicitly required.

## Step 13.4 — Structured extraction

Send only necessary transcript content to the LLM.

Request schema-constrained output.

## Step 13.5 — Validate extraction

Validate:

- dates,
- durations,
- times,
- goals,
- resources,
- constraints.

## Step 13.6 — Confirmation UI

Show:

```text
I understood:
...
```

Allow:

```text
Confirm
Edit
Cancel
```

## Step 13.7 — Persist only after confirmation

AI output must not become authoritative before confirmation.

### Third-last — Voice Quality/Security Gate

Test:

- normal voice,
- noisy input,
- incomplete speech,
- ambiguous times,
- incorrect extraction,
- long transcript,
- malicious prompt content,
- empty transcript,
- provider failure.

Security:

- microphone permissions,
- transcript privacy,
- prompt injection resistance,
- schema validation,
- provider key protection,
- rate limiting,
- cost limits.

### Second-last — Voice Consistency Review

Confirm voice is only an input mechanism.

It must not bypass:

- authorization,
- validation,
- scheduler,
- user confirmation.

### Last — Voice Git Gate

Update context and merge into `test`.

---

# 22. Project Phase 14 — Timetable Image/PDF Import

## Step 14.1 — Secure file upload

Implement:

- file size limits,
- MIME validation,
- extension validation,
- private storage,
- safe file naming.

## Step 14.2 — Store file metadata

Do not place raw files inside the database.

Store them in Supabase Storage.

## Step 14.3 — Extract image/PDF content

Use OCR/Vision processing.

## Step 14.4 — Convert extraction to structured events

Validate:

```text
title
day
start
end
recurrence
fixed status
```

## Step 14.5 — Conflict validation

Detect impossible/ambiguous timetable extraction.

## Step 14.6 — User review

Show extracted events before saving.

## Step 14.7 — Persist confirmed schedule

Only confirmed data enters the user's fixed schedule.

### Third-last — Timetable Import Quality/Security Gate

Test:

- valid images,
- invalid files,
- oversized files,
- corrupt files,
- ambiguous tables,
- duplicate classes,
- overlapping classes,
- malicious files,
- private storage,
- signed URL expiry,
- extraction failures.

Security checks must include upload abuse, content-type spoofing, path traversal attempts, and unauthorized file access.

### Second-last — Timetable Consistency Review

Confirm:

```text
Upload
 ↓
Storage
 ↓
Extraction
 ↓
Validation
 ↓
Review
 ↓
Persistence
```

No step may bypass validation.

### Last — Timetable Git Gate

Update context and merge into `test`.

---

# 23. Project Phase 15 — AI Roadmap Extraction

## Step 15.1 — Accept roadmap input

Support:

- pasted text,
- uploaded document,
- optional image,
- voice description.

## Step 15.2 — Extract structure

Convert unstructured input into:

```text
Goal
Roadmap
Roadmap Items
Dependencies
Resources
Estimated effort
```

## Step 15.3 — Schema validation

Reject malformed AI output.

## Step 15.4 — User review

Display proposed roadmap.

## Step 15.5 — Persist confirmed structure

Create database records transactionally.

## Step 15.6 — Avoid duplicate resources/items

Use controlled deduplication.

### Third-last — AI Roadmap Quality/Security Gate

Test:

- valid roadmap,
- vague roadmap,
- conflicting roadmap,
- malformed AI output,
- prompt injection,
- oversized input,
- duplicate items,
- circular dependencies.

Check AI cost and latency.

### Second-last — AI Roadmap Consistency Review

Confirm AI only proposes structured data.

Confirm:

```text
AI
 ↓
Validation
 ↓
User confirmation
 ↓
Database
```

### Last — AI Roadmap Git Gate

Update context and merge into `test`.

---

# 24. Project Phase 16 — Google Calendar Integration

## Step 16.1 — Configure OAuth

Create provider credentials per environment.

Use minimum scopes.

## Step 16.2 — Implement connection flow

User chooses:

```text
Connect Google Calendar
```

Complete OAuth.

## Step 16.3 — Securely store integration state

Store provider identifiers/tokens server-side.

Protect sensitive credentials.

## Step 16.4 — Import external events

Convert Google events into internal blocked/fixed events as appropriate.

## Step 16.5 — Export planned blocks

Push selected schedule blocks to Google Calendar.

## Step 16.6 — Implement idempotency

Persist provider event IDs.

Do not create duplicates on retries.

## Step 16.7 — Handle provider failures

The internal schedule must continue working if Google is unavailable.

## Step 16.8 — Implement sync state

Track:

- last sync,
- provider event IDs,
- sync errors,
- pending changes.

### Third-last — Calendar Integration Quality/Security Gate

Test:

- OAuth,
- token expiry,
- reconnect,
- revocation,
- duplicate sync,
- changed external event,
- deleted external event,
- provider rate limit,
- provider outage,
- timezone behavior.

Security:

- OAuth redirect validation,
- token protection,
- least privilege,
- unauthorized account access,
- secret leakage.

### Second-last — Calendar Integration Consistency Review

Confirm Google Calendar is an integration, not the source of truth.

Confirm scheduler remains functional without Google.

### Last — Calendar Integration Git Gate

Update context and merge into `test`.

---

# 25. Project Phase 17 — GitHub Integration

## Step 17.1 — Configure OAuth/API access

Request minimum necessary scopes.

## Step 17.2 — Connect account

Securely associate the GitHub identity with the user.

## Step 17.3 — Select repositories

Allow users to choose which repositories relate to which goals.

## Step 17.4 — Fetch activity

Track:

- commits,
- PRs,
- repository activity.

## Step 17.5 — Store normalized activity

Do not copy unnecessary GitHub data.

## Step 17.6 — Sync incrementally

Avoid repeatedly fetching the user's entire GitHub history.

### Third-last — GitHub Quality/Security Gate

Test:

- OAuth,
- revoked access,
- rate limiting,
- API failure,
- duplicate activity,
- repository deletion,
- user disconnect.

Security:

- token protection,
- minimum scopes,
- cross-user isolation.

### Second-last — GitHub Consistency Review

Confirm GitHub activity is treated as activity evidence, not proof of learning.

### Last — GitHub Git Gate

Update context and merge into `test`.

---

# 26. Project Phase 18 — n8n Automation

## Step 18.1 — Establish webhook/API boundaries

n8n should communicate with FastAPI through controlled endpoints.

## Step 18.2 — Build first workflow

Start with one reliable workflow:

```text
Scheduled trigger
 ↓
GitHub activity
 ↓
FastAPI
 ↓
Progress/activity update
```

## Step 18.3 — Add calendar synchronization workflows

Use n8n only where it improves automation.

## Step 18.4 — Add notifications/periodic workflows

Ensure duplicate execution is harmless.

## Step 18.5 — Secure n8n

Protect:

- credentials,
- webhooks,
- execution data,
- environment variables.

### Third-last — n8n Quality/Security Gate

Test:

- retries,
- duplicate workflow execution,
- webhook authentication,
- provider failures,
- invalid payloads,
- rate limits,
- secrets.

### Second-last — n8n Consistency Review

Confirm n8n does not contain core scheduling logic.

FastAPI remains the authoritative business layer.

### Last — n8n Git Gate

Update context and merge workflow definitions into `test`.

---

# 27. Project Phase 19 — Notion Integration

## Step 19.1 — Configure Notion OAuth/access

Use minimum permissions.

## Step 19.2 — Import selected content

Support selected pages/databases.

## Step 19.3 — Map imported content

Convert supported content to application resources/tasks where appropriate.

## Step 19.4 — Avoid duplication

Store provider identifiers.

## Step 19.5 — Make sync optional

The app must function without Notion.

### Third-last — Notion Quality/Security Gate

Test:

- authorization,
- disconnect,
- revoked access,
- duplicate imports,
- malformed content,
- provider outage.

### Second-last — Notion Consistency Review

Confirm PostgreSQL remains the source of truth.

### Last — Notion Git Gate

Update context and merge into `test`.

---

# 28. Project Phase 20 — YouTube Resource Integration

## Step 20.1 — Accept playlist/video URL

Initially allow manual resource URLs.

## Step 20.2 — Add API metadata retrieval

Fetch:

- title,
- video list,
- duration,
- playlist metadata.

## Step 20.3 — Map progress

Associate current video/progress with the user's resource.

## Step 20.4 — Cache stable metadata

Do not repeatedly call the API for unchanged information.

### Third-last — YouTube Quality/Security Gate

Test:

- invalid URLs,
- unavailable videos,
- deleted videos,
- private playlists,
- API limits,
- duplicate imports,
- cache behavior.

### Second-last — YouTube Consistency Review

Confirm resource progress remains separate from actual learning claims.

### Last — YouTube Git Gate

Update context and merge into `test`.

---

# 29. Project Phase 21 — Notifications

## Step 21.1 — Define notification categories

Examples:

- upcoming session,
- deadline,
- unfinished work,
- schedule change.

## Step 21.2 — Add user preferences

Allow notification categories to be enabled/disabled.

## Step 21.3 — Implement local notifications

Use Flutter for appropriate local reminders.

## Step 21.4 — Implement push notifications

Use Firebase Cloud Messaging where server-triggered notifications are required.

## Step 21.5 — Prevent notification spam

Add deduplication and cooldown logic.

### Third-last — Notification Quality/Security Gate

Test:

- permission states,
- disabled categories,
- duplicate notifications,
- offline behavior,
- expired tokens,
- notification timing,
- timezone.

### Second-last — Notification Consistency Review

Confirm notification logic does not duplicate scheduler logic.

### Last — Notification Git Gate

Update context and merge into `test`.

---

# 30. Project Phase 22 — Personalization

## Step 22.1 — Record execution data

Track:

- planned duration,
- actual duration,
- completion,
- missed sessions,
- preferred time.

## Step 22.2 — Calculate behavioral statistics

Examples:

```text
Average actual session duration
Completion rate
Typical study time
Estimation bias
```

## Step 22.3 — Feed bounded signals into scheduler

Behavioral data may adjust soft preferences.

It must not override hard constraints.

## Step 22.4 — Make personalization explainable

Show the user why behavior changed.

### Third-last — Personalization Quality Gate

Test:

- insufficient data,
- misleading data,
- abnormal sessions,
- user preference conflicts,
- privacy,
- calculation accuracy.

### Second-last — Personalization Consistency Review

Confirm personalization does not silently change critical commitments.

### Last — Personalization Git Gate

Update context and merge into `test`.

---

# 31. Project Phase 23 — Analytics

## Step 23.1 — Define useful metrics

Track:

```text
Planned time
Completed time
Completion rate
Goal progress
Missed sessions
Rescheduled sessions
Available vs used time
```

## Step 23.2 — Build aggregation queries

Do not calculate expensive historical analytics on every dashboard request.

## Step 23.3 — Cache appropriate summaries

Use cache only where useful.

## Step 23.4 — Build analytics UI

Keep it actionable and simple.

### Third-last — Analytics Quality/Security Gate

Test:

- date ranges,
- timezone,
- aggregation correctness,
- large datasets,
- cache invalidation,
- cross-user isolation.

### Second-last — Analytics Consistency Review

Confirm metrics are based on actual stored data and are not duplicated across modules.

### Last — Analytics Git Gate

Update context and merge into `test`.

---

# 32. Project Phase 24 — Shared Workspace Foundation

This is not required for the initial personal V1.

Only implement after the core personal planning system is stable.

## Step 24.1 — Define workspace model

```text
Workspace
 ├── owner
 ├── members
 └── roles
```

## Step 24.2 — Add explicit sharing

Users choose what is shared.

## Step 24.3 — Implement role-based access

Do not expose personal schedules by default.

### Third-last — Shared Workspace Quality Gate

Test:

- owner permissions,
- member permissions,
- removal,
- invitation,
- data isolation.

### Second-last — Shared Workspace Consistency Review

Confirm shared functionality does not weaken the personal privacy model.

### Last — Shared Workspace Git Gate

Update context and merge into `test`.

---

# 33. Project Phase 25 — Caching and Performance Optimization

Caching is introduced only where measurement justifies it.

## Step 25.1 — Measure baseline

Measure:

- API latency,
- scheduler latency,
- database queries,
- dashboard response time,
- external API latency.

## Step 25.2 — Optimize database

Add:

- indexes,
- query optimization,
- pagination,
- selective loading.

## Step 25.3 — Optimize scheduler

Remove repeated calculations.

Avoid unnecessary database round trips.

## Step 25.4 — Add caching where justified

Potential cache candidates:

- stable external metadata,
- dashboard summaries,
- expensive calculations.

## Step 25.5 — Add Redis only when required

Do not introduce infrastructure without a real need.

### Third-last — Performance Quality Gate

Run:

- load tests,
- API benchmarks,
- scheduler benchmarks,
- database query analysis,
- memory checks.

Security checks must ensure cache keys cannot expose another user's data.

### Second-last — Performance Consistency Review

Confirm optimization has not:

- changed business behavior,
- introduced stale data,
- bypassed authorization,
- duplicated state,
- increased complexity unnecessarily.

### Last — Performance Git Gate

Update context and merge into `test`.

---

# 34. Project Phase 26 — Production Security Hardening

This phase is mandatory before real external users.

## Step 26.1 — Authentication audit

Review all authentication flows.

## Step 26.2 — Authorization audit

Test every user-owned endpoint for cross-user access.

## Step 26.3 — Database/RLS audit

Verify RLS policies.

## Step 26.4 — Secret audit

Search:

- source,
- Git history,
- configuration,
- CI logs

for accidental secret exposure.

## Step 26.5 — Dependency audit

Update vulnerable dependencies where safe.

## Step 26.6 — Input validation audit

Test malformed and malicious payloads.

## Step 26.7 — File upload audit

Test:

- oversized files,
- invalid MIME,
- malicious content,
- path traversal,
- unauthorized downloads.

## Step 26.8 — AI security audit

Test:

- prompt injection,
- malicious extracted data,
- schema bypass,
- excessive input,
- unauthorized context leakage.

## Step 26.9 — OAuth audit

Verify:

- redirect URI,
- scopes,
- token storage,
- revocation,
- disconnect behavior.

### Third-last — Security Quality Gate

Perform a complete security test pass.

Check at minimum:

```text
Authentication
Authorization
RLS
IDOR
Input validation
Rate limiting
Secrets
OAuth
File uploads
AI prompt injection
CORS
Error leakage
Dependency vulnerabilities
Logging leakage
Data isolation
```

Fix findings before proceeding.

### Second-last — Security Consistency Review

Review the entire system, not only the security module.

Confirm security boundaries remain intact across:

```text
Flutter
FastAPI
Supabase
AI
n8n
Google
GitHub
Notion
Storage
Notifications
```

### Last — Security Git Gate

Document findings and resolutions in `context.md`.

Record recurring vulnerabilities in `repeated bugs.md`.

Merge only after the security gate passes.

---

# 35. Project Phase 27 — Production Observability

## Step 27.1 — Structured logging

Implement safe structured logs.

## Step 27.2 — Request IDs

Track requests across services.

## Step 27.3 — Health endpoints

Implement:

```text
/health
/ready
```

## Step 27.4 — Error monitoring

Integrate Sentry or equivalent.

## Step 27.5 — Metrics

Track:

- latency,
- error rate,
- scheduler duration,
- background job failures,
- external API failures.

### Third-last — Observability Quality Gate

Simulate:

- API failure,
- database failure,
- external API timeout,
- worker failure,
- malformed requests.

Confirm failures are visible without exposing sensitive data.

### Second-last — Observability Consistency Review

Confirm logs are:

- useful,
- non-duplicated,
- non-sensitive,
- correlated by request/job IDs.

### Last — Observability Git Gate

Update context and merge into `test`.

---

# 36. Project Phase 28 — Background Jobs and Queue Scaling

Only introduce a queue when asynchronous workloads justify it.

## Step 28.1 — Identify long-running operations

Examples:

- AI extraction,
- large imports,
- integrations,
- analytics.

## Step 28.2 — Define job model

Track:

```text
queued
running
completed
failed
retrying
```

## Step 28.3 — Implement retry policy

Retries must be safe.

## Step 28.4 — Implement idempotency

Repeated jobs must not duplicate data.

## Step 28.5 — Add workers

Scale workers independently when required.

### Third-last — Queue Quality Gate

Test:

- retry,
- failure,
- duplicate execution,
- worker crash,
- timeout,
- poison job,
- provider outage.

### Second-last — Queue Consistency Review

Confirm queue processing cannot bypass business rules or authorization.

### Last — Queue Git Gate

Update context and merge into `test`.

---

# 37. Project Phase 29 — Final Integration Test on `test`

At this stage, all V1 components should be integrated.

The `test` branch becomes the complete integrated candidate.

## Step 29.1 — Build complete environment

Deploy `test` to an isolated test environment.

## Step 29.2 — Run unit tests

All backend and Flutter unit tests.

## Step 29.3 — Run integration tests

Test:

- API + database,
- auth + database,
- scheduler + tasks,
- scheduler + availability,
- integrations + backend.

## Step 29.4 — Run component tests

Test complete modules:

```text
Authentication
Calendar
Goals
Roadmaps
Resources
Tasks
Scheduler
AI
Integrations
Notifications
```

## Step 29.5 — Run end-to-end tests

Critical flow:

```text
Register
 ↓
Onboard
 ↓
Create fixed schedule
 ↓
Create goal
 ↓
Create roadmap
 ↓
Add resource
 ↓
Create weekly target
 ↓
Create tasks
 ↓
Generate schedule
 ↓
Complete partially
 ↓
Reschedule
 ↓
Add new deadline
 ↓
Regenerate
```

## Step 29.6 — Run regression suite

Every previously fixed important bug must have a regression test where practical.

## Step 29.7 — Run security suite

Repeat security checks against the integrated application.

## Step 29.8 — Run performance tests

Check realistic workloads for the three founding users and larger synthetic datasets.

### Third-last — Full Integration Quality Gate

No feature is considered integrated until:

- unit tests pass,
- integration tests pass,
- component tests pass,
- E2E tests pass,
- security checks pass,
- performance checks pass,
- no critical vulnerabilities remain,
- no unexplained test failures remain.

### Second-last — Full System Consistency Review

Read:

```text
IDEA.md
PLANNING.md
ARCHITECTURE.md
DATABASE_SCHEMA.md
API_SPECIFICATION.md
context.md
repeated bugs.md
```

Then inspect the actual code.

Verify:

- implementation matches architecture,
- architecture matches IDEA,
- no undocumented module exists,
- no duplicate business logic exists,
- no secret is exposed,
- no debug code remains,
- no dead code remains,
- no temporary workaround is untracked,
- migrations are complete,
- API contracts are consistent.

### Last — Test-to-Dev Gate

After all automated checks pass:

```text
test
 ↓
PR
 ↓
dev
```

The `dev` branch becomes the staging/manual inspection environment.

---

# 38. Project Phase 30 — `dev` Manual Validation

This is the human acceptance phase.

## Step 30.1 — Deploy `dev`

Use production-like configuration with staging credentials/data.

## Step 30.2 — Test onboarding manually

Each founding user should create their own account and enter their real context.

## Step 30.3 — Test real schedules

Use:

- real timetable,
- real availability,
- real goals,
- real resources,
- real deadlines.

## Step 30.4 — Test dynamic behavior

Intentionally:

- miss a session,
- complete partially,
- add a task,
- move a deadline,
- add a calendar event,
- disconnect an integration.

Observe the result.

## Step 30.5 — Test UI consistency

Check:

- typography,
- spacing,
- navigation,
- loading states,
- error states,
- empty states,
- animations,
- accessibility,
- responsive behavior.

## Step 30.6 — Test mobile conditions

Test:

- slow network,
- offline mode,
- app restart,
- background/resume,
- notification behavior.

### Third-last — Manual Production-Readiness Gate

All critical user journeys must work manually.

No critical:

- crash,
- data loss,
- security issue,
- schedule corruption,
- duplicate event,
- broken navigation

may remain.

### Second-last — Final Consistency Review

The team leader/owner reviews:

- code,
- UI,
- architecture,
- context,
- bugs,
- security,
- deployment configuration.

Any inconsistency sends the relevant feature back to its feature branch rather than being patched directly on `dev`.

### Last — Dev-to-Main Gate

Only after manual approval:

```text
dev
 ↓
PR
 ↓
main
```

No direct commit.

---

# 39. Project Phase 31 — Production Release

## Step 31.1 — Production environment verification

Confirm:

- production database,
- production secrets,
- OAuth configuration,
- storage,
- AI provider,
- n8n,
- notifications.

## Step 31.2 — Run database migrations

Apply only reviewed migrations.

## Step 31.3 — Build Flutter release

Generate:

```text
AAB
```

for Play Store.

APK remains available for internal testing.

## Step 31.4 — Tag release

Example:

```text
v0.1.0
```

## Step 31.5 — Deploy backend

Deploy the exact code that passed `dev`.

### Third-last — Production Verification Gate

Run:

- smoke tests,
- authentication,
- database connectivity,
- schedule generation,
- task creation,
- notification,
- health checks,
- monitoring,
- critical integrations.

### Second-last — Production Consistency Review

Confirm production exactly corresponds to the approved release candidate.

No unreviewed code or configuration should differ.

### Last — Production Release Gate

Merge/deploy through the protected production workflow.

Record the release in `context.md`.

---

# 40. Post-V1 Repeated Bug Analysis

After V1 is used by the founding users, perform a dedicated review.

## Step 40.1 — Collect recurring bugs

Search:

- `context.md`,
- issue tracker,
- commits,
- support notes,
- test failures.

## Step 40.2 — Group by root cause

Example:

```text
Calendar bugs
State-management bugs
API synchronization bugs
Scheduler bugs
UI regression bugs
Integration bugs
```

## Step 40.3 — Update `repeated bugs.md`

For every repeated issue:

```text
Problem
Why it repeats
Root cause
Current fix
Permanent architectural fix
Regression test
```

## Step 40.4 — Convert repeated bugs into regression tests

A bug that has repeated should become a test whenever technically appropriate.

## Step 40.5 — Refactor systemic problems

If the same file/module repeatedly causes regressions, do not keep patching it.

Refactor the underlying boundary.

### Third-last — Repeated-Bug Quality Gate

Confirm every identified recurring bug has:

- root cause,
- reproducible test,
- fix,
- regression protection.

### Second-last — Repeated-Bug Consistency Review

Check whether the recurring issues indicate a deeper architecture problem.

### Last — Repeated-Bug Git Gate

Update both:

```text
context.md
repeated bugs.md
```

and merge the corrective work through the normal branch process.

---

# 41. Final Repository Structure

The repository should eventually resemble:

```text
adaptive-planner/
│
├── mobile/
│   ├── lib/
│   │   ├── core/
│   │   └── features/
│   ├── test/
│   └── pubspec.yaml
│
├── backend/
│   ├── app/
│   │   ├── api/
│   │   │   └── v1/
│   │   ├── core/
│   │   ├── models/
│   │   ├── schemas/
│   │   ├── repositories/
│   │   ├── services/
│   │   ├── integrations/
│   │   ├── scheduler/
│   │   ├── ai/
│   │   └── workers/
│   ├── tests/
│   ├── migrations/
│   └── pyproject.toml
│
├── workflows/
│   └── n8n/
│
├── docs/
│   ├── ARCHITECTURE.md
│   ├── DATABASE_SCHEMA.md
│   ├── API_SPECIFICATION.md
│   └── SECURITY.md
│
├── .github/
│   └── workflows/
│
├── IDEA.md
├── PLANNING.md
├── context.md
├── repeated bugs.md
├── README.md
└── .gitignore
```

---

# 42. Final Git Branch Model

The permanent branch structure is:

```text
                         ┌───────────────┐
                         │     main      │
                         │  PRODUCTION   │
                         └───────▲───────┘
                                 │
                              approved
                                 │
                         ┌───────┴───────┐
                         │      dev      │
                         │   STAGING     │
                         └───────▲───────┘
                                 │
                            integrated
                                 │
                         ┌───────┴───────┐
                         │     test      │
                         │ INTEGRATION   │
                         └───────▲───────┘
                                 │
                         feature completed
                                 │
               ┌─────────────────┼─────────────────┐
               │                 │                 │
               ▼                 ▼                 ▼
       feature/auth      feature/tasks     feature/scheduler
```

Rules:

```text
No direct main commits.
No direct dev commits for feature implementation.
No direct test commits for feature implementation.
Every feature has its own branch.
Every feature passes its feature-level gate.
Every feature is integrated into test.
test passes full automated integration.
test moves to dev.
dev is manually inspected.
dev moves to main.
```

---

# 43. Context Update Protocol

Before a feature branch is merged into `test`:

```text
1. Complete implementation.
2. Run feature tests.
3. Run security checks.
4. Run optimization checks.
5. Review entire feature.
6. Update context.md.
7. Update repeated bugs.md if applicable.
8. Commit context changes with the feature.
9. Push feature branch.
10. Open/merge PR into test.
```

This guarantees that the central context reflects the code that is entering integration.

---

# 44. Commit Convention

Use clear commits.

Examples:

```text
feat(auth): add Supabase session handling
feat(tasks): add task CRUD
feat(scheduler): implement slot allocation
fix(calendar): prevent duplicate event sync
test(scheduler): add deadline conflict cases
refactor(api): extract task service
docs(context): record calendar sync root cause
```

Avoid:

```text
update
changes
final
fix
working
stuff
```

---

# 45. Pull Request Requirements

Every PR must contain:

```text
Purpose
Changes
Files/modules affected
Testing performed
Security checks
Performance considerations
Database migration notes
Known limitations
```

For UI changes:

- screenshots/video where useful.

For API changes:

- request/response examples.

For scheduler changes:

- test scenarios and expected behavior.

---

# 46. Production Readiness Definition

The system is production-ready only when all of the following are true:

```text
[ ] Core features work
[ ] Unit tests pass
[ ] Integration tests pass
[ ] Component tests pass
[ ] E2E tests pass
[ ] Security tests pass
[ ] No critical vulnerabilities remain
[ ] Secrets are protected
[ ] Database migrations are reproducible
[ ] APIs are documented
[ ] Error handling is consistent
[ ] Logging is safe
[ ] Monitoring is active
[ ] Performance is acceptable
[ ] External integrations fail gracefully
[ ] Offline behavior is tested
[ ] Backups/recovery are considered
[ ] CI passes
[ ] dev manual testing passes
[ ] No direct main commits exist
[ ] context.md is updated
[ ] repeated bugs.md is updated
[ ] No junk/dead/debug code remains
[ ] No unexplained TODOs remain in release code
```

---

# 47. Definition of "Clean Code" for This Project

A clean implementation means:

```text
Correct
Readable
Minimal
Tested
Secure
Reusable where appropriate
Not duplicated
Not over-engineered
Observable
Documented
Consistent with architecture
```

We do **not** optimize for the smallest number of characters.

We optimize for:

> **the smallest amount of code that correctly solves the problem while remaining maintainable and production-safe.**

---

# 48. Final Development Philosophy

The project must be built using **divide and conquer**.

Every large module is divided into:

```text
Model
 ↓
API
 ↓
Service
 ↓
UI
 ↓
Integration
 ↓
Tests
 ↓
Security
 ↓
Optimization
```

Then the completed feature is integrated into the larger system.

Never attempt to implement the entire product at once.

The scheduler is not built before tasks and availability exist.

AI extraction is not built before the underlying structured models exist.

Google Calendar integration is not built before the internal calendar model exists.

Personalization is not built before execution data exists.

This dependency order prevents architectural chaos.

---

# 49. Final Implementation Order

The complete implementation order is:

```text
PHASE 0
Documentation + architecture
        ↓
PHASE 1
Repository + Flutter + FastAPI + Supabase + CI
        ↓
PHASE 2
Authentication + profile
        ↓
PHASE 3
Fixed schedule + availability
        ↓
PHASE 4
Goals
        ↓
PHASE 5
Roadmaps
        ↓
PHASE 6
Resources
        ↓
PHASE 7
Weekly targets
        ↓
PHASE 8
Tasks
        ↓
PHASE 9
Scheduler V1
        ↓
PHASE 10
Dynamic rescheduling
        ↓
PHASE 11
Personal workload preferences
        ↓
PHASE 12
Offline cache/sync
        ↓
PHASE 13
Voice
        ↓
PHASE 14
Timetable AI
        ↓
PHASE 15
Roadmap AI
        ↓
PHASE 16
Google Calendar
        ↓
PHASE 17
GitHub
        ↓
PHASE 18
n8n
        ↓
PHASE 19
Notion
        ↓
PHASE 20
YouTube
        ↓
PHASE 21
Notifications
        ↓
PHASE 22
Personalization
        ↓
PHASE 23
Analytics
        ↓
PHASE 24
Shared workspace foundation
        ↓
PHASE 25
Performance + caching
        ↓
PHASE 26
Security hardening
        ↓
PHASE 27
Observability
        ↓
PHASE 28
Background jobs / scaling
        ↓
PHASE 29
Full integration on test
        ↓
PHASE 30
Manual validation on dev
        ↓
PHASE 31
Production release
        ↓
POST-V1
Repeated-bug analysis + iteration
```

---

# 50. Final Rule

`PLANNING.md` must always remain subordinate to `IDEA.md`.

If an implementation decision appears to conflict with `IDEA.md`:

```text
STOP
 ↓
Identify conflict
 ↓
Do not silently change architecture
 ↓
Document proposed change
 ↓
Review impact
 ↓
Update IDEA.md only if product/architecture actually changed
 ↓
Update PLANNING.md
 ↓
Continue implementation
```

The purpose of this planning document is therefore not to create a second product.

It is to provide the development team and coding agents with a **controlled, sequential, test-driven, security-aware implementation path for the exact system defined in `IDEA.md`.**

The final engineering loop is:

```text
PLAN
 ↓
IMPLEMENT
 ↓
TEST
 ↓
SECURITY CHECK
 ↓
OPTIMIZE
 ↓
CONSISTENCY REVIEW
 ↓
DOCUMENT CONTEXT
 ↓
MERGE → TEST
 ↓
INTEGRATE
 ↓
TEST AGAIN
 ↓
MERGE → DEV
 ↓
MANUAL REVIEW
 ↓
MERGE → MAIN
 ↓
PRODUCTION
 ↓
OBSERVE
 ↓
LEARN
 ↓
ITERATE
```
