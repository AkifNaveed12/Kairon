# DATABASE_SCHEMA.md

# Adaptive Personal Planning System — Database Architecture

**Status:** Database design baseline  
**Source of truth:** `IDEA.md` + `PLANNING.md` + `ARCHITECTURE.md`  
**Database:** PostgreSQL via Supabase  
**Primary purpose:** Define the complete relational data model, ownership boundaries, constraints, indexes, relationships, lifecycle rules, Mermaid ER/UML diagrams, and database engineering standards that the coding agent must follow.

---

# 1. Database Design Objective

The database is the persistent source of truth for the Adaptive Personal Planning System.

It must support:

- multiple isolated users
- goals and long-term planning
- hierarchical roadmaps
- learning/work resources
- executable tasks
- task dependencies
- fixed commitments
- availability rules
- internal calendar events
- generated schedule blocks
- weekly targets
- execution/progress history
- personalization signals
- notifications
- external integrations
- OAuth/token metadata
- AI interactions
- auditability
- future analytics
- safe dynamic rescheduling

The database must remain:

> **Relational, normalized where appropriate, indexed around real access patterns, transaction-safe, tenant-isolated, and simple enough for a small engineering team to maintain.**

---

# 2. Database Architecture

```text
                        ┌──────────────────────┐
                        │      Supabase Auth   │
                        │  Authentication      │
                        └──────────┬───────────┘
                                   │ auth identity
                                   ▼
                        ┌──────────────────────┐
                        │       profiles       │
                        │ application identity │
                        └──────────┬───────────┘
                                   │
          ┌────────────────────────┼────────────────────────┐
          │                        │                        │
          ▼                        ▼                        ▼
      Planning                 Execution               Integrations
          │                        │                        │
    ┌─────┴─────┐            ┌─────┴─────┐          ┌──────┴──────┐
    │ goals     │            │ tasks      │          │ integrations│
    │ roadmaps  │            │ schedules  │          │ tokens      │
    │ resources │            │ progress   │          │ sync state  │
    └───────────┘            └────────────┘          └─────────────┘
          │                        │                        │
          └────────────────────────┼────────────────────────┘
                                   ▼
                         ┌─────────────────────┐
                         │ PostgreSQL Database │
                         │ Source of Truth     │
                         └─────────────────────┘
```

Supabase Auth owns authentication identity.

PostgreSQL owns application state.

Supabase Storage owns binary objects such as uploaded timetable files.

The application database stores metadata and references to those objects.

---

# 3. Core Database Principles

## 3.1 PostgreSQL is authoritative

The database is authoritative for:

- user profile state
- goals
- roadmaps
- tasks
- dependencies
- availability
- calendar events
- schedule blocks
- progress
- integrations
- notifications
- AI interaction records
- audit records

External services are synchronized with the database; they do not replace it.

---

# 4. Multi-Tenant Architecture

Every application record belongs to a user directly or through a parent owned by the user.

Primary ownership pattern:

```text
auth.users
    │
    ▼
profiles
    │
    ├── goals
    ├── resources
    ├── tasks
    ├── availability_rules
    ├── calendar_events
    ├── schedule_blocks
    ├── weekly_targets
    ├── progress_records
    ├── activity_records
    ├── integrations
    ├── notifications
    ├── ai_interactions
    └── audit_logs
```

For child entities:

```text
profiles
  ↓
goal
  ↓
roadmap
  ↓
roadmap_item
  ↓
task
```

Authorization must always resolve to the authenticated user's ownership.

---

# 5. UUID Strategy

Use UUIDs for application-level primary keys.

Recommended:

```sql
id uuid primary key
```

Generate UUIDs using PostgreSQL/Supabase-supported UUID generation.

Reasons:

- safe client/server separation
- no sequential information leakage
- easier distributed creation
- suitable for future horizontal scaling
- stable external references

Do not expose internal sequential database IDs for user-owned resources.

---

# 6. Timestamp Strategy

All persistent timestamps should be timezone-aware.

Use:

```sql
timestamptz
```

Store absolute timestamps in UTC.

Store the user's IANA timezone separately in:

```text
profiles.timezone
```

Example:

```text
Asia/Karachi
```

The scheduler converts local planning windows into UTC for persistence.

Never store a timezone offset as the user's permanent timezone.

---

# 7. Date vs Timestamp

Use `date` when the concept represents a calendar date rather than an exact instant.

Examples:

```text
goal target date
roadmap target date
weekly target week
task deadline date when no exact time exists
```

Use `timestamptz` when the concept represents an exact moment.

Examples:

```text
created_at
updated_at
schedule start/end
calendar event start/end
progress event timestamp
notification timestamp
integration sync timestamp
```

---

# 8. Time-Only Values

Recurring availability rules often need a local clock time.

Example:

```text
Monday 18:00–22:00
```

Use PostgreSQL `time` plus a weekday representation rather than storing arbitrary timestamps.

The user's timezone is resolved through `profiles.timezone`.

---

# 9. Core Entity Groups

The database is divided into logical groups.

## Identity

```text
profiles
```

## Planning

```text
goals
roadmaps
roadmap_items
resources
weekly_targets
```

## Execution

```text
tasks
task_dependencies
progress_records
activity_records
```

## Time / Calendar

```text
availability_rules
calendar_events
schedule_blocks
```

## Integrations

```text
integrations
integration_tokens
```

## System

```text
notifications
ai_interactions
audit_logs
```

---

# 10. Entity Relationship Diagram — Complete

```mermaid
erDiagram

    PROFILES ||--o{ GOALS : owns
    PROFILES ||--o{ RESOURCES : owns
    PROFILES ||--o{ TASKS : owns
    PROFILES ||--o{ AVAILABILITY_RULES : defines
    PROFILES ||--o{ CALENDAR_EVENTS : owns
    PROFILES ||--o{ SCHEDULE_BLOCKS : owns
    PROFILES ||--o{ WEEKLY_TARGETS : owns
    PROFILES ||--o{ PROGRESS_RECORDS : records
    PROFILES ||--o{ ACTIVITY_RECORDS : generates
    PROFILES ||--o{ INTEGRATIONS : connects
    PROFILES ||--o{ NOTIFICATIONS : receives
    PROFILES ||--o{ AI_INTERACTIONS : creates
    PROFILES ||--o{ AUDIT_LOGS : generates

    GOALS ||--o{ ROADMAPS : contains
    GOALS ||--o{ TASKS : groups

    ROADMAPS ||--o{ ROADMAP_ITEMS : contains
    ROADMAP_ITEMS ||--o{ ROADMAP_ITEMS : parent_of
    ROADMAP_ITEMS ||--o{ TASKS : produces

    TASKS ||--o{ TASK_DEPENDENCIES : depends_on
    TASKS ||--o{ TASK_DEPENDENCIES : prerequisite_for

    TASKS ||--o{ SCHEDULE_BLOCKS : scheduled_as
    TASKS ||--o{ PROGRESS_RECORDS : tracked_by
    TASKS ||--o{ ACTIVITY_RECORDS : associated_with

    CALENDAR_EVENTS ||--o{ SCHEDULE_BLOCKS : constrains
    WEEKLY_TARGETS ||--o{ TASKS : allocates_to

    INTEGRATIONS ||--o| INTEGRATION_TOKENS : has

    PROFILES {
        uuid id PK
        text timezone
        text display_name
        text avatar_url
        jsonb preferences
        timestamptz created_at
        timestamptz updated_at
    }

    GOALS {
        uuid id PK
        uuid user_id FK
        text title
        text description
        text status
        date target_date
        int priority
        timestamptz created_at
        timestamptz updated_at
    }

    ROADMAPS {
        uuid id PK
        uuid user_id FK
        uuid goal_id FK
        text title
        text description
        text status
        date target_date
        timestamptz created_at
        timestamptz updated_at
    }

    ROADMAP_ITEMS {
        uuid id PK
        uuid roadmap_id FK
        uuid parent_item_id FK
        text title
        text description
        int position
        text status
        int estimated_minutes
        date target_date
        timestamptz created_at
        timestamptz updated_at
    }

    RESOURCES {
        uuid id PK
        uuid user_id FK
        uuid goal_id FK
        uuid roadmap_id FK
        text title
        text resource_type
        text url
        text provider
        text status
        jsonb metadata
        timestamptz created_at
        timestamptz updated_at
    }

    TASKS {
        uuid id PK
        uuid user_id FK
        uuid goal_id FK
        uuid roadmap_item_id FK
        uuid weekly_target_id FK
        text title
        text description
        text status
        text priority
        int original_estimate_minutes
        int remaining_minutes
        timestamptz deadline
        boolean is_locked
        timestamptz created_at
        timestamptz updated_at
    }

    TASK_DEPENDENCIES {
        uuid id PK
        uuid task_id FK
        uuid depends_on_task_id FK
        text dependency_type
        timestamptz created_at
    }

    AVAILABILITY_RULES {
        uuid id PK
        uuid user_id FK
        int weekday
        time start_time
        time end_time
        boolean is_active
        date valid_from
        date valid_until
        timestamptz created_at
        timestamptz updated_at
    }

    CALENDAR_EVENTS {
        uuid id PK
        uuid user_id FK
        text source
        text external_event_id
        text title
        timestamptz start_at
        timestamptz end_at
        boolean is_fixed
        boolean is_all_day
        text sync_status
        jsonb metadata
        timestamptz created_at
        timestamptz updated_at
    }

    SCHEDULE_BLOCKS {
        uuid id PK
        uuid user_id FK
        uuid task_id FK
        uuid calendar_event_id FK
        timestamptz start_at
        timestamptz end_at
        text status
        text source
        boolean is_locked
        uuid schedule_run_id
        timestamptz created_at
        timestamptz updated_at
    }

    WEEKLY_TARGETS {
        uuid id PK
        uuid user_id FK
        uuid goal_id FK
        date week_start
        int target_minutes
        int completed_minutes
        text status
        timestamptz created_at
        timestamptz updated_at
    }

    PROGRESS_RECORDS {
        uuid id PK
        uuid user_id FK
        uuid task_id FK
        uuid schedule_block_id FK
        int planned_minutes
        int actual_minutes
        int remaining_minutes
        text status
        timestamptz recorded_at
        timestamptz created_at
    }

    ACTIVITY_RECORDS {
        uuid id PK
        uuid user_id FK
        uuid task_id FK
        text activity_type
        int duration_minutes
        jsonb metadata
        timestamptz occurred_at
        timestamptz created_at
    }

    INTEGRATIONS {
        uuid id PK
        uuid user_id FK
        text provider
        text status
        text external_account_id
        timestamptz last_synced_at
        jsonb metadata
        timestamptz created_at
        timestamptz updated_at
    }

    INTEGRATION_TOKENS {
        uuid id PK
        uuid integration_id FK
        text encrypted_access_token
        text encrypted_refresh_token
        timestamptz expires_at
        timestamptz created_at
        timestamptz updated_at
    }

    NOTIFICATIONS {
        uuid id PK
        uuid user_id FK
        text type
        text title
        text body
        text status
        timestamptz scheduled_for
        timestamptz sent_at
        jsonb metadata
        timestamptz created_at
    }

    AI_INTERACTIONS {
        uuid id PK
        uuid user_id FK
        text interaction_type
        text provider
        text model
        jsonb input_metadata
        jsonb output_data
        text status
        int latency_ms
        timestamptz created_at
    }

    AUDIT_LOGS {
        uuid id PK
        uuid user_id FK
        text action
        text entity_type
        uuid entity_id
        jsonb metadata
        timestamptz created_at
    }
```

