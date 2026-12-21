# Kairon — Entity Relationship Diagram (ERD)

PostgreSQL on Supabase, from `supabase/migrations/` and `backend/app/modules/*/models.py` (v0.3.3).

- Every table has `user_id` → `profiles.id`, protected by Row Level Security (`user_id = auth.uid()`).
- All times are stored as UTC `timestamptz`.
- Full column lists: [class_diagram.md](class_diagram.md) §1.

## Core planning entities

```mermaid
erDiagram
    PROFILES ||--o{ GOALS : owns
    PROFILES ||--o{ TASKS : owns
    PROFILES ||--o{ CALENDAR_EVENTS : owns
    PROFILES ||--o{ AVAILABILITY_RULES : owns
    PROFILES ||--o{ SCHEDULE_RUNS : owns
    PROFILES ||--o{ RESOURCES : owns

    GOALS ||--o{ ROADMAPS : has
    GOALS ||--o{ WEEKLY_TARGETS : has
    GOALS ||--o{ TASKS : groups
    ROADMAPS ||--o{ ROADMAP_ITEMS : contains
    ROADMAP_ITEMS ||--o{ ROADMAP_ITEMS : "parent of"
    ROADMAP_ITEMS ||--o{ ROADMAP_ITEM_PREREQUISITES : requires
    ROADMAP_ITEMS ||--o{ TASKS : "broken into"
    WEEKLY_TARGETS ||--o{ TASKS : "practice task"

    TASKS ||--o{ TASK_CHECKLIST_ITEMS : has
    TASKS ||--o{ TASK_DEPENDENCIES : "depends on"
    RESOURCES ||--o{ RESOURCE_LINKS : "linked via"
    RESOURCE_LINKS }o--o| GOALS : to
    RESOURCE_LINKS }o--o| ROADMAP_ITEMS : to

    SCHEDULE_RUNS ||--o{ SCHEDULE_BLOCKS : creates
    SCHEDULE_RUNS ||--o{ SCHEDULE_CHANGES : explains
    TASKS ||--o{ SCHEDULE_BLOCKS : "scheduled as"
    CALENDAR_EVENTS ||--o{ SCHEDULE_BLOCKS : "fixed time"
    SCHEDULE_BLOCKS ||--o{ SCHEDULE_CHANGES : "moved by"

    TASKS ||--o{ FOCUS_SESSIONS : "worked in"
    SCHEDULE_BLOCKS ||--o{ FOCUS_SESSIONS : "started from"
    FOCUS_SESSIONS ||--o{ PROGRESS_RECORDS : records
    TASKS ||--o{ PROGRESS_RECORDS : tracks
    GOALS ||--o{ ACTIVITY_RECORDS : logs

    PROFILES {
        uuid id PK
        text timezone
        jsonb preferences
        int planning_version
    }
    GOALS {
        uuid id PK
        uuid user_id FK
        text title
        text status
        int weekly_target_minutes
    }
    ROADMAPS {
        uuid id PK
        uuid goal_id FK
        text title
    }
    ROADMAP_ITEMS {
        uuid id PK
        uuid roadmap_id FK
        uuid parent_item_id FK
        int position
        text status
    }
    WEEKLY_TARGETS {
        uuid id PK
        uuid goal_id FK
        date week_start
        int target_value
    }
    TASKS {
        uuid id PK
        uuid goal_id FK
        uuid roadmap_item_id FK
        uuid weekly_target_id FK
        int remaining_minutes
        timestamptz deadline
        text status
    }
    CALENDAR_EVENTS {
        uuid id PK
        timestamptz start_at
        timestamptz end_at
        int_array recurrence_weekdays
        bool is_fixed
        text source
    }
    SCHEDULE_RUNS {
        uuid id PK
        text reason
        timestamptz window_start
        timestamptz window_end
    }
    SCHEDULE_BLOCKS {
        uuid id PK
        uuid schedule_run_id FK
        uuid task_id FK
        uuid calendar_event_id FK
        text kind
        text status
        timestamptz start_at
        timestamptz end_at
        bool is_locked
    }
    SCHEDULE_CHANGES {
        uuid id PK
        uuid schedule_run_id FK
        uuid block_id FK
        text action
        text reason
    }
    FOCUS_SESSIONS {
        uuid id PK
        uuid task_id FK
        uuid schedule_block_id FK
        int actual_minutes
    }
    PROGRESS_RECORDS {
        uuid id PK
        uuid task_id FK
        uuid focus_session_id FK
        int actual_minutes
    }
```

## Supporting entities (AI, files, jobs, integrations, notifications)

```mermaid
erDiagram
    PROFILES ||--o{ STORED_FILES : uploads
    PROFILES ||--o{ JOBS : queues
    PROFILES ||--o{ AI_PROPOSALS : reviews
    PROFILES ||--o{ AI_INTERACTIONS : logs
    PROFILES ||--o{ INTEGRATIONS : connects
    PROFILES ||--o{ NOTIFICATIONS : receives
    PROFILES ||--o| NOTIFICATION_PREFERENCES : sets
    PROFILES ||--o| PERSONALIZATION_PROFILES : learns
    PROFILES ||--o{ PERSONALIZATION_PROPOSALS : reviews
    PROFILES ||--o{ DAILY_ANALYTICS_SNAPSHOTS : summarises
    PROFILES ||--o{ AUDIT_LOGS : audited

    STORED_FILES ||--o{ TIMETABLE_IMPORTS : "read by"
    JOBS ||--o| TIMETABLE_IMPORTS : processes
    INTEGRATIONS ||--o| INTEGRATION_TOKENS : "encrypted token"
    INTEGRATIONS ||--o{ INTEGRATION_IMPORTS : imports
    GOALS ||--o{ GITHUB_REPO_LINKS : "linked repos"
    SCHEDULE_BLOCKS ||--o{ CALENDAR_EXPORT_MAPPINGS : "exported as"

    JOBS {
        uuid id PK
        text type
        text pool
        text status
        int attempts
        timestamptz lease_expires_at
    }
    AI_PROPOSALS {
        uuid id PK
        text proposal_type
        text status
        jsonb payload
    }
    TIMETABLE_IMPORTS {
        uuid id PK
        uuid file_id FK
        uuid job_id FK
        jsonb events
    }
    INTEGRATIONS {
        uuid id PK
        text provider
        text status
        text sync_cursor
    }
    INTEGRATION_TOKENS {
        uuid id PK
        uuid integration_id FK
        text encrypted_access_token
    }
    NOTIFICATIONS {
        uuid id PK
        text category
        text title
        timestamptz read_at
    }
```