---

# 11. Profiles Table

## Purpose

Stores application-level user profile and planning preferences.

Authentication identity remains in Supabase Auth.

## Fields

| Field | Type | Purpose |
|---|---|---|
| `id` | UUID PK | Same identity as authenticated user |
| `display_name` | TEXT | User-facing name |
| `avatar_url` | TEXT | Optional avatar |
| `timezone` | TEXT | IANA timezone (default `UTC`) |
| `domains` | TEXT[] | Life domains chosen in onboarding (`studies, learning, work, personal, fitness, projects`) |
| `onboarding_completed` | BOOLEAN | Routes the app to onboarding vs Today |
| `preferences` | JSONB | Flexible user preferences |
| `created_at` | TIMESTAMPTZ | Creation time |
| `updated_at` | TIMESTAMPTZ | Last modification |

## Constraints

```text
id → auth.users.id
timezone must be valid application input
```

Created by the `on_auth_user_created` trigger (`handle_new_user`, security definer; display name from sign-up metadata or Google). RLS: owner select/update only; no client insert/delete. Implemented in `supabase/migrations/20261203000001_profiles_audit_jobs.sql`, which also creates `audit_logs` (backend-only, no FK so it outlives deletion), `jobs` (B4 queue; owner read-only) and the private `user-uploads` bucket.

Do not store authentication passwords here.

## 11.1 Planning Preferences constraint (planning.md Phase 10, `20261204000009_planning_preferences.sql`)

- `profiles_preferences_object_check`: `check (jsonb_typeof(preferences) = 'object')`. Empty `{}` is hydrated with normalized defaults on read (`PlanningPreferences`) and validated strictly on `PATCH /api/v1/profile`.

## 11.2 Offline Sync & Idempotency schema (planning.md Phase 11, `20261205000001_offline_sync.sql`)

- `profiles.version`: `integer not null default 1 check (version >= 1)` — monotonically incremented on `PATCH /api/v1/profile` for `If-Match`/body optimistic concurrency.
- `public.idempotency_records`: `(id, user_id, idempotency_key, method, path, request_hash, status_code, response_body, created_at)` with `unique (user_id, idempotency_key, method, path)`, owner-only RLS `(select auth.uid()) = user_id` (`TO authenticated`), and `(user_id, created_at desc)` index.
- Pull cursor indexes: `tasks_user_updated_idx (user_id, updated_at desc)` and `schedule_blocks_user_updated_idx (user_id, updated_at desc)`.

---

# 12. Goals Table

A goal represents a meaningful outcome.

Examples:

```text
Become an AI Engineer
Complete university semester
Prepare for internship
Learn backend development
```

## Fields

```text
id
user_id
title
description
status
target_date
priority
created_at
updated_at
```

## Status

Recommended initial enum:

```text
active
completed
paused
archived
```

Do not create unnecessary states.

---

## 12.1 As implemented (planning.md Phase 3, `20261204000002_goals.sql`)

```text
goals  id, user_id → auth.users (cascade), title 1–200, description ≤ 5000, category (LifeDomain set),
       target_date, priority low|normal|high, status active|planned|completed|paused|archived, completed_at,
       version, timestamps · index (user_id, status, created_at desc) · RLS owner all
```

Archive is a status (soft delete); `DELETE` hard-deletes and cascades.

`weekly_target_minutes int null check (between 15 and 5040)` added by `20261211000017_goal_weekly_hours.sql` (hours per week the scheduler keeps for the goal).

---

# 13. Roadmaps Table

A roadmap is a structured path toward a goal.

Relationship:

```text
Goal 1 ──── N Roadmaps
```

A goal may have:

```text
Learning roadmap
Project roadmap
Exam preparation roadmap
Career roadmap
```

The roadmap describes the path, not the calendar.

---

# 14. Roadmap Items

Roadmap items represent hierarchical steps.

Example:

```text
Roadmap: Learn Machine Learning

1. Python Foundations
2. NumPy
3. Pandas
4. Statistics
5. Supervised Learning
   5.1 Regression
   5.2 Classification
```

This requires a self-referencing relationship:

```text
roadmap_items.parent_item_id
        ↓
roadmap_items.id
```

The database must prevent invalid self-reference:

```text
parent_item_id != id
```

Application-level cycle detection is also required before creating parent relationships.

---

## 14.1 As implemented (planning.md Phase 4, `20261204000003_roadmaps.sql`)

```text
roadmaps                    id, user_id, goal_id → goals (cascade), title 1–200, description ≤ 400,
                            status active|completed|archived, target_date, timestamps · RLS owner all
roadmap_items               id, user_id, roadmap_id → roadmaps (cascade), parent_item_id → roadmap_items (cascade,
                            ≠ id), title 1–200, description ≤ 2000, position ≥ 0, status todo|in_progress|completed|
                            skipped, estimated_minutes 1–100000, target_date, completed_at, version, timestamps
                            · unique nulls not distinct (roadmap_id, parent_item_id, position) deferrable initially deferred
roadmap_item_prerequisites  (item_id, prerequisite_id) pk, both → roadmap_items (cascade), item ≠ prerequisite, user_id
```

Cycle checks (parents and prerequisites) and the depth limit live in `roadmaps/domain.py`.

---

# 15. Resources

Resources are materials associated with planning.

Examples:

```text
YouTube video
Course
Documentation
Book
PDF
Website
GitHub repository
Article
```

Resources may optionally connect to:

```text
goal
roadmap
```

Do not force every resource to belong to a task.

---

## 15.1 As implemented (planning.md Phase 5, `20261204000004_resources.sql`)

```text
resources       id, user_id, title 1–200, url (≤ 2048, ~* '^https?://'), type course|book|docs|video|website|article,
                provider ≤ 100, progress_percent 0–100, metadata jsonb ≤ 2 KB, timestamps · RLS owner all
resource_links  id, user_id, resource_id → resources (cascade), goal_id → goals (cascade) xor
                roadmap_item_id → roadmap_items (cascade), created_at · partial unique per target · RLS owner all
```

Deleting a goal or step drops its links, never the resource.

---

# 16. Tasks

Tasks are the smallest executable planning unit.

A task may belong to:

```text
Goal
Roadmap Item
Weekly Target
```

Ownership remains direct through:

```text
tasks.user_id
```

This direct ownership field simplifies:

- authorization
- RLS
- indexing
- queries
- tenant isolation

---

# 17. Task Effort Model

Use both:

```text
original_estimate_minutes
remaining_minutes
```

Example:

```text
Original:
120 minutes

User works:
45 minutes

Remaining:
75 minutes
```

Do not overwrite the original estimate.

This data supports personalization.

---

# 18. Task Dependencies

Dependencies use a join table.

```text
Task A
  ↓
TASK_DEPENDENCIES
  ↓
Task B
```

Example:

```text
Learn NumPy
    ↓
Complete Pandas project
```

A task cannot be scheduled before required prerequisites are satisfied if the dependency type requires completion.

---

# 19. Dependency Table

Recommended fields:

```text
id
task_id
depends_on_task_id
dependency_type
created_at
```

Initial dependency type can be:

```text
blocks
```

Future types may include:

```text
related
soft_dependency
```

Do not add future types until needed.

---

# 20. Dependency Integrity

Prevent:

```text
task_id == depends_on_task_id
```

Also prevent dependency cycles.

Example invalid graph:

```text
A → B
B → C
C → A
```

Cycle validation belongs in application logic.

The database prevents direct self-reference, while the service layer validates graph consistency.

---

# 21. Availability Rules

Availability represents recurring user availability.

Example:

```text
Monday
18:00–22:00

Wednesday
19:00–21:00
```

Fields:

```text
weekday
start_time
end_time
valid_from
valid_until
is_active
```

The scheduler converts recurring rules into actual free slots for a planning window.

---

# 22. Availability Constraints

Require:

```text
start_time < end_time
weekday within valid range
valid_from <= valid_until
```

Overlapping rules should either:

- be merged at application level, or
- be rejected according to the chosen UX model.

The scheduler must never double-count overlapping availability.

---

# 23. Calendar Events

Internal calendar events represent fixed or external commitments.

Examples:

```text
University lecture
Meeting
Appointment
Gym
Exam
Personal commitment
Google Calendar event
```

Important fields:

```text
source
external_event_id
start_at
end_at
is_fixed
sync_status
```

The internal calendar is the scheduler's source of truth.

---

# 24. External Event Identity

For external calendar events, use:

```text
provider/source
+
external_event_id
```

to identify the provider object.

A uniqueness constraint should prevent duplicate imports for the same provider/account where appropriate.

---

## 24.1 As implemented (planning.md Phase 2, `20261204000001_fixed_schedule.sql`)

```text
availability_rules  id, user_id → auth.users (cascade), weekday smallint 1–7 (ISO), start_time, end_time
                    (end ≤ start = overnight; start ≠ end), kind available|blocked|sleep, valid_from, valid_until
                    (from ≤ until), is_active, timestamps · index (user_id, weekday)
calendar_events     id, user_id, title 1–200, location ≤ 200, start_at, end_at (end > start, ≤ 24 h), timezone (IANA),
                    recurrence_weekdays smallint[] ⊆ 1–7, recurrence_until (needs weekdays), is_fixed,
                    source manual|import|google, external_id ((source = manual) ⇔ external_id is null), version,
                    timestamps · unique (user_id, source, external_id) · index (user_id, start_at)
```

Recurrence is a rule, expanded on read for the requested window in the event's own timezone (DST-safe); no
occurrence rows are stored. Both tables: RLS `owner all` with `(select auth.uid()) = user_id`, `set_updated_at` trigger.

---

# 25. Schedule Blocks

Schedule blocks represent the system's generated plan.

Examples:

```text
Monday 19:00–20:00 → NumPy
Tuesday 20:00–21:00 → SQL
```

A schedule block may refer to:

```text
task
calendar event
```

A generated work block normally references a task.

Fixed imported events may be represented by `calendar_events` rather than being copied into task blocks.

---

# 26. Schedule Block State

Recommended initial states:

```text
planned
completed
missed
cancelled
partially_completed
```

The exact state machine must be documented in service code and tested.

Do not allow arbitrary strings throughout the application.

---

# 27. Schedule Run Identity

A generated schedule should be traceable to a planning run.

The initial implementation may store a `schedule_run_id` UUID on schedule blocks.

If schedule runs become a first-class historical object, introduce:

```text
schedule_runs
```

as a separate table.

Do not create the table until the product needs persisted run-level metadata.

The current architecture therefore allows schedule-run grouping without prematurely expanding the schema.

## 27.1 Scheduler V1 as implemented (planning.md Phase 8, `20261204000007_scheduler_v1.sql`)

```text
schedule_runs    id, user_id, status (queued|running|completed|failed), reason, window_start, window_end,
                 input_hash, blocks_created, blocks_updated, blocks_removed, unscheduled_minutes, warnings jsonb,
                 idempotency_key, version, timestamps · unique (user_id, idempotency_key) · RLS owner all
schedule_blocks  id, user_id, schedule_run_id → schedule_runs (set null), task_id → tasks (set null),
                 calendar_event_id → calendar_events (cascade), title, kind (fixed|buffer|session),
                 status (planned|completed|missed|cancelled|partially_completed), source (scheduler|manual|fixed),
                 start_at, end_at, is_locked, explain_reason, version, timestamps · index (user_id, start_at) · RLS owner all
schedule_changes id, user_id, schedule_run_id → schedule_runs (cascade), block_id → schedule_blocks (set null),
                 task_id → tasks (set null), action, before/after timestamps, reason, created_at · RLS owner all
```

`focus_sessions.schedule_block_id` and `progress_records.schedule_block_id` also reference `schedule_blocks(id)` (`on delete set null`).

## 27.2 Dynamic rescheduling additions (planning.md Phase 9, `20261204000008_dynamic_rescheduling.sql`)

- `profiles.planning_version`: `integer not null default 1 check (planning_version >= 1)` — locked with `SELECT ... FOR UPDATE` on schedule generation/rescheduling/block mutations to prevent concurrent races and detect stale client edits (`409 VERSION_CONFLICT`).
- `schedule_changes_action_v2_check`: adds `'completed'`, `'missed'`, `'partially_completed'` to `'created'`, `'moved'`, `'resized'`, `'removed'`, `'kept_locked'`; indexed on `(user_id, schedule_run_id)`.
- `activity_records_activity_type_v2_check`: adds `'session_partial'` and `'manual_reschedule'`.

---

# 28. Weekly Targets

Weekly targets represent planned effort toward goals during a calendar week.

Example:

```text
Goal:
Learn FastAPI

Week:
2026-09-21

Target:
420 minutes
```

Fields:

```text
week_start
target_minutes
completed_minutes
status
```

`week_start` should represent a normalized week boundary consistently across the application.

---

## 28.1 As implemented (planning.md Phase 6–7, `20261204000005_weekly_targets.sql` & `20261204000006_tasks_focus.sql`)

```text
weekly_targets       id, user_id, goal_id → goals (cascade), week_start date (ISO Monday, check), metric minutes|sessions|items,
                     target_value 1–100000, version, timestamps · unique (user_id, goal_id, week_start, metric)
                     · index (user_id, week_start) · RLS owner all
```

No `completed_minutes` column: `items` derives from `roadmap_items`; `minutes` and `sessions` derive from `progress_records` (Phase 7).

```text
tasks                id, user_id, goal_id → goals (cascade, nullable), roadmap_item_id → roadmap_items (set null),
                     weekly_target_id → weekly_targets (set null), title (1–200), description, status
                     (todo|in_progress|paused|completed|skipped|cancelled|archived), priority (low|normal|high),
                     original_estimate_minutes (1–10000), remaining_minutes (0–10000), actual_minutes, deadline,
                     preferred_time, energy, is_locked, note, completed_at, version, timestamps · RLS owner all
task_dependencies    id, user_id, task_id → tasks (cascade), depends_on_task_id → tasks (cascade),
                     dependency_type (blocks|soft), created_at · check (task_id <> depends_on_task_id)
                     unique (task_id, depends_on_task_id) · RLS owner all
task_checklist_items id, user_id, task_id → tasks (cascade), title, subtitle, completed, position
                     unique deferrable (task_id, position) · RLS owner all
focus_sessions       id, user_id, task_id → tasks (set null), schedule_block_id uuid (Phase 8 FK),
                     status (active|paused|finished|abandoned), started_at, paused_at, paused_total_seconds,
                     finished_at, planned_minutes (1–600), actual_minutes, note, version, timestamps · RLS owner all
progress_records     id, user_id, task_id → tasks (set null), goal_id → goals (cascade), schedule_block_id uuid,
                     focus_session_id → focus_sessions (set null, unique), planned_minutes, actual_minutes,
                     remaining_minutes, status (completed|partial|skipped|missed), recorded_at, created_at · RLS owner all
activity_records     id, user_id, task_id → tasks (set null), goal_id → goals (cascade), activity_type, metadata jsonb,
                     created_at · RLS owner all
```

---

# 29. Progress Records

Progress records capture execution history.

A record may represent:

```text
planned work
actual work
remaining work
completion state
```

Important principle:

> Historical progress should be append-oriented where practical.

Do not destroy historical execution data simply because a schedule changes.

---

# 30. Activity Records

Activity records capture behavior signals.

Examples:

```text
session_started
session_completed
session_skipped
manual_reschedule
task_completed
task_estimate_changed
```

These records support personalization and analytics.

Avoid recording unnecessary sensitive content.

---

## 30.1 Phase 16 changes (`20261205000006_github.sql`)

- `activity_records` gains `provider` (`'github'` or null), `external_id` (≤ 200), `occurred_at`; `activity_type` adds `github_commit` (constraint `activity_records_activity_type_v3_check`). Partial unique index `(user_id, provider, external_id) where external_id is not null` dedupes provider evidence; index `(user_id, provider, occurred_at desc)`.
- `public.github_repo_links (id, user_id, goal_id → goals on delete cascade, repo_full_name check '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$', created_at)` unique `(user_id, goal_id, repo_full_name)`, owner-all RLS. Included in `/account/export`.

---

# 31. Integrations

An integration represents a connected external provider.

Examples:

```text
google_calendar
github
notion
youtube
```

Fields:

```text
provider
status
external_account_id
last_synced_at
metadata
```

One user can have multiple integrations.

Provider-specific secrets do not belong in ordinary integration metadata.

---

# 32. Integration Tokens

OAuth credentials must be isolated from ordinary integration metadata.

Recommended:

```text
integration_tokens
```

with encrypted token fields.

Never return token values through normal API responses.

Prefer platform-managed secret storage or encryption mechanisms where available.

## 32.1 Phase 15 Implemented Tables (`20261205000005_integrations.sql`)

- `public.integrations`: `(id, user_id, provider, status, external_account_id, scopes, sync_cursor, last_sync_at, last_error, created_at, updated_at)` unique `(user_id, provider)`, `(user_id, provider)` index, `integrations_set_updated_at` trigger, owner-all RLS `(select auth.uid()) = user_id` `TO authenticated`.
- `public.integration_tokens`: `(id, integration_id unique FK, user_id, encrypted_access_token, encrypted_refresh_token, expires_at, created_at, updated_at)` with `TOKEN_ENCRYPTION_KEY` Fernet ciphertext at rest and RLS enabled with **zero Data API client policies** so ciphertexts are unreachable to `anon`/`authenticated` clients.
- `public.calendar_export_mappings`: `(id, user_id, provider, schedule_block_id FK, external_event_id, last_exported_at)` unique `(user_id, provider, schedule_block_id)` with owner-all RLS for idempotent Kairon → Google Calendar writes.

---

## 32.2 Phase 18 table (`20261205000007_notion.sql`)

- `public.integration_imports (id, user_id, provider check in ('notion'), external_id ≤ 100, target_type check in ('resource','task'), target_id, external_edited_at, created_at, updated_at)` unique `(user_id, provider, external_id)`, `set_updated_at` trigger, owner-all RLS. `target_id` has no FK (it points at `resources` or `tasks`); the service checks the target still exists and recreates it if the user deleted it. Included in `/account/export`.

---

## 32.3 Phase 19 table (`20261205000008_youtube.sql`)

- `public.youtube_cache (key text primary key ≤ 200, data jsonb, fetched_at)` — shared cache of public YouTube metadata (`video:<id>`, `playlist:<id>`) and searches (`search:<kind>:<sha256(query)>`); `{ "missing": true }` marks private/deleted items. RLS enabled with no policies: server-only. Not user data, so not in account export.

---

## 32.4 Phase 20 tables (`20261205000009_notifications.sql`)

- `public.notifications (id, user_id, category check in ('schedule_change','weekly_review','missed_session','deadline_warning','session_reminder','integration'), title 1–120, body ≤ 500, payload jsonb ≤ 2 kB (ids only, never secrets), deep_link (app path), dedupe_key, visible_at, read_at, dismissed_at, expires_at default +14 d, created_at)` unique `(user_id, dedupe_key)`, feed index `(user_id, visible_at desc) where dismissed_at is null`. RLS: owner **select only**; writes go through the API. Added to the `supabase_realtime` publication. In `/account/export`.
- `public.notification_preferences (user_id pk, disabled_categories text[] ⊆ categories, quiet_hours_start time, quiet_hours_end time — both or neither, updated_at)` with `set_updated_at` trigger and owner-all RLS. Quiet hours are local times in `profiles.timezone`. In `/account/export`.

---

## 32.5 Phase 21 tables (`20261205000010_personalization.sql`)

- `public.personalization_profiles (user_id pk ref auth.users cascade, enabled, preferred_window, window_confidence, effective_session_minutes 25..120, estimate_bias_ratio 0.50..2.00, completion_rate 0..1, sample_count, signals jsonb, last_computed_at, updated_at)` with owner-all RLS (`to authenticated`, `(select auth.uid()) = user_id`). In `/account/export`.
- `public.personalization_proposals (id pk, user_id ref auth.users cascade, category in ('session_length','work_window','capacity','estimate_bias'), title, explanation, recommended_patch jsonb, evidence jsonb, status in ('pending','accepted','rejected','expired'), dedupe_key, created_at, decided_at)` unique `(user_id, dedupe_key)`, index `(user_id, status, created_at desc)`, owner-all RLS. In `/account/export`.

---

## 32.6 Phase 22 tables (`20261205000011_analytics.sql`)

- `public.daily_analytics_snapshots (user_id ref auth.users cascade, metric_date, timezone, planned_minutes, actual_minutes, available_minutes, completed_sessions, missed_sessions, rescheduled_sessions, computed_at)` composite primary key `(user_id, metric_date)`, descending index `(user_id, metric_date desc)`, owner-all RLS (`to authenticated`, `(select auth.uid()) = user_id`). In `/account/export`.

---

## 32.7 Phase 23 performance indexes (`20261205000012_performance_indexes.sql`)

- Added four targeted composite/partial indexes from query-plan review: `focus_sessions_user_active_idx (user_id, started_at desc) where status in ('active','paused')`, `progress_records_user_recorded_idx (user_id, recorded_at desc)`, `roadmap_items_user_roadmap_idx (user_id, roadmap_id, position)`, and `schedule_blocks_user_active_window_idx (user_id, start_at, end_at) where status <> 'cancelled'`.

---

## 32.8 Phase 24 security tables (`20261205000013_security_hardening.sql`)

- `public.oauth_consumed_states (nonce text pk, expires_at timestamptz)` with index `(expires_at)` and RLS enabled with zero client policies (server-only atomic single-use OAuth `state` guard across workers).

---

## 32.9 Phase 26 job scaling (`20261205000014_job_scaling.sql`)

- Extends `public.jobs` with `pool text not null default 'default'` (`'default'`, `'ai'`, `'imports'`, `'sync'`, `'notifications'`), `lease_expires_at timestamptz`, and `heartbeat_at timestamptz`.
- Partial indexes: `jobs_claim_pool_idx (pool, run_after, created_at) where status = 'queued'`, `jobs_lease_expiry_idx (lease_expires_at) where status = 'running' and lease_expires_at is not null`, `jobs_dead_created_idx (created_at desc) where status = 'dead'`. Owner-select RLS on `public.jobs` (`(select auth.uid()) = user_id`) remains enforced.

---

# 33. Notifications

Notifications represent application-generated messages.

Example types:

```text
task_due
schedule_change
missed_session
deadline_warning
weekly_review
integration_error
```

Status:

```text
pending
sent
failed
read
dismissed
```

The exact state machine must remain small and explicit.

---

# 34. AI Interactions

AI interaction records provide observability and auditability.

Store:

```text
interaction_type
provider
model
input_metadata
output_data
status
latency_ms
created_at
```

Do not automatically store raw sensitive prompts or documents.

Store the minimum information necessary for:

- debugging
- product analytics
- cost analysis
- reproducibility
- audit requirements

---

# 35. AI Interaction Privacy

Avoid:

```text
full private document
full private voice transcript
full personal conversation
```

being stored permanently unless explicitly required.

Prefer:

```text
structured extraction result
request metadata
model
status
latency
safe diagnostic information
```

Data retention should be intentional.

## 35.1 AI Interactions & Proposals as implemented (planning.md Phase 12, `20261205000002_ai_voice_proposals.sql`)

- `public.ai_interactions`: `(id, user_id, interaction_type, provider, model, input_metadata jsonb, output_data jsonb, status, latency_ms, created_at)` indexed on `(user_id, created_at desc)` with owner-select RLS `(select auth.uid()) = user_id` (`TO authenticated`). Stores non-sensitive request metadata and latency only; raw audio and transcripts are never stored.
- `public.ai_proposals`: `(id, user_id, proposal_type, source, status, confidence, summary, payload jsonb, applied_entity_id, expires_at, created_at, updated_at)` with `ai_proposals_set_updated_at` trigger, `(user_id, status, created_at desc)` index, and owner-all RLS `(select auth.uid()) = user_id` (`TO authenticated`).
- Phase 14 (`20261205000004_roadmap_ai_proposals.sql`) extends `ai_proposals.proposal_type` check constraint cleanly to `('goal', 'task', 'availability', 'roadmap_draft', 'roadmap', 'reschedule')` so structured roadmap extraction and assistant reschedule suggestions persist under owner RLS awaiting explicit user confirmation.

---

# 36. Audit Logs

Audit logs capture important state changes.

Example:

```text
TASK_CREATED
TASK_UPDATED
TASK_DELETED
SCHEDULE_REGENERATED
GOAL_COMPLETED
INTEGRATION_CONNECTED
INTEGRATION_DISCONNECTED
```

Fields:

```text
user_id
action
entity_type
entity_id
metadata
created_at
```

Do not store secrets.

Do not store entire request bodies by default.

---

# 37. Complete Relationship Model

```mermaid
flowchart TD

    AUTH["Supabase Auth<br/>auth.users"]
    PROFILE["profiles"]

    GOAL["goals"]
    ROADMAP["roadmaps"]
    ITEM["roadmap_items"]
    RESOURCE["resources"]

    TASK["tasks"]
    DEP["task_dependencies"]
    WEEK["weekly_targets"]

    AVAIL["availability_rules"]
    CAL["calendar_events"]
    BLOCK["schedule_blocks"]

    PROGRESS["progress_records"]
    ACTIVITY["activity_records"]

    INTEGRATION["integrations"]
    TOKEN["integration_tokens"]

    NOTIFY["notifications"]
    AI["ai_interactions"]
    AUDIT["audit_logs"]

    AUTH --> PROFILE

    PROFILE --> GOAL
    PROFILE --> RESOURCE
    PROFILE --> TASK
    PROFILE --> AVAIL
    PROFILE --> CAL
    PROFILE --> BLOCK
    PROFILE --> WEEK
    PROFILE --> PROGRESS
    PROFILE --> ACTIVITY
    PROFILE --> INTEGRATION
    PROFILE --> NOTIFY
    PROFILE --> AI
    PROFILE --> AUDIT

    GOAL --> ROADMAP
    GOAL --> TASK

    ROADMAP --> ITEM
    ITEM --> ITEM
    ITEM --> TASK

    TASK --> DEP
    TASK --> BLOCK
    TASK --> PROGRESS
    TASK --> ACTIVITY

    WEEK --> TASK

    CAL --> BLOCK

    INTEGRATION --> TOKEN
```

---

# 38. Planning Domain UML

```mermaid
classDiagram

    class Profile {
        +UUID id
        +String display_name
        +String timezone
        +JSON preferences
        +Timestamp created_at
        +Timestamp updated_at
    }

    class Goal {
        +UUID id
        +UUID user_id
        +String title
        +String description
        +GoalStatus status
        +Date target_date
        +Integer priority
    }

    class Roadmap {
        +UUID id
        +UUID goal_id
        +String title
        +String description
        +RoadmapStatus status
        +Date target_date
    }

    class RoadmapItem {
        +UUID id
        +UUID roadmap_id
        +UUID parent_item_id
        +String title
        +Integer position
        +Integer estimated_minutes
        +ItemStatus status
    }

    class Resource {
        +UUID id
        +UUID user_id
        +UUID goal_id
        +UUID roadmap_id
        +String title
        +ResourceType resource_type
        +String url
        +String provider
        +JSON metadata
    }

    class Task {
        +UUID id
        +UUID user_id
        +UUID goal_id
        +UUID roadmap_item_id
        +UUID weekly_target_id
        +String title
        +TaskStatus status
        +Priority priority
        +Integer original_estimate_minutes
        +Integer remaining_minutes
        +Timestamp deadline
        +Boolean is_locked
    }

    class TaskDependency {
        +UUID id
        +UUID task_id
        +UUID depends_on_task_id
        +DependencyType dependency_type
    }

    Profile "1" --> "*" Goal
    Profile "1" --> "*" Resource
    Profile "1" --> "*" Task

    Goal "1" --> "*" Roadmap
    Goal "1" --> "*" Task

    Roadmap "1" --> "*" RoadmapItem
    RoadmapItem "1" --> "*" RoadmapItem : children
    RoadmapItem "1" --> "*" Task

    Task "1" --> "*" TaskDependency
    TaskDependency "*" --> "1" Task : prerequisite
```

---

# 39. Time and Scheduling UML

```mermaid
classDiagram

    class AvailabilityRule {
        +UUID id
        +UUID user_id
        +Integer weekday
        +Time start_time
        +Time end_time
        +Date valid_from
        +Date valid_until
        +Boolean is_active
    }

    class CalendarEvent {
        +UUID id
        +UUID user_id
        +String source
        +String external_event_id
        +String title
        +Timestamp start_at
        +Timestamp end_at
        +Boolean is_fixed
        +Boolean is_all_day
        +SyncStatus sync_status
    }

    class ScheduleBlock {
        +UUID id
        +UUID user_id
        +UUID task_id
        +UUID calendar_event_id
        +Timestamp start_at
        +Timestamp end_at
        +ScheduleStatus status
        +ScheduleSource source
        +Boolean is_locked
        +UUID schedule_run_id
    }

    class Task {
        +UUID id
        +String title
        +Integer remaining_minutes
        +Priority priority
        +Timestamp deadline
    }

    Task "1" --> "*" ScheduleBlock
    CalendarEvent "1" --> "*" ScheduleBlock
    AvailabilityRule "*" --> "1" Profile
    ScheduleBlock "*" --> "1" Profile
    CalendarEvent "*" --> "1" Profile
```

---

# 40. Execution and Personalization UML

```mermaid
classDiagram

    class Task {
        +UUID id
        +Integer original_estimate_minutes
        +Integer remaining_minutes
        +TaskStatus status
    }

    class ScheduleBlock {
        +UUID id
        +UUID task_id
        +Timestamp start_at
        +Timestamp end_at
        +ScheduleStatus status
    }

    class ProgressRecord {
        +UUID id
        +UUID task_id
        +UUID schedule_block_id
        +Integer planned_minutes
        +Integer actual_minutes
        +Integer remaining_minutes
        +ProgressStatus status
        +Timestamp recorded_at
    }

    class ActivityRecord {
        +UUID id
        +UUID task_id
        +String activity_type
        +Integer duration_minutes
        +JSON metadata
        +Timestamp occurred_at
    }

    Task "1" --> "*" ProgressRecord
    ScheduleBlock "1" --> "*" ProgressRecord
    Task "1" --> "*" ActivityRecord
```

---

# 41. Integration UML

```mermaid
classDiagram

    class Integration {
        +UUID id
        +UUID user_id
        +Provider provider
        +IntegrationStatus status
        +String external_account_id
        +Timestamp last_synced_at
        +JSON metadata
    }

    class IntegrationToken {
        +UUID id
        +UUID integration_id
        +EncryptedString access_token
        +EncryptedString refresh_token
        +Timestamp expires_at
    }

    class CalendarProvider {
        <<interface>>
        +create_event()
        +update_event()
        +delete_event()
        +list_events()
    }

    class GoogleCalendarAdapter {
        +create_event()
        +update_event()
        +delete_event()
        +list_events()
    }

    Integration "1" --> "0..1" IntegrationToken
    CalendarProvider <|.. GoogleCalendarAdapter
```

---

# 42. Database State Ownership

The following table defines authoritative ownership.

| Data | Source of Truth |
|---|---|
| Authentication identity | Supabase Auth |
| Profile | PostgreSQL |
| Goals | PostgreSQL |
| Roadmaps | PostgreSQL |
| Tasks | PostgreSQL |
| Availability | PostgreSQL |
| Internal calendar | PostgreSQL |
| Generated schedule | PostgreSQL |
| Progress | PostgreSQL |
| Notifications | PostgreSQL |
| Integration connection state | PostgreSQL |
| External calendar object | Provider + internal mapping |
| Uploaded file bytes | Supabase Storage |
| AI model response | AI provider during execution; selected safe result may be persisted |
| Analytics | PostgreSQL-derived data |

---

# 43. Foreign Key Strategy

Foreign keys must be explicit.

Example:

```sql
goal_id uuid references goals(id)
```

Do not rely only on application code for relational integrity.

## Delete behavior

Use deletion behavior intentionally.

Typical patterns:

### Profile → child records

Prefer controlled application-level deletion or carefully chosen cascading behavior.

### Goal → roadmap

Potentially:

```text
ON DELETE CASCADE
```

if deleting a goal is explicitly defined to remove its roadmap.

### Task → progress

Historical progress may need retention.

Therefore do not blindly cascade-delete historical records.

The exact deletion policy must be chosen per entity based on product semantics.

---

# 44. Soft Delete vs Hard Delete

Do not add `deleted_at` to every table automatically.

Use hard deletion when:

- the entity has no retention requirement
- dependencies are safely handled
- product semantics permit deletion

Use soft deletion only when:

- restoration is required
- audit/history requires retention
- external synchronization requires tombstones
- legal/business retention requires it

Unnecessary soft deletes complicate every query.

---

# 45. Uniqueness Rules

Potential unique constraints:

```text
profiles.id

integration:
(user_id, provider, external_account_id)

integration token:
(integration_id)

task dependency:
(task_id, depends_on_task_id)

external calendar event:
(integration_id, external_event_id)

weekly target:
(user_id, goal_id, week_start)
```

The exact uniqueness rule must match product semantics.

Do not use uniqueness constraints that prevent legitimate user behavior.

---

# 46. Indexing Strategy

Indexes must follow real query patterns.

## Profiles

```text
primary key: id
```

## Goals

```text
(user_id, status)
(user_id, target_date)
(user_id, created_at)
```

## Roadmaps

```text
(user_id, goal_id)
(goal_id, status)
```

## Roadmap Items

```text
(roadmap_id, position)
(roadmap_id, parent_item_id)
```

## Resources

```text
(user_id, goal_id)
(user_id, roadmap_id)
(user_id, created_at)
```

## Tasks

```text
(user_id, status)
(user_id, deadline)
(user_id, goal_id)
(user_id, roadmap_item_id)
(user_id, weekly_target_id)
```

## Dependencies

```text
(task_id)
(depends_on_task_id)
```

## Availability

```text
(user_id, weekday, is_active)
(user_id, valid_from, valid_until)
```

## Calendar Events

```text
(user_id, start_at, end_at)
(user_id, source)
(user_id, external_event_id)
```

## Schedule Blocks

```text
(user_id, start_at, end_at)
(user_id, task_id)
(user_id, status)
(schedule_run_id)
```

## Weekly Targets

```text
(user_id, week_start)
(user_id, goal_id, week_start)
```

## Progress

```text
(user_id, task_id, recorded_at)
(task_id, recorded_at)
```

## Activity

```text
(user_id, occurred_at)
(user_id, task_id, occurred_at)
```

## Integrations

```text
(user_id, provider)
```

## Notifications

```text
(user_id, status, scheduled_for)
(user_id, created_at)
```

## AI Interactions

```text
(user_id, created_at)
(user_id, interaction_type, created_at)
```

## Audit

```text
(user_id, created_at)
(user_id, entity_type, entity_id)
```

---

# 47. Indexing Rule

Do not create indexes blindly.

Every additional index:

- consumes storage
- increases write cost
- increases maintenance work

The process is:

```text
Identify query
→ inspect query plan
→ determine index need
→ add index
→ benchmark
→ verify improvement
```

The schema document defines likely indexes; production query plans remain the final authority.

---

# 48. Composite Index Ordering

Column order matters.

For a common query:

```sql
SELECT ...
FROM tasks
WHERE user_id = ?
  AND status = ?
ORDER BY deadline;
```

a suitable index may be:

```text
(user_id, status, deadline)
```

But the final index must be validated against real query plans.

Do not add random permutations of columns.

---

# 49. Partial Indexes

Use partial indexes where the access pattern is naturally restricted.

Example:

```sql
WHERE status IN ('pending', 'in_progress')
```

Potential use:

```text
active tasks
pending notifications
active integrations
```

Partial indexes can reduce index size and improve targeted queries.

Use only where the query pattern justifies them.

---

# 50. JSONB Usage

JSONB is allowed for genuinely flexible data.

Good examples:

```text
user preferences
provider metadata
AI structured metadata
activity metadata
notification metadata
```

Do not use JSONB to avoid designing relational tables.

Bad:

```text
tasks.data = {
    "goal_id": "...",
    "status": "...",
    "deadline": "...",
    "priority": "..."
}
```

Important queryable business fields should remain typed relational columns.

---

# 51. Enum Strategy

Use controlled values for state-like fields.

Possible implementation:

- PostgreSQL enums, or
- constrained text values with application validation

Choose one strategy consistently.

Examples:

```text
task status
goal status
integration status
notification status
schedule block status
```

Do not allow arbitrary status strings.

---

# 52. Check Constraints

Use database checks for simple invariants.

Examples:

```sql
CHECK (start_at < end_at)
```

```sql
CHECK (remaining_minutes >= 0)
```

```sql
CHECK (original_estimate_minutes > 0)
```

```sql
CHECK (weekday BETWEEN 0 AND 6)
```

Database constraints should protect invariants that cannot reasonably be violated.

---

# 53. Scheduler Data Query

The scheduler should not independently query every table.

Build a planning context through a controlled service.

Conceptual query set:

```text
1. active tasks
2. dependencies
3. fixed calendar events
4. availability rules
5. locked schedule blocks
6. relevant progress
7. relevant preferences
```

Then:

```text
Database → PlanningContext → Scheduler
```

This keeps scheduling logic deterministic and testable.

---

# 54. Scheduler Query Window

All scheduler queries must be bounded by a planning window.

Example:

```text
start_at >= planning_start
AND start_at < planning_end
```

Never fetch a user's complete historical schedule to generate tomorrow's plan.

---

# 55. Task Query Window

Task selection should use relevant states.

For example:

```text
active
in_progress
blocked
```

Completed/archived tasks should not be loaded into every scheduling calculation.

---

# 56. Progress Query Strategy

For current scheduling:

```text
recent progress
+
current remaining effort
```

may be sufficient.

Historical analytics can use broader queries.

Do not load years of activity records into every schedule calculation.

---

# 57. Preventing N+1 Queries

Bad:

```text
fetch 100 tasks
for each task:
    query goal
    query roadmap
    query dependencies
```

This can create hundreds of queries.

Prefer:

```text
targeted joins
+
select-in loading
+
batched queries
```

The exact ORM strategy depends on SQLAlchemy implementation.

---

# 58. SQLAlchemy Rules

Use SQLAlchemy deliberately.

Avoid:

```text
implicit lazy loading in large loops
```

Prefer explicit loading strategies.

For large collections:

```text
select only required columns
```

For relationships:

```text
selectinload
joinedload
```

where appropriate.

Always inspect generated SQL for important endpoints.

---

# 59. Transaction Boundaries

Transactions should correspond to business operations.

Examples:

```text
Create task
→ one transaction

Regenerate schedule
→ one controlled transaction

Complete task + update progress
→ one transaction where required

Connect integration
→ persist integration metadata atomically
```

Do not hold transactions open while waiting for slow external APIs.

---

# 60. External API + Database Transaction Rule

Never do:

```text
BEGIN DB TRANSACTION
→ call Google API
→ wait 5 seconds
→ call LLM
→ commit
```

Instead:

```text
Validate
→ external operation
→ persist result
```

or use an explicit state machine/outbox-style approach if reliable coordination becomes necessary.

Database transactions should remain short.

---

# 61. Idempotent Integration Records

External synchronization should use:

```text
provider
+
external_account_id
+
external_event_id
```

where applicable.

Repeated sync should update the same record instead of creating duplicates.

---

# 62. Database Migration Rules

Every schema change requires a migration.

Examples:

```text
001_initial_schema
002_add_weekly_targets
003_add_schedule_run_id
```

Never manually modify production schema without a migration.

Migration code must be committed with the feature that requires it.

---

# 63. Safe Migration Strategy

For production changes:

```text
Design
→ migration
→ local test
→ integration test
→ staging
→ production
```

For risky changes:

```text
expand
→ migrate data
→ deploy compatible code
→ contract/remove old structure later
```

Avoid destructive changes in a single deployment when zero/low downtime is required.

---

# 64. Seed Data

Seed only development/test data.

Never put real user data into repository seed scripts.

Example:

```text
tests/fixtures/
```

may contain:

- fake user
- fake goals
- fake tasks
- fake schedules

No real credentials.

---

# 65. Test Database

Integration tests should run against an isolated database.

Never run destructive test migrations against production.

Test fixtures must be deterministic.

---

# 66. Row Level Security

Supabase RLS must enforce tenant isolation.

Conceptual policy:

```sql
auth.uid() = user_id
```

For indirect ownership:

```text
task → goal → user
```

policies must resolve ownership safely.

RLS is a defense-in-depth layer.

The FastAPI service still performs explicit authorization checks.

---

# 67. RLS Policy Principle

Every user-owned table should answer:

> How does this row prove which user owns it?

If the answer is unclear, the schema needs improvement.

Prefer direct:

```text
user_id
```

on high-frequency user-owned tables even when ownership could technically be inferred through several joins.

This improves:

- authorization clarity
- RLS simplicity
- query performance
- debugging

---

# 68. Sensitive Data

Potentially sensitive information includes:

- OAuth tokens
- private documents
- user-generated notes
- AI interaction data
- personal calendar data

Rules:

- minimize collection
- encrypt sensitive secrets
- restrict access
- avoid unnecessary logs
- avoid exposing data through APIs
- define retention intentionally

---

# 69. Integration Token Storage

Do not store OAuth tokens in plain JSON metadata.

Bad:

```json
{
  "access_token": "..."
}
```

Prefer dedicated protected columns or a secure secret-management mechanism.

If stored in PostgreSQL, the application must use encryption/key management appropriate to the deployment.

---

# 70. Storage References

For uploaded files, database records should contain metadata/reference information such as:

```text
storage_path
file_name
mime_type
file_size
uploaded_at
status
```

The binary itself belongs in Supabase Storage.

Do not store large binary documents directly in PostgreSQL unless there is a demonstrated reason.

---

# 71. Timetable Import Metadata

If timetable imports become a persisted workflow, metadata may include:

```text
source_file
storage_path
extraction_status
extraction_provider
extraction_started_at
extraction_completed_at
error_code
```

The extracted calendar events become normal database records after validation/confirmation.

## 71.1 Phase 13 Implemented Tables (`20261205000003_files_timetable_imports.sql`)

```sql
public.files (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  storage_path text not null check (char_length(storage_path) between 1 and 500),
  mime text not null check (mime in ('application/pdf', 'image/png', 'image/jpeg')),
  size integer not null check (size > 0 and size <= 10485760),
  sha256 text not null check (char_length(sha256) = 64),
  status text not null default 'pending_upload'
    check (status in ('pending_upload', 'uploaded', 'processed', 'failed', 'deleted')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
)
-- index: files_user_sha256_idx (user_id, sha256)
-- RLS: files_owner_all FOR ALL TO authenticated USING ((select auth.uid()) = user_id)

public.timetable_imports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  file_id uuid not null references public.files(id) on delete cascade,
  job_id uuid references public.jobs(id) on delete set null,
  status text not null default 'processing'
    check (status in ('processing', 'review_required', 'confirmed', 'rejected', 'failed')),
  events jsonb not null default '[]'::jsonb check (jsonb_typeof(events) = 'array'),
  errors jsonb not null default '[]'::jsonb check (jsonb_typeof(errors) = 'array'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
)
-- index: timetable_imports_user_created_idx (user_id, created_at desc)
-- RLS: timetable_imports_owner_all FOR ALL TO authenticated USING ((select auth.uid()) = user_id)
```

- Confirmed classes persist into `public.calendar_events` with `source = 'import'`, deterministic `external_id = 'timetable:<import_id>:<event_ref>'` (satisfying `calendar_events` `source = 'manual'` vs `external_id` invariant), weekly `recurrence_rule`, and single batch rescheduling.

---

# 72. Schedule Versioning

The architecture should support schedule regeneration without losing historical understanding.

At minimum, schedule blocks contain:

```text
schedule_run_id
created_at
status
```

If the product later needs full schedule snapshots, introduce:

```text
schedule_runs
```

with:

```text
id
user_id
trigger_type
planning_window_start
planning_window_end
created_at
```

and optionally:

```text
previous_run_id
```

Do not add full snapshot storage until the product requires it.

---

# 73. Schedule Regeneration Lifecycle

```text
User/Event
   ↓
ScheduleService
   ↓
Create regeneration context
   ↓
Load bounded database state
   ↓
Scheduler
   ↓
Validate generated blocks
   ↓
Transaction
   ↓
Persist changes
   ↓
Audit
```

The old blocks should not be blindly deleted if historical execution state would be lost.

Use state-aware replacement.

---

# 74. Data Lifecycle

Conceptually:

```text
Created
  ↓
Active
  ↓
Completed / Archived
  ↓
Retention / Deletion if applicable
```

Historical execution records should generally be preserved longer than transient planning state.

---

# 75. Data Retention

Retention policies should be intentional.

Potential categories:

### Long-lived

```text
goals
roadmaps
tasks
progress
audit records
```

### Medium-lived

```text
notifications
activity data
AI interaction metadata
```

### Short-lived

```text
temporary extraction state
job state
transient import artifacts
```

Actual retention periods should be defined when product/legal requirements are known.

---

# 76. Analytics Query Isolation

Heavy analytics queries should not block transactional operations.

Start by:

- indexing
- bounded date ranges
- efficient aggregation
- precomputed summaries where needed

If analytics eventually becomes large enough to justify a separate analytical system, that can be introduced later.

Do not prematurely create a data warehouse.

---

# 77. Database Connection Management

FastAPI must use a properly managed connection pool.

Rules:

- bounded pool size
- connection timeout
- connection recycling appropriate to platform
- clean session lifecycle
- no leaked connections

Pool configuration must account for:

```text
number of FastAPI instances
+
expected concurrent requests
+
Supabase/PostgreSQL connection limits
```

Do not give every API instance an unnecessarily large pool.

---

# 78. Horizontal Scaling and Connection Pools

When scaling from:

```text
1 API instance
```

to:

```text
4 API instances
```

a pool of 20 connections per instance can become:

```text
80 possible connections
```

Therefore:

> Connection pool size is a deployment-level scalability parameter, not just an application setting.

---

# 79. Query Budget Principle

Important endpoints should have an expected query budget.

For example:

```text
Task list:
bounded number of queries

Dashboard:
small fixed number of targeted queries

Schedule generation:
bounded batched queries
```

If query count grows with the number of returned records, investigate N+1 behavior.

---

# 80. Large Dataset Strategy

If one user eventually has:

```text
100,000 tasks
```

the application should still not:

```text
SELECT all tasks
```

Use:

- indexes
- status filtering
- date filtering
- pagination
- archive states
- bounded scheduler windows
- targeted analytics queries

A single user's dataset must not create unbounded request work.

---

# 81. Multi-User Scalability

For many users:

```text
User A request ─┐
User B request ─┼→ FastAPI instances → PostgreSQL
User C request ─┤
User D request ─┘
```

Each request remains isolated by:

```text
authenticated user ID
+
authorization
+
RLS
+
indexed user_id
```

The application must never load global user datasets for user-specific requests.

---

# 82. Data Access Pattern

The dominant query shape should be:

```text
WHERE user_id = authenticated_user
```

followed by:

```text
status
date
goal
roadmap
task
```

This is why direct `user_id` columns and composite indexes are important.

---

# 83. Security Against IDOR

A user must not be able to access another user's resource by changing:

```text
/task/{uuid}
```

Authorization must verify ownership.

Example:

```text
requested task UUID
        ↓
fetch task scoped to current user
        ↓
not found / unauthorized if not owned
```

Do not:

```text
fetch by UUID globally
→ return record
```

without tenant scoping.

---

# 84. Database Error Handling

Database errors should be translated into safe application errors.

Do not expose:

```text
PostgreSQL stack trace
constraint internals
connection details
```

to the client.

Log the internal diagnostic with the request ID.

---

# 85. Race Conditions

Potential race conditions include:

```text
two task updates
two schedule regenerations
duplicate integration sync
duplicate notifications
simultaneous completion updates
```

Use:

- transactions
- unique constraints
- optimistic locking/version fields where necessary
- idempotency
- row locking only when justified

Do not use database locks everywhere.

---

# 86. Optimistic Concurrency

For records frequently edited from multiple clients, a version field can be considered:

```text
version integer
```

or:

```text
updated_at
```

The client sends the version it last observed.

The server rejects stale updates.

Do not introduce this globally unless the feature requires concurrent editing.

---

# 87. Database Observability

Monitor:

- slow queries
- connection usage
- query frequency
- failed transactions
- deadlocks
- lock waits
- database size
- index usage
- table growth

The first optimization target is measured database behavior.

---

# 88. Explain Query Plans

For expensive queries use:

```sql
EXPLAIN
```

and where safe:

```sql
EXPLAIN ANALYZE
```

Check:

- sequential scans
- index scans
- row estimates
- actual rows
- join strategy
- sort cost
- filter selectivity

Do not add an index without understanding the query.

---

# 89. Avoid Over-Indexing

Every index adds write overhead.

Do not create:

```text
index(user_id)
index(status)
index(deadline)
index(user_id,status)
index(user_id,deadline)
index(status,deadline)
...
```

without evidence.

Use the most valuable access paths first.

---

# 90. Normalization Strategy

Use normalized relational design for core business entities.

Good:

```text
tasks
goals
roadmaps
resources
calendar_events
```

Avoid duplicating mutable business values unnecessarily.

Example:

Do not store:

```text
task.goal_title
```

when:

```text
task.goal_id
```

already exists.

A denormalized summary can be added later if measured performance requires it.

---

# 91. Controlled Denormalization

Denormalization is permitted only when:

1. a measured query is expensive,
2. the read path is high frequency,
3. the duplicated value has clear ownership,
4. synchronization can be guaranteed,
5. the performance benefit is documented.

Document the reason in an ADR.

---

# 92. Materialized Views

Do not use materialized views in V1 unless normal indexed queries are insufficient.

Potential future use:

```text
weekly analytics
long-term activity summaries
large dashboard aggregations
```

Only introduce after measuring query cost.

---

# 93. Partitioning

Do not partition tables in V1 automatically.

Potential future candidates if data becomes very large:

```text
activity_records
audit_logs
progress_records
```

Partitioning should be driven by actual table size and query/retention behavior.

---

# 94. Archival Strategy

If historical activity becomes very large:

```text
active operational data
        ↓
older historical data
        ↓
archive
```

Do not build an archival subsystem before it is needed.

---

# 95. Database Schema Change Rule

When adding a feature, the agent must ask:

```text
Does existing schema already support this?
```

before creating a new table.

Avoid:

```text
one table per feature
```

when an existing entity can model the requirement cleanly.

---

# 96. Avoid Junk Tables

Do not create tables for:

```text
temporary UI state
simple derived values
one-off configuration
data that belongs naturally in an existing entity
```

unless there is a clear persistence requirement.

---

# 97. API-to-Database Mapping

```mermaid
flowchart LR

    CLIENT["Flutter"]

    AUTH["Auth"]
    API["FastAPI API"]
    SERVICE["Service Layer"]
    REPO["Repository Layer"]
    DB["PostgreSQL"]

    CLIENT --> API
    API --> AUTH
    AUTH --> SERVICE
    SERVICE --> REPO
    REPO --> DB
```

---

# 98. Scheduler-to-Database Mapping

```mermaid
flowchart TD

    EVENT["Task / Deadline / Progress / Availability Change"]

    SERVICE["Schedule Service"]

    LOAD["Load bounded planning data"]

    CONTEXT["PlanningContext"]

    ENGINE["Deterministic Scheduler"]

    VALIDATE["Schedule Validator"]

    TX["Database Transaction"]

    BLOCKS["schedule_blocks"]

    AUDIT["audit_logs"]

    EVENT --> SERVICE
    SERVICE --> LOAD
    LOAD --> CONTEXT
    CONTEXT --> ENGINE
    ENGINE --> VALIDATE
    VALIDATE --> TX
    TX --> BLOCKS
    TX --> AUDIT
```

---

# 99. Dynamic Rescheduling Data Flow

```mermaid
sequenceDiagram

    participant U as User
    participant API as FastAPI
    participant P as ProgressService
    participant S as ScheduleService
    participant DB as PostgreSQL
    participant E as Scheduler

    U->>API: Mark session missed
    API->>P: Record execution state
    P->>DB: Persist progress
    P->>S: Request affected-window recalculation
    S->>DB: Load affected tasks/events
    DB-->>S: Planning data
    S->>E: Build PlanningContext
    E-->>S: New schedule blocks
    S->>S: Validate conflicts
    S->>DB: Transactional schedule update
    DB-->>S: Commit
    S-->>API: Updated schedule
    API-->>U: New plan
```

---

# 100. Timetable Import Data Flow

```mermaid
sequenceDiagram

    participant U as User
    participant API as FastAPI
    participant ST as Supabase Storage
    participant AI as OCR/Vision
    participant DB as PostgreSQL

    U->>API: Upload timetable
    API->>API: Authenticate + validate file
    API->>ST: Store private file
    API->>AI: Extract structured events
    AI-->>API: Candidate events
    API->>API: Validate structure + conflicts
    API-->>U: Preview events
    U->>API: Confirm
    API->>DB: Persist calendar events
    DB-->>API: Commit
    API-->>U: Timetable imported
```

---

# 101. Integration Sync Data Flow

```mermaid
sequenceDiagram

    participant P as Provider
    participant AD as Adapter
    participant S as IntegrationService
    participant DB as PostgreSQL

    P->>AD: External data
    AD->>AD: Map provider format
    AD->>S: Normalized objects
    S->>DB: Upsert using provider identity
    DB-->>S: Persisted
    S-->>AD: Sync result
```

---

# 102. Database Security Boundary

```mermaid
flowchart TD

    REQUEST["Authenticated Request"]

    AUTH["Authentication"]

    USER["Authenticated User ID"]

    AUTHZ["Authorization"]

    RLS["Supabase RLS"]

    VALIDATION["Schema + Business Validation"]

    DB["PostgreSQL"]

    REQUEST --> AUTH
    AUTH --> USER
    USER --> AUTHZ
    AUTHZ --> RLS
    RLS --> VALIDATION
    VALIDATION --> DB
```

---

# 103. Core Scheduling Invariants

The database and service layer must maintain:

```text
1. A schedule block has start_at < end_at.
2. A task's remaining effort is never negative.
3. Fixed events cannot be silently overwritten by generated task blocks.
4. A user can only access their own records.
5. A task dependency cannot reference itself.
6. External events are not duplicated during sync.
7. Weekly target uniqueness follows defined week semantics.
8. Timestamps are timezone-aware.
9. Historical progress is not silently destroyed.
10. Completed tasks do not accidentally become schedulable.
```

---

# 104. Data Integrity Invariants

Additional invariants:

```text
Goal belongs to user.
Roadmap belongs to user and goal.
Roadmap item belongs to roadmap.
Task belongs to user.
Task references only user-owned goal/roadmap item.
Schedule block belongs to user.
Schedule block task belongs to same user.
Calendar event belongs to user.
Integration belongs to user.
Notification belongs to user.
AI interaction belongs to user.
Audit log belongs to user.
```

The service layer must reject cross-user relationships even if UUIDs are valid.

---

# 105. Cross-Tenant Relationship Rule

Never permit:

```text
User A task
→ User B goal
```

or:

```text
User A schedule block
→ User B task
```

Validation must check ownership of every referenced resource.

This is mandatory even when RLS exists.

---

# 106. Database API Contract Rule

The database schema does not dictate the public API one-to-one.

For example:

```text
GET /dashboard
```

may combine:

```text
tasks
schedule_blocks
goals
progress
notifications
```

The API is optimized for application use while the database remains normalized.

---

# 107. Dashboard Data Model

A dashboard is a read model, not necessarily a table.

Possible response:

```text
dashboard
├── today's schedule
├── active goals
├── next tasks
├── progress summary
├── weekly target
└── notifications
```

Do not create:

```text
dashboard_table
```

unless a measured performance requirement justifies persistence.

---

# 108. Search Strategy

For V1, use PostgreSQL capabilities.

Do not introduce a search engine prematurely.

Possible search fields:

```text
task title
goal title
roadmap title
resource title
```

Use PostgreSQL indexes or full-text search when required.

Introduce a dedicated search service only when database search is demonstrably insufficient.

---

# 109. Database Naming Convention

Use:

```text
snake_case
```

for:

- tables
- columns
- indexes
- constraints

Examples:

```text
schedule_blocks
task_dependencies
created_at
updated_at
```

Avoid inconsistent naming.

---

# 110. Primary Key Naming

Every table should normally use:

```text
id
```

as its primary key.

Foreign keys use:

```text
<entity>_id
```

Examples:

```text
user_id
goal_id
roadmap_id
task_id
```

---

# 111. Timestamps Naming

Use:

```text
created_at
updated_at
```

for normal entities.

Use semantic timestamps where necessary:

```text
start_at
end_at
deadline
completed_at
occurred_at
scheduled_for
sent_at
expires_at
```

Do not use ambiguous names such as:

```text
date
time
timestamp
```

when a more precise name exists.

---

# 112. Auditability of Scheduler Changes

When a significant schedule regeneration occurs, the system should be able to answer:

```text
Why was the schedule regenerated?
Which event triggered it?
Which tasks were affected?
When did it happen?
What schedule run produced the blocks?
```

This can initially be represented through:

```text
activity_records
+
audit_logs
+
schedule_run_id
```

A dedicated schedule-runs table may be introduced later.

---

# 113. Data Model for Explainable Planning

The schema intentionally preserves:

```text
task estimate
task remaining effort
priority
deadline
availability
calendar events
progress
schedule blocks
```

These allow the application to explain:

```text
Why was this task scheduled?
Why was this session moved?
Why could this deadline not fit?
Why was a task split?
```

Do not remove these fields merely because the current UI does not display them.

---

# 114. Resource Relationships

Resources should not be duplicated for every task.

Example:

```text
One YouTube course
        ↓
Roadmap
        ↓
Multiple tasks
```

The resource remains one entity.

If a resource needs task-specific progress, add a relationship entity only when required.

Do not duplicate resource metadata across tasks.

---

# 115. Future Resource Progress Extension

If required later:

```text
resource_progress
```

could contain:

```text
user_id
resource_id
progress_percent
last_position
completed_at
```

This is intentionally not part of the initial schema unless product requirements demand it.

---

# 116. Collaboration Boundary

The V1 system is primarily single-user.

The current schema uses:

```text
user_id
```

as tenant ownership.

If shared workspaces are introduced later, add an explicit membership model:

```text
workspaces
workspace_members
workspace_roles
```

Do not retrofit collaboration by removing user ownership fields.

---

# 117. Future Workspace Architecture

Potential future model:

```text
User
 ↓
Workspace
 ↓
Membership
 ↓
Goals / Projects / Tasks
```

However, personal planning records should remain compatible with user ownership.

Do not build the collaboration schema until the feature is actually approved.

---

# 118. Database Performance Philosophy

The database should be optimized in this order:

```text
Correct schema
      ↓
Correct relationships
      ↓
Correct constraints
      ↓
Correct indexes
      ↓
Efficient queries
      ↓
Query-plan analysis
      ↓
Connection-pool tuning
      ↓
Application-level optimization
      ↓
Targeted caching
      ↓
Only then consider new infrastructure
```

Do not skip directly to Redis or another service.

---

# 119. Database Scalability Philosophy

The database should scale through:

```text
bounded queries
+
proper indexes
+
pagination
+
efficient joins
+
short transactions
+
limited connection pools
+
archival where necessary
+
targeted denormalization only when justified
```

Not through uncontrolled infrastructure growth.

---

# 120. Agent Database Workflow

Before changing the schema, the coding agent must:

```text
1. Read IDEA.md
2. Read PLANNING.md
3. Read ARCHITECTURE.md
4. Read DATABASE_SCHEMA.md
5. Read context.md
6. Read repeated bugs.md
7. Inspect existing migrations
8. Inspect affected models
9. Inspect affected repositories
10. Identify existing relationships
11. Determine whether a schema change is actually necessary
```

---

# 121. Agent Schema Change Checklist

Before adding a column:

```text
Does the data already exist elsewhere?
Is this value truly persistent?
Is it queried frequently?
Does it belong to this entity?
Does it need an index?
Does it need a constraint?
Does it affect RLS?
Does it affect API contracts?
Does it affect migrations?
```

Before adding a table:

```text
Can an existing table represent this cleanly?
Is this a true entity?
Does it have independent lifecycle?
Does it have relationships?
Does it need independent authorization?
Does it need independent querying?
```

---

# 122. Agent Query Checklist

Before writing a query:

```text
What user owns the data?
What filters are required?
What is the maximum expected result size?
Is pagination required?
Which indexes support the query?
Could this cause N+1?
Can only required columns be selected?
Does the query need a transaction?
Could it race with another operation?
```

---

# 123. Agent Migration Checklist

Every schema migration must verify:

```text
✓ Forward migration works
✓ Test database applies it
✓ Existing data remains valid
✓ Constraints are correct
✓ Indexes are correct
✓ RLS is updated
✓ API models are updated
✓ Repository queries are updated
✓ Tests are updated
✓ Rollback/recovery is considered
✓ Production impact is understood
```

---

# 124. Database Testing

Each schema feature must include:

## Unit-level validation

```text
domain validation
constraint assumptions
serialization
```

## Integration testing

```text
insert
update
delete
foreign keys
transactions
RLS
```

## Regression testing

```text
existing modules still work
existing queries still work
existing scheduler flows still work
```

---

# 125. Database Security Testing

Test:

```text
User A cannot read User B data.
User A cannot modify User B data.
User A cannot attach User B goal to User A task.
User A cannot attach User B task to User A schedule.
Tokens are not returned through API.
Private storage references are not publicly accessible.
Invalid UUIDs fail safely.
Unauthorized requests fail safely.
```

---

# 126. Database Performance Testing

Test with realistic data volumes.

Example test dataset:

```text
10 users
100 users
1,000 users
10,000 users
```

and per-user:

```text
100 tasks
1,000 tasks
10,000 tasks
```

Measure:

```text
query latency
query count
connection usage
schedule generation time
database CPU/load where available
```

Do not claim scalability from a tiny dataset.

---

# 127. Data Seeding for Load Tests

Synthetic data should reproduce realistic distributions.

Examples:

```text
active tasks
completed tasks
overdue tasks
future deadlines
multiple roadmaps
many schedule blocks
calendar conflicts
progress history
```

This is more useful than generating only uniform dummy rows.

---

# 128. Backup and Recovery

Production database backup and recovery must be handled through the chosen Supabase/PostgreSQL deployment capabilities.

The team must know:

```text
backup frequency
retention
recovery process
migration recovery procedure
```

A backup is not sufficient unless restoration is understood and tested.

---

# 129. Disaster Recovery Principle

If the database is temporarily unavailable:

```text
FastAPI
→ fail safely
→ return controlled error
→ log incident
```

Do not fabricate planning data.

The client may display cached read-only information where appropriate.

---

# 130. Database Failure Boundaries

Core database failure:

```text
Planning unavailable
```

External integration failure:

```text
Integration feature degraded
Core planning continues
```

AI failure:

```text
AI-assisted features degraded
Deterministic planning continues
```

This distinction is fundamental.

---

# 131. Schema Evolution Philosophy

The schema should evolve conservatively.

Before changing an existing field:

```text
Search all code references.
Search all API references.
Search all migrations.
Search all tests.
Search all RLS policies.
Search all integration mappings.
```

Do not change a column casually.

---

# 132. No Silent Semantic Changes

If:

```text
remaining_minutes
```

previously meant:

> remaining estimated work

do not silently change it to:

> remaining scheduled work.

Change the field or document a deliberate semantic migration.

Database fields are contracts.

---

# 133. Database Documentation Rule

Every non-obvious field should have a clear purpose in the model/schema code.

Especially:

```text
schedule_run_id
is_locked
remaining_minutes
external_event_id
sync_status
interaction_type
```

The goal is that a new engineer can understand the model without reverse-engineering every query.

---

# 134. Final Database Architecture

```mermaid
flowchart TB

    APP["Flutter Mobile App"]

    API["FastAPI<br/>Stateless API"]

    AUTH["Supabase Auth"]

    SERVICE["Application Services"]

    DOMAIN["Domain Logic<br/>Scheduler / Planning / Validation"]

    REPO["SQLAlchemy Repositories"]

    DB[("PostgreSQL<br/>Source of Truth")]

    STORAGE["Supabase Storage"]

    AI["AI / Vision / STT Providers"]

    GOOGLE["Google Calendar"]
    GITHUB["GitHub"]
    NOTION["Notion"]
    YOUTUBE["YouTube"]
    N8N["n8n"]

    APP --> API

    API --> AUTH
    API --> SERVICE

    SERVICE --> DOMAIN
    SERVICE --> REPO

    REPO --> DB

    SERVICE --> STORAGE
    SERVICE --> AI

    SERVICE --> GOOGLE
    SERVICE --> GITHUB
    SERVICE --> NOTION
    SERVICE --> YOUTUBE
    SERVICE --> N8N

    DB --> SERVICE
```

---

# 135. Final Database Engineering Rules

The development agent must preserve these rules:

```text
1. PostgreSQL is the source of truth.
2. Supabase Auth owns authentication identity.
3. Every user-owned record must have a clear ownership path.
4. Prefer direct user_id on high-frequency user-owned tables.
5. Use UUID primary keys.
6. Use timezone-aware timestamps.
7. Store absolute timestamps in UTC.
8. Store IANA timezone separately.
9. Keep business entities relational and normalized.
10. Use JSONB only for genuinely flexible metadata.
11. Use foreign keys and database constraints.
12. Use indexes based on real access patterns.
13. Avoid N+1 queries.
14. Paginate unbounded collections.
15. Keep transactions short.
16. Never hold DB transactions open during slow external API calls.
17. Make retryable operations idempotent.
18. Protect against cross-tenant access.
19. Use RLS as defense in depth.
20. Never expose secrets through database/API responses.
21. Preserve historical execution data where product semantics require it.
22. Do not introduce Redis merely for caching.
23. Do not introduce Kafka merely for events.
24. Do not introduce a separate analytics database prematurely.
25. Do not partition tables prematurely.
26. Measure before optimizing.
27. Do not denormalize without evidence.
28. Every schema change requires a migration.
29. Every major schema decision should be documented.
30. Never create duplicate tables for existing concepts.
31. Never put UI state into the database without a real persistence need.
32. Keep the scheduler's database input bounded.
33. Keep external provider identities separate from internal IDs.
34. Keep internal calendar state authoritative for planning.
35. Treat AI output as untrusted input until validated.
36. Preserve database semantics across schema evolution.
```

---

# 136. Database North Star

The database should remain:

> **A secure, normalized, indexed, tenant-isolated PostgreSQL system that provides deterministic and efficient access to the planning state of every user.**

The system should scale primarily through:

```text
Good schema
    ↓
Good indexes
    ↓
Good queries
    ↓
Bounded workloads
    ↓
Efficient transactions
    ↓
Stateless FastAPI
    ↓
Horizontal API scaling
    ↓
Measured optimization
```

Infrastructure should be added only when the database and application have already been optimized enough to prove that additional infrastructure is necessary.

---

# 137. Implementation Sequence

The database implementation should proceed in this order:

```text
1. Supabase project / PostgreSQL foundation
2. Profiles
3. Goals
4. Roadmaps
5. Roadmap items
6. Resources
7. Tasks
8. Task dependencies
9. Availability rules
10. Calendar events
11. Schedule blocks
12. Weekly targets
13. Progress records
14. Activity records
15. Integrations
16. Integration tokens
17. Notifications
18. AI interactions
19. Audit logs
20. RLS policies
21. Indexes
22. Constraints
23. Migrations
24. Test fixtures
25. Integration tests
26. Query-plan review
27. Performance validation
28. Security validation
```

Each stage must follow the Git and quality workflow defined in `PLANNING.md`.

---

# 138. Final Agent Instruction

When implementing any backend feature:

```text
Do not start by writing the API.
Start by understanding the data.
```

The agent should identify:

```text
Entity
↓
Ownership
↓
Relationships
↓
Constraints
↓
Lifecycle
↓
Queries
↓
Indexes
↓
Migration
↓
RLS
↓
Repository
↓
Service
↓
API
↓
Tests
```

This ordering prevents the API and business logic from becoming disconnected from the underlying data model.

The database is not merely storage.

It is the **structural foundation of the entire Adaptive Personal Planning System**.
