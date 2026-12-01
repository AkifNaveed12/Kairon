# A17 — Analytics, Progress & Personalization Architecture

## 1. Purpose

This document defines the architecture for analytics, progress tracking, behavioral observation, comparison, recalculation, and personalization in the Adaptive Personal Planning System.

The subsystem exists to support the product's central adaptive loop:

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

Its purpose is not merely to display charts.

It must transform trustworthy application events and user outcomes into useful, explainable signals that can improve planning while preserving user control.

The central rule is:

```text
OBSERVATION → MEASUREMENT → COMPARISON → INSIGHT → PROPOSAL → USER CONTROL
```

Analytics must never silently become an alternative source of truth.

---

# 2. Architectural Position

```text
AUTHORITATIVE APPLICATION STATE
            |
            v
      DOMAIN EVENTS
            |
            v
     ACTIVITY RECORDING
            |
            v
   PROGRESS / ANALYTICS
            |
      +-----+------+
      |            |
      v            v
  DASHBOARD   BEHAVIORAL SIGNALS
                   |
                   v
            PERSONALIZATION
                   |
                   v
          PLANNING PROPOSALS
                   |
                   v
              SCHEDULER
                   |
                   v
          USER CONFIRMATION
```

The subsystem consumes evidence.

It does not rewrite historical evidence merely to make metrics look better.

---

# 3. Source-of-Truth Rules

| Concern | Authority |
|---|---|
| Task state | Task module |
| Goal state | Goal module |
| Roadmap structure | Roadmap module |
| Schedule | Scheduler + schedule persistence |
| Actual work/activity | Activity/progress records |
| Weekly target definition | Weekly Target module |
| Analytics projections | Analytics subsystem |
| User preferences | User/profile/application state |
| Planning decisions | Scheduler |
| AI interpretation | AI subsystem |
| Persistent product state | PostgreSQL |

Analytics is therefore:

```text
ANALYTICS = DERIVED KNOWLEDGE
```

not:

```text
ANALYTICS = AUTHORITATIVE BUSINESS STATE
```

---

# 4. Core Responsibilities

The architecture covers six related concerns:

1. **Activity capture**
2. **Progress measurement**
3. **Plan-vs-actual comparison**
4. **Analytics aggregation**
5. **Behavioral signal extraction**
6. **Personalization proposals**

These should remain conceptually distinct.

```text
Activity
   ↓
Progress
   ↓
Comparison
   ↓
Analytics
   ↓
Behavioral Signals
   ↓
Personalization
```

---

# 5. Activity vs Progress vs Analytics

## Activity

Records what happened.

Examples:

- task started,
- task completed,
- task partially completed,
- task skipped,
- task postponed,
- schedule block executed,
- study session recorded,
- GitHub activity observed,
- resource consumed.

## Progress

Measures movement toward a goal, roadmap, task, or weekly target.

Examples:

- task completion percentage,
- roadmap item completion,
- weekly target progress,
- goal progress.

## Analytics

Aggregates and interprets historical evidence.

Examples:

- completion rate,
- estimate accuracy,
- deadline reliability,
- planned-vs-actual effort,
- schedule adherence,
- recurring missed periods.

## Personalization

Uses validated behavioral evidence to propose changes.

Examples:

- preferred work duration,
- realistic daily capacity,
- preferred study windows,
- planning buffer,
- reminder timing.

---

# 6. Domain Boundary

The ownership boundary is:

```text
TASK MODULE
    ↓
Task State

PROGRESS MODULE
    ↓
Progress State

ACTIVITY MODULE
    ↓
Activity Evidence

ANALYTICS MODULE
    ↓
Derived Metrics

PERSONALIZATION MODULE
    ↓
Behavioral Signals + Proposals
```

The analytics subsystem must not mutate task state directly.

---

# 7. Event-Driven Observation

The preferred observation path is:

```text
Business Action
      ↓
Domain/Application Event
      ↓
Activity Record
      ↓
Analytics Processing
```

Examples:

```text
TaskCompleted
TaskPartiallyCompleted
TaskMissed
TaskRescheduled
ScheduleBlockCompleted
ScheduleBlockSkipped
GoalProgressChanged
WeeklyTargetUpdated
IntegrationActivityObserved
```

The exact event implementation may evolve, but business meaning must remain explicit.

---

# 8. Activity Recording

An activity record should capture enough information to answer:

```text
WHO
DID WHAT
TO WHICH ENTITY
WHEN
UNDER WHICH CONTEXT
WITH WHAT RESULT
```

Conceptual fields:

```text
activity_id
user_id
activity_type
entity_type
entity_id
occurred_at
duration
result
source
metadata
created_at
```

Sensitive metadata must be minimized.

---

# 9. Historical Integrity

Historical activity is evidence.

Therefore:

- do not silently overwrite past activity,
- do not rewrite completed work to match estimates,
- preserve actual timestamps,
- distinguish corrections from original observations,
- maintain auditability for important changes.

If an activity is corrected:

```text
Original Evidence
      ↓
Correction / Revision
      ↓
Derived Metrics Recalculated
```

The system should not pretend the original observation never existed.

---

# 10. Progress Model

Progress can exist at multiple levels:

```text
TASK
  ↓
ROADMAP ITEM
  ↓
ROADMAP
  ↓
GOAL
```

And in parallel:

```text
DAILY TARGET
  ↓
WEEKLY TARGET
```

Progress must use the appropriate owning module rather than creating duplicate state.

---

# 11. Task Progress

A task can expose:

```text
NOT_STARTED
IN_PROGRESS
PARTIALLY_COMPLETED
COMPLETED
SKIPPED
CANCELLED
```

Progress measurements may include:

- completion status,
- estimated effort,
- remaining effort,
- actual effort,
- completion timestamp,
- number of attempts/sessions where available.

---

# 12. Goal Progress

Goal progress should be based on goal-specific measurable criteria where defined.

Do not assume:

```text
number of tasks completed = goal completion
```

for every goal.

A goal may use:

- milestones,
- roadmap completion,
- measurable numeric target,
- manually confirmed progress,
- domain-specific metric.

The goal module remains authoritative for goal semantics.

---

# 13. Roadmap Progress

Roadmap analytics may summarize:

```text
Total items
Completed items
In-progress items
Remaining items
Overdue items
Blocked items
Estimated remaining effort
```

However, summary values are derived from authoritative roadmap/task state.

---

# 14. Weekly Target Progress

Weekly targets compare:

```text
TARGET
vs
ACTUAL
```

Example:

```text
Target study time: 12 hours
Actual: 9.5 hours
Progress: 79.2%
```

The exact calculation depends on the target metric.

---

# 15. Plan vs Actual

A core analytics capability is comparison between intended and observed behavior.

```text
PLAN
  |
  +--> Planned duration
  +--> Planned start
  +--> Planned completion
  +--> Planned frequency
  |
  v
ACTUAL
  |
  +--> Actual duration
  +--> Actual start
  +--> Actual completion
  +--> Actual frequency
```

Useful derived measures:

```text
duration_error
start_delay
completion_delay
completion_ratio
schedule_adherence
estimate_accuracy
```

---

# 16. Estimate Accuracy

If:

```text
estimated_effort = 60 minutes
actual_effort = 75 minutes
```

then:

```text
estimate_error = actual - estimated
               = 15 minutes
```

A normalized measure may be:

```text
estimate_ratio = actual / estimated
               = 1.25
```

Interpretation should remain descriptive.

The system should avoid labeling a user negatively because estimates differ.

---

# 17. Schedule Adherence

Schedule adherence can compare planned blocks against actual execution.

Possible measures:

```text
completed_on_time
completed_late
partially_completed
missed
manually_moved
cancelled
```

Example:

```text
planned_blocks = 20
completed_as_planned = 15

adherence = 75%
```

The metric should be contextualized by cancellations, unavailable time, schedule changes, and user overrides.

---

# 18. Contextual Interpretation

Raw metrics can be misleading.

Example:

```text
Low completion rate
```

could be caused by:

- unrealistic estimates,
- insufficient availability,
- external commitments,
- illness or unexpected events,
- poor task decomposition,
- excessive task load,
- deliberate user reprioritization.

Analytics should therefore retain context where practical.

Do not infer personal causes without evidence.

---

# 19. Analytics Dimensions

Useful dimensions include:

```text
time
day_of_week
time_of_day
task_type
goal
roadmap
resource
duration_bucket
priority
deadline_distance
schedule_context
availability_context
```

Only collect dimensions that provide useful value.

Avoid unnecessary surveillance.

---

# 20. Time-Based Analytics

Common time windows:

```text
Today
Yesterday
This week
Previous week
Last 7 days
Last 30 days
Current month
Custom range
```

Analytics queries must define timezone behavior explicitly.

A user's "day" should use their configured timezone rather than server UTC boundaries.

---

# 21. Trend Calculation

Trends should compare compatible periods.

Example:

```text
Current week:
9.5 hours

Previous week:
7.0 hours
```

Difference:

```text
+2.5 hours
```

Percentage change:

```text
(9.5 - 7.0) / 7.0 × 100
```

Avoid percentage calculations when the baseline is zero unless a clearly defined alternative is used.

---

# 22. Rolling Metrics

Rolling windows can reduce sensitivity to one unusual day.

Examples:

```text
7-day completion rate
14-day average study duration
30-day schedule adherence
```

Rolling metrics should not replace raw historical records.

They are derived views.

---

# 23. Aggregation Architecture

```mermaid
flowchart TB

    TASK["Task State"]
    SCHEDULE["Schedule State"]
    PROGRESS["Progress Records"]
    ACTIVITY["Activity Records"]
    TARGET["Weekly Targets"]
    GOAL["Goal / Roadmap State"]

    EVENTS["Application / Domain Events"]

    RAW["Authoritative Evidence"]
    AGG["Analytics Aggregation"]
    METRICS["Derived Metrics"]
    DASH["Dashboard"]
    SIGNALS["Behavioral Signals"]
    PERSONAL["Personalization"]

    TASK --> EVENTS
    SCHEDULE --> EVENTS
    PROGRESS --> EVENTS
    TARGET --> EVENTS
    GOAL --> EVENTS
    EVENTS --> ACTIVITY

    ACTIVITY --> RAW
    PROGRESS --> RAW
    TASK --> RAW
    SCHEDULE --> RAW
    TARGET --> RAW

    RAW --> AGG
    AGG --> METRICS
    METRICS --> DASH
    METRICS --> SIGNALS
    SIGNALS --> PERSONAL
```

---

# 24. Synchronous vs Asynchronous Analytics

Small operations may be calculated synchronously.

Examples:

- today's progress,
- task completion count,
- simple weekly percentage.

Expensive operations should be asynchronous.

Examples:

- large historical aggregation,
- behavior analysis,
- personalization recalculation,
- trend computation over large datasets,
- imported activity processing.

Decision:

```text
CHEAP + REQUIRED NOW
    → SYNCHRONOUS

EXPENSIVE + NOT REQUIRED NOW
    → ASYNC JOB
```

---

# 25. Analytics Job Architecture

```text
Analytics Event
      ↓
Activity Record
      ↓
Job Dispatcher
      ↓
Queue
      ↓
Analytics Worker
      ↓
Aggregation
      ↓
Derived Metrics
      ↓
Behavioral Signals
```

Analytics jobs must be idempotent.

---

# 26. Derived Metrics Storage

Derived analytics may be:

- calculated on demand,
- cached,
- stored as aggregate records,
- materialized through controlled jobs.

Choice depends on:

- query cost,
- freshness requirement,
- data volume,
- access frequency.

Never duplicate authoritative state merely for convenience.

---

# 27. Cache Rules

Analytics caching is safer than caching mutable business state, but still requires invalidation/freshness rules.

Each cached metric should have:

```text
metric_key
scope
time_range
generated_at
expires_at / freshness policy
source_version where useful
```

A stale analytics cache must never be mistaken for current authoritative state.

---

# 28. Dashboard Architecture

The dashboard is a projection.

```text
PostgreSQL
   ↓
Module Query Interfaces
   ↓
Analytics Aggregation
   ↓
Dashboard Projection
   ↓
API
   ↓
Flutter
```

The dashboard must not become a hidden business owner.

---

# 29. Dashboard Data

Potential sections:

```text
Today's progress
Weekly target progress
Goal progress
Roadmap progress
Upcoming work
Completed work
Plan-vs-actual
Recent trends
Personalized insights
```

The dashboard should prioritize useful signals rather than displaying every available metric.

---

# 30. Dashboard Query Rules

Avoid:

```text
One request
    ↓
Hundreds of database queries
```

Prefer:

```text
Bounded dashboard query plan
    ↓
Parallel independent reads where safe
    ↓
Aggregation
    ↓
One structured response
```

Avoid N+1 queries.

---

# 31. Behavioral Signals

A behavioral signal is an evidence-backed pattern.

Examples:

```text
USER_OFTEN_OVERRUNS_ESTIMATES
USER_PREFERENCES_EVENING_WORK
USER_FREQUENTLY_MISSES_LATE_BLOCKS
USER_COMPLETES_SHORT_TASKS_MORE_RELIABLY
USER_HAS_HIGHER_COMPLETION_ON_DAYS_WITH_LOWER_LOAD
```

These are not diagnoses.

They are planning signals.

---

# 32. Signal Requirements

A behavioral signal should include conceptual metadata:

```text
signal_type
strength
confidence
observation_window
sample_count
generated_at
source_metrics
status
```

The system should avoid generating a strong signal from one isolated observation.

---

# 33. Confidence

Confidence should reflect evidence quality.

Conceptually:

```text
confidence =
    sample sufficiency
    + consistency
    + recency
    + data quality
```

Do not present a statistical-looking confidence value unless its calculation is actually defined and validated.

A simple implementation may instead use qualitative levels internally:

```text
LOW
MEDIUM
HIGH
```

with explicit thresholds.

---

# 34. Minimum Evidence

Before personalizing behavior, require sufficient evidence.

Example:

```text
One missed morning task
    → no personalization

Repeated missed morning blocks across multiple weeks
    → possible signal
```

The threshold must be configurable and tested.

---

# 35. Recency

Recent behavior should generally matter more than very old behavior when making current planning proposals.

But:

```text
RECENCY ≠ IGNORE HISTORY
```

Use a bounded observation window or controlled weighting.

---

# 36. Personalization Categories

Potential categories:

### Capacity

```text
realistic daily effort
realistic weekly effort
```

### Timing

```text
preferred work windows
```

### Duration

```text
preferred session length
```

### Planning

```text
buffer preference
task chunking tendency
```

### Reminders

```text
effective reminder timing
```

### Scheduling

```text
historical completion patterns
```

Personalization should remain explainable.

---

# 37. Personalization Proposal

Personalization should produce a proposal rather than silently rewriting important settings.

Example:

```text
Observed:
You complete short study blocks more consistently
than long evening blocks over the last 3 weeks.

Proposal:
Use 45-minute study blocks instead of 90-minute blocks
for similar tasks.

Reason:
12 comparable sessions
78% completion rate for shorter blocks
vs
51% for longer blocks.
```

The exact wording can be AI-assisted, but the underlying evidence must come from analytics.

---

# 38. Personalization Flow

```mermaid
sequenceDiagram
    participant Activity as Activity Records
    participant Analytics as Analytics
    participant Signals as Signal Engine
    participant Personal as Personalization
    participant User as User
    participant Scheduler as Scheduler

    Activity->>Analytics: Historical evidence
    Analytics->>Signals: Derived metrics
    Signals->>Personal: Behavioral signals
    Personal->>Personal: Generate proposal
    Personal-->>User: Explain proposal
    User->>Personal: Accept / Reject / Modify

    alt Accepted
        Personal->>Scheduler: Apply approved preference
        Scheduler->>Scheduler: Recalculate as needed
    else Rejected
        Personal->>Personal: Preserve current preference
    end
```

---

# 39. User Control

The system should allow users to:

- view important personalization,
- accept suggestions,
- reject suggestions,
- modify preferences,
- disable selected personalization,
- understand the evidence behind major suggestions.

The system must not silently make disruptive changes.

---

# 40. Scheduler Interaction

Personalization provides inputs.

The scheduler remains authoritative.

```text
Behavioral Signals
      ↓
Planning Preferences
      ↓
PlanningContext
      ↓
Scheduler
      ↓
Candidate Schedule
      ↓
Validation
      ↓
Persistence
```

Personalization cannot bypass hard constraints.

---

# 41. Hard Constraints vs Learned Preferences

Example:

```text
Hard:
Class from 10:00–12:00

Learned preference:
User often works well at 19:00
```

The scheduler must enforce:

```text
CLASS > LEARNED PREFERENCE
```

Preferences are soft constraints unless explicitly configured otherwise.

---

# 42. GitHub Activity

GitHub activity may provide evidence such as:

- commits,
- pull requests,
- repository activity.

But:

```text
GitHub Activity ≠ Learning Completion
```

It may be used as a supporting signal, not proof of understanding.

External activity must be normalized through the integration boundary.

---

# 43. Resource Consumption

Resource analytics may track:

- resource opened,
- video watched,
- document accessed,
- learning session associated with resource.

Avoid claiming:

```text
Opened resource = learned material
```

Use activity as evidence, not certainty.

---

# 44. AI Interaction

AI can help explain analytics:

```text
Analytics
   ↓
Validated metrics
   ↓
Minimal context
   ↓
AI explanation
```

AI must not invent metrics.

The source metrics must remain available to the application.

---

# 45. AI Insight Boundary

Correct:

```text
Analytics → facts
AI → explanation
User → decision
```

Incorrect:

```text
AI → invent behavioral facts
```

Incorrect:

```text
AI → directly modify schedule
```

---

# 46. Privacy

Analytics can reveal behavioral patterns.

Therefore:

- collect only useful data,
- minimize sensitive metadata,
- restrict access by user ownership,
- avoid unnecessary raw content,
- protect logs,
- apply retention policies,
- avoid exporting private analytics unnecessarily.

Analytics must not become a surveillance subsystem.

---

# 47. Data Minimization

Prefer:

```text
task_type = "study"
duration = 45
completed = true
```

over storing unnecessary raw private text when it is not needed for analytics.

When raw content is required for another subsystem, keep analytics access scoped to the minimum required fields.

---

# 48. Retention

Different data may have different retention requirements.

Conceptually:

```text
Authoritative activity
    → longer retention

Derived aggregates
    → rebuildable / controlled retention

Temporary analytics jobs
    → short retention

Debug telemetry
    → shortest practical retention
```

Deletion and account removal must propagate according to the application's data lifecycle policy.

---

# 49. Account Deletion

When a user deletes their account:

```text
User deletion
   ↓
Authoritative data deletion/anonymization policy
   ↓
Activity data
   ↓
Analytics derived data
   ↓
Caches
   ↓
Jobs
   ↓
External analytics artifacts
```

Derived analytics must not survive in a way that violates the product's deletion policy.

---

# 50. Multi-Tenant Isolation

Every analytics query must be scoped to the authenticated user.

Required pattern:

```text
Authenticated User
       ↓
User Scope
       ↓
Analytics Query
       ↓
Only Owned Evidence
```

Do not aggregate across users unless a separate, explicitly designed anonymized product-analytics system is introduced.

---

# 51. Authorization

Analytics endpoints must enforce:

```text
AUTHENTICATE
    ↓
AUTHORIZE
    ↓
USER OWNERSHIP
    ↓
QUERY DERIVED DATA
```

The client must never be able to supply an arbitrary `user_id` and retrieve another user's analytics.

---

# 52. Performance Architecture

Analytics can become expensive quickly.

Protect the database with:

- indexed activity timestamps,
- indexed user ownership,
- bounded time ranges,
- pagination,
- aggregation queries,
- precomputed metrics where justified,
- asynchronous jobs,
- controlled retention,
- query monitoring.

Never scan all historical records for every dashboard request.

---

# 53. Indexing

Likely access patterns require indexes around:

```text
user_id
occurred_at
activity_type
entity_type + entity_id
user_id + occurred_at
user_id + activity_type + occurred_at
```

Exact indexes must be validated against actual query plans.

Do not add indexes merely because they look useful.

---

# 54. Analytics Query Safety

Analytics queries must:

- use parameterized queries,
- enforce user scope,
- bound date ranges,
- avoid unbounded aggregation,
- avoid N+1,
- use appropriate indexes,
- return only required columns,
- paginate large result sets.

---

# 55. Background Aggregation

For expensive historical analysis:

```mermaid
flowchart LR

    EVENTS["Activity / Domain Events"]
    STORE["PostgreSQL"]
    DISPATCH["Job Dispatcher"]
    QUEUE["Queue"]
    WORKER["Analytics Worker"]
    AGG["Aggregation"]
    SIGNAL["Signal Generation"]
    CACHE["Derived Analytics / Cache"]

    EVENTS --> STORE
    STORE --> DISPATCH
    DISPATCH --> QUEUE
    QUEUE --> WORKER
    WORKER --> AGG
    AGG --> SIGNAL
    AGG --> CACHE
```

---

# 56. Idempotent Analytics Jobs

A job may execute twice.

Therefore:

```text
Same Input
   +
Same Aggregation Version
   →
Same Derived Result
```

where deterministic behavior is possible.

Aggregation jobs should use:

- processing windows,
- event/version markers,
- idempotency keys,
- upserts,
- controlled rebuilds.

---

# 57. Late-Arriving Data

An activity may arrive after an aggregate was calculated.

Example:

```text
Weekly aggregate generated
       ↓
Late activity arrives
       ↓
Affected window invalidated/recalculated
```

Analytics must not permanently ignore late data.

---

# 58. Corrections

If a user corrects activity:

```text
Correction
   ↓
Affected metrics identified
   ↓
Metrics recalculated
   ↓
Signals re-evaluated
```

Do not blindly append a second contradictory result without defining correction semantics.

---

# 59. Versioning

Derived analytics may require a version:

```text
metric_version
signal_version
calculation_version
```

This is useful when formulas change.

Example:

```text
estimate_accuracy_v1
estimate_accuracy_v2
```

Do not silently compare incompatible calculation versions.

---

# 60. Explainability

Every meaningful personalization proposal should be traceable to evidence.

Conceptual chain:

```text
Proposal
   ↓
Signal
   ↓
Metrics
   ↓
Activity / Progress
```

The system should be able to answer:

```text
Why was this suggestion generated?
```

without relying entirely on an LLM explanation.

---

# 61. Example Evidence Chain

```text
Proposal:
"Prefer 45-minute sessions"

        ↓

Signal:
"Short-session completion appears higher"

        ↓

Metrics:
12 comparable sessions
9 completed
3 incomplete

        ↓

Activity:
Individual schedule block outcomes
```

The evidence should be inspectable internally.

---

# 62. Avoiding False Personalization

Do not infer:

```text
One missed Monday
→ User cannot work Mondays
```

Do not infer:

```text
One long session
→ User prefers long sessions
```

Do not infer:

```text
GitHub commit
→ User mastered topic
```

Use repeated, relevant evidence.

---

# 63. Cold Start

New users have insufficient history.

Therefore:

```text
NEW USER
   ↓
Explicit Preferences
   +
Default Planning Heuristics
   ↓
Collect Evidence
   ↓
Gradual Personalization
```

Do not fabricate behavioral signals.

---

# 64. Personalization Lifecycle

```mermaid
stateDiagram-v2
    [*] --> INSUFFICIENT_EVIDENCE
    INSUFFICIENT_EVIDENCE --> OBSERVING
    OBSERVING --> SIGNAL_DETECTED
    SIGNAL_DETECTED --> VALIDATING
    VALIDATING --> PROPOSAL_READY
    VALIDATING --> OBSERVING
    PROPOSAL_READY --> USER_ACCEPTED
    PROPOSAL_READY --> USER_REJECTED
    USER_ACCEPTED --> ACTIVE_PREFERENCE
    USER_REJECTED --> OBSERVING
    ACTIVE_PREFERENCE --> REEVALUATING
    REEVALUATING --> ACTIVE_PREFERENCE
    REEVALUATING --> OBSERVING
```

---

# 65. Preference Decay

Behavior can change.

A preference learned six months ago may no longer be appropriate.

Therefore personalization should support reevaluation.

```text
Old Signal
    ↓
New Evidence
    ↓
Recalculate
    ↓
Retain / Weaken / Replace
```

Do not permanently lock users into learned behavior.

---

# 66. Manual Override

Users may intentionally override a learned preference.

Example:

```text
System:
"You often prefer 45-minute sessions."

User:
"I want 90-minute sessions for this project."
```

The explicit current preference should take precedence over a weak inferred preference.

---

# 67. Learning from Overrides

Overrides themselves may be useful evidence.

However:

```text
One override ≠ permanent preference
```

Repeated overrides can trigger reevaluation.

---

# 68. Personalization and Notifications

Notification timing may be personalized using evidence.

Example:

```text
Observed:
User frequently ignores 08:00 reminders
and acts on 18:00 reminders.

Proposal:
Move ordinary reminders toward the evening.
```

This remains a proposal and must respect quiet hours and hard constraints.

---

# 69. Analytics and Weekly Review

Weekly review can summarize:

```text
Planned effort
Actual effort
Completed tasks
Missed tasks
Rescheduled tasks
Goal progress
Roadmap progress
Weekly target progress
Estimate accuracy
Schedule adherence
```

The review should emphasize actionable information.

---

# 70. Weekly Review Flow

```mermaid
sequenceDiagram
    participant User as User
    participant API as FastAPI
    participant Analytics as Analytics
    participant DB as PostgreSQL
    participant Personal as Personalization

    User->>API: Open weekly review
    API->>Analytics: Request current week metrics
    Analytics->>DB: Query authoritative evidence
    DB-->>Analytics: Activity/progress/schedule data
    Analytics-->>API: Derived metrics
    API->>Personal: Request available signals
    Personal-->>API: Validated insights/proposals
    API-->>User: Weekly review
```

---

# 71. Goal Analytics

Goal analytics may include:

```text
goal progress
roadmap completion
task completion
deadline status
effort invested
recent activity
```

But goal completion semantics remain owned by the Goal module.

---

# 72. Roadmap Analytics

Roadmap analytics may include:

```text
completed items
remaining items
blocked items
overdue items
estimated remaining effort
actual effort
resource activity
```

The analytics layer reads roadmap state rather than owning it.

---

# 73. Task Analytics

Task analytics may include:

```text
completion rate
completion delay
estimate ratio
reschedule count
miss rate
partial completion rate
average session duration
```

Metrics should be filtered by comparable task types where appropriate.

---

# 74. Schedule Analytics

Schedule analytics may include:

```text
planned blocks
completed blocks
missed blocks
moved blocks
cancelled blocks
schedule adherence
load distribution
```

Schedule versioning must be respected.

Comparing old schedule versions to actual execution requires explicit version references.

---

# 75. Availability Analytics

Availability patterns may be compared with actual behavior.

Example:

```text
Available:
18:00–21:00

Observed:
Most completed work:
18:30–20:00
```

This may inform preference proposals.

It must not automatically rewrite fixed availability.

---

# 76. Resource Analytics

Resources may be analyzed by:

```text
opened
started
completed
time spent
associated task
associated roadmap
```

Do not equate consumption with learning outcome.

---

# 77. Integration Evidence

External integrations may contribute activity.

Examples:

```text
GitHub commit
Google Calendar event
Notion activity
YouTube resource interaction
```

External activity must remain labeled by source.

Provider failures must not create false activity.

---

# 78. Data Quality

Analytics depends on data quality.

Potential issues:

- duplicate events,
- missing duration,
- incorrect timestamps,
- stale integrations,
- device clock errors,
- deleted source records,
- late events,
- incomplete offline sync.

Analytics should expose uncertainty rather than manufacture precision.

---

# 79. Data Quality Flags

Conceptual flags:

```text
COMPLETE
PARTIAL
ESTIMATED
LATE
DUPLICATE_RESOLVED
SOURCE_UNAVAILABLE
```

These can inform internal calculations.

---

# 80. Metrics Contract

Every metric should conceptually define:

```text
metric_name
definition
input_sources
time_window
timezone
formula
freshness
version
limitations
```

This prevents different screens from calculating the same metric differently.

---

# 81. Metric Registry

A centralized metric definition is preferred.

Example:

```text
MetricRegistry
    ├── TaskCompletionRate
    ├── ScheduleAdherence
    ├── EstimateAccuracy
    ├── WeeklyTargetProgress
    ├── GoalProgress
    └── RoadmapProgress
```

Metric calculation must not be duplicated across unrelated UI screens.

---

# 82. Service Boundary

Conceptual backend structure:

```text
AnalyticsRouter
      ↓
AnalyticsService
      ↓
Metric Engine
      ↓
Analytics Queries / Repositories
      ↓
PostgreSQL

PersonalizationRouter
      ↓
PersonalizationService
      ↓
Signal Engine
      ↓
AnalyticsService / Derived Metrics
```

The exact package structure follows the modular-monolith architecture.

---

# 83. Repository Boundary

Repositories own data access.

They do not decide:

```text
"User should change schedule."
```

They provide:

```text
activity data
progress data
schedule data
metric inputs
```

Business interpretation belongs above repositories.

---

# 84. API Response Design

Analytics responses should return structured data.

Example conceptual shape:

```text
{
  "period": {...},
  "metrics": [...],
  "trends": [...],
  "insights": [...],
  "generated_at": "...",
  "freshness": "..."
}
```

Avoid returning raw database rows to Flutter.

---

# 85. Pagination

Historical analytics lists must be paginated.

Examples:

```text
/activity
/analytics/events
/analytics/history
```

Dashboard summary endpoints may return bounded aggregate results without pagination.

---

# 86. Rate Limiting

Protect expensive analytics endpoints.

Especially:

- custom date-range analytics,
- export,
- historical recalculation,
- personalization recalculation,
- AI explanation requests.

Repeated expensive requests should not overload PostgreSQL.

---

# 87. Analytics Export

If future export is implemented:

```text
Authenticated User
      ↓
Authorization
      ↓
Export Job
      ↓
Bounded Data Query
      ↓
Generated File
      ↓
Private Storage
      ↓
Short-Lived Signed URL
```

Exports must not expose another user's data.

---

# 88. AI Analytics Explanation

AI may convert metrics into natural language.

Example:

```text
Validated metrics
       ↓
Context minimization
       ↓
LLM
       ↓
Structured explanation
       ↓
Validation
       ↓
Flutter
```

The AI output must not introduce unsupported numbers.

---

# 89. AI Prompt Security

Analytics content can be treated as untrusted input.

For example, a task title could contain malicious prompt text.

Therefore:

```text
User Content
   ↓
Data Boundary
   ↓
Structured Context
   ↓
AI
```

Never treat task titles or resource text as system instructions.

---

# 90. Analytics Observability

Monitor:

```text
query latency
aggregation duration
job latency
job failure rate
metric freshness
cache hit rate
database load
signal generation volume
personalization proposal rate
```

Also monitor unexpected spikes.

---

# 91. Performance Targets

Exact targets should be established from real workloads, but the system should measure:

```text
p50
p95
p99
```

for:

- dashboard API,
- analytics queries,
- aggregation jobs,
- personalization calculation.

Do not claim a target is met without measurement.

---

# 92. Database Protection

Analytics must not starve transactional workloads.

Possible strategies:

- efficient indexes,
- bounded queries,
- asynchronous aggregation,
- read replicas if justified later,
- precomputed metrics,
- scheduled aggregation,
- query timeout limits.

Do not introduce replicas prematurely.

---

# 93. Scalability

Initial architecture:

```text
Modular Monolith
+
PostgreSQL
+
Background Worker
```

If analytics load grows:

```text
Dedicated analytics worker
        ↓
Read-optimized projections
        ↓
Optional analytics store
```

Any future extraction must preserve source-of-truth rules.

---

# 94. Failure Isolation

If analytics processing fails:

```text
CORE PRODUCT STATE
      |
      | remains available
      v
ANALYTICS JOB FAILURE
      |
      v
RETRY / ALERT
```

A dashboard analytics failure must not prevent:

- task creation,
- task completion,
- schedule execution,
- authentication,
- core planning.

---

# 95. Graceful Degradation

If analytics are temporarily unavailable:

Flutter may show:

```text
"Analytics are temporarily unavailable."
```

It must not fabricate values.

If cached metrics are available, show them with appropriate freshness indication.

---

# 96. Security Threats

Relevant threats:

- cross-user analytics access,
- IDOR/BOLA,
- inference of sensitive behavior,
- unauthorized exports,
- log leakage,
- malicious imported activity,
- prompt injection through task/resource text,
- excessive analytics queries,
- data retention violations.

Controls follow the security architecture.

---

# 97. Testing Matrix

| Area | Tests |
|---|---|
| Activity | creation, timestamps, ownership |
| Progress | status transitions, calculations |
| Metrics | formulas, boundaries, zero cases |
| Trends | comparable periods |
| Timezones | local-day boundaries |
| Signals | evidence thresholds |
| Personalization | proposal generation |
| Overrides | manual preference precedence |
| Jobs | retry/idempotency |
| Security | IDOR/RLS |
| Performance | query/load testing |
| AI | unsupported claims/prompt injection |
| E2E | action → activity → analytics → proposal |

---

# 98. Regression Tests

Every production analytics bug must result in:

```text
BUG
 ↓
ROOT CAUSE
 ↓
FIX
 ↓
REGRESSION TEST
 ↓
context.md
 ↓
repeated bugs.md if recurring
```

Do not fix a metric bug only in the UI.

Correct the underlying ownership/calculation layer.

---

# 99. Agent Operating Rules

An implementation agent must:

1. Inspect A10 before changing analytics persistence.
2. Inspect A12 for workflow semantics.
3. Inspect A13 before adding AI-based interpretation.
4. Inspect A14 for privacy/security requirements.
5. Inspect A15 for integration evidence boundaries.
6. Never duplicate metric formulas in Flutter.
7. Never treat GitHub activity as proof of learning.
8. Never allow analytics to mutate business state directly.
9. Never invent behavioral patterns from insufficient evidence.
10. Keep metric definitions centralized.
11. Use explicit timezone handling.
12. Bound expensive historical queries.
13. Use asynchronous jobs for expensive calculations.
14. Make analytics jobs idempotent.
15. Preserve historical evidence.
16. Avoid unnecessary sensitive data collection.
17. Keep dashboard as a projection.
18. Require user control for meaningful personalization.
19. Validate AI explanations against source metrics.
20. Run full security/performance/consistency gates before integration.

---

# 100. Anti-Patterns

Never implement:

```text
Flutter calculates authoritative progress
```

```text
Dashboard owns business state
```

```text
One activity automatically proves learning
```

```text
One unusual event creates permanent personalization
```

```text
AI invents analytics numbers
```

```text
Analytics query without user scope
```

```text
Unbounded full-history query on every dashboard open
```

```text
Analytics job duplicates task business rules
```

```text
Personalization silently changes hard constraints
```

```text
Historical evidence overwritten to match current metrics
```

---

# 101. End-to-End Adaptive Loop

```mermaid
flowchart TB

    PLAN["PLAN"]
    EXECUTE["EXECUTE"]
    OBSERVE["OBSERVE"]
    COMPARE["COMPARE"]
    RECALCULATE["RECALCULATE"]
    PLAN2["PLAN AGAIN"]

    SCHED["Scheduler"]
    TASK["Task / Goal / Roadmap State"]
    ACT["Activity Records"]
    ANALYTICS["Analytics"]
    SIGNALS["Behavioral Signals"]
    PERSONAL["Personalization Proposal"]
    USER["User Control"]

    PLAN --> SCHED
    SCHED --> EXECUTE
    EXECUTE --> TASK
    TASK --> ACT
    ACT --> OBSERVE
    OBSERVE --> ANALYTICS
    ANALYTICS --> COMPARE
    COMPARE --> SIGNALS
    SIGNALS --> PERSONAL
    PERSONAL --> USER
    USER --> RECALCULATE
    RECALCULATE --> SCHED
    SCHED --> PLAN2
```

---

# 102. Plan-vs-Actual Flow

```mermaid
sequenceDiagram
    participant Scheduler
    participant DB as PostgreSQL
    participant User
    participant Activity
    participant Analytics

    Scheduler->>DB: Persist schedule
    User->>Activity: Execute work
    Activity->>DB: Persist actual activity

    Analytics->>DB: Load planned state
    Analytics->>DB: Load actual evidence
    DB-->>Analytics: Plan + Actual

    Analytics->>Analytics: Compare
    Analytics-->>User: Progress / comparison
```

---

# 103. Personalization Architecture

```mermaid
flowchart LR

    A["Activity Evidence"]
    B["Progress Evidence"]
    C["Schedule Evidence"]
    D["Integration Evidence"]

    E["Metric Engine"]
    F["Behavioral Signal Engine"]
    G["Personalization Engine"]
    H["Proposal"]
    I["User Decision"]
    J["Planning Preferences"]
    K["Scheduler"]

    A --> E
    B --> E
    C --> E
    D --> E

    E --> F
    F --> G
    G --> H
    H --> I
    I --> J
    J --> K
```

---

# 104. Data Trust Boundary

```mermaid
flowchart LR

    SOURCE["Authoritative Sources"]
    EVIDENCE["Evidence"]
    METRIC["Validated Metrics"]
    SIGNAL["Behavioral Signals"]
    PROPOSAL["Personalization Proposal"]
    USER["User Decision"]
    SCHED["Scheduler"]

    SOURCE --> EVIDENCE
    EVIDENCE --> METRIC
    METRIC --> SIGNAL
    SIGNAL --> PROPOSAL
    PROPOSAL --> USER
    USER --> SCHED
```

The further right the data travels, the more interpretive it becomes.

---

# 105. Analytics Lifecycle

```mermaid
stateDiagram-v2
    [*] --> CAPTURED
    CAPTURED --> VALIDATED
    VALIDATED --> AGGREGATED
    AGGREGATED --> METRIC_READY
    METRIC_READY --> SIGNAL_EVALUATION
    SIGNAL_EVALUATION --> NO_SIGNAL
    SIGNAL_EVALUATION --> SIGNAL_READY
    SIGNAL_READY --> PROPOSAL
    PROPOSAL --> USER_REVIEW
    USER_REVIEW --> ACCEPTED
    USER_REVIEW --> REJECTED
    ACCEPTED --> PLANNING_INPUT
    REJECTED --> OBSERVE_AGAIN
    NO_SIGNAL --> OBSERVE_AGAIN
    PLANNING_INPUT --> OBSERVE_AGAIN
    OBSERVE_AGAIN --> CAPTURED
```

---

# 106. Frozen Architectural Invariants

The following rules are mandatory unless this document is intentionally revised.

1. Analytics is derived knowledge, not authoritative product state.
2. PostgreSQL remains the persistent source of truth.
3. Task state remains owned by the Task module.
4. Goal state remains owned by the Goal module.
5. Roadmap state remains owned by the Roadmap module.
6. Schedule state remains owned by the Scheduler/schedule subsystem.
7. Activity records represent observed evidence.
8. Historical evidence must not be silently rewritten.
9. Corrections must remain auditable where required.
10. Progress semantics remain owned by their relevant modules.
11. Analytics must not directly mutate core business state.
12. Dashboard is a projection.
13. Dashboard is not a hidden business owner.
14. Metric definitions must be explicit.
15. Duplicate metric formulas across screens are prohibited.
16. Analytics queries must be user-scoped.
17. RLS and backend authorization provide defense in depth.
18. Analytics endpoints must prevent IDOR/BOLA.
19. Timezone handling must be explicit.
20. User-local day boundaries must not be assumed to be UTC.
21. Expensive analytics must use bounded queries.
22. Large historical processing should be asynchronous.
23. Analytics jobs must be idempotent.
24. Late-arriving activity must be handled.
25. Derived metrics must be versionable when formulas change.
26. Cached analytics must have freshness semantics.
27. Stale analytics must not be presented as authoritative current state.
28. Personalization requires sufficient evidence.
29. One isolated event must not create a strong behavioral signal.
30. Personalization must be reevaluated over time.
31. Explicit user preferences take precedence over weak inferred preferences.
32. Users retain control over meaningful personalization.
33. Personalization cannot violate hard constraints.
34. Scheduler remains schedule authority.
35. AI cannot invent analytics facts.
36. AI explanations must be grounded in validated metrics.
37. GitHub activity is evidence, not proof of learning.
38. Resource consumption is evidence, not proof of learning.
39. External integration activity must remain source-labeled.
40. Analytics collection must follow data minimization.
41. Sensitive behavioral information must be protected.
42. Analytics must not become a surveillance subsystem.
43. Account deletion must include derived analytics according to deletion policy.
44. Analytics failure must not break core planning.
45. Analytics processing must be observable.
46. Expensive analytics must not starve transactional database workloads.
47. N+1 analytics queries are prohibited.
48. Unbounded dashboard queries are prohibited.
49. Repository code must not own business interpretation.
50. Flutter must not become the authoritative analytics calculator.
51. Background workers must reuse existing application/domain capabilities.
52. Notification behavior must remain separate from analytics ownership.
53. AI personalization proposals require application validation.
54. Security-sensitive analytics access must be audited where appropriate.
55. Export operations must be authenticated and user-scoped.
56. Analytics formulas must have defined limitations.
57. Metrics must distinguish missing data from zero.
58. Zero-baseline percentage changes must be handled explicitly.
59. Production analytics bugs require regression tests.
60. Any architecture change must update the relevant source-of-truth documents.

---

# 107. Definition of Done

The analytics, progress, and personalization architecture is implementation-ready only when:

- activity ownership is explicit,
- progress ownership is explicit,
- metric definitions are documented,
- plan-vs-actual semantics are defined,
- timezone behavior is tested,
- user scoping is enforced,
- RLS is verified,
- analytics queries are bounded,
- dashboard aggregation avoids N+1,
- expensive calculations are asynchronous,
- jobs are idempotent,
- late data is handled,
- metric versions are considered,
- behavioral evidence thresholds are defined,
- personalization remains user-controlled,
- hard constraints remain protected,
- AI explanations are grounded,
- privacy requirements are implemented,
- retention/deletion behavior is defined,
- performance is measured,
- observability is implemented,
- security tests pass,
- integration tests pass,
- E2E adaptive-loop tests pass,
- `context.md` is updated,
- recurring failures are recorded in `repeated bugs.md`,
- feature branch is committed and pushed,
- feature reaches `test`,
- full integration tests pass,
- staging/manual review passes,
- only then is the feature eligible for `main`.

---

# 108. Final Architecture Principle

The analytics subsystem follows:

```text
OBSERVE
   ↓
RECORD EVIDENCE
   ↓
MEASURE
   ↓
COMPARE
   ↓
UNDERSTAND PATTERNS
   ↓
PROPOSE
   ↓
USER DECIDES
   ↓
SCHEDULER PLANS
   ↓
EXECUTE
   ↓
OBSERVE AGAIN
```

The fundamental separation is:

```text
APPLICATION STATE → WHAT IS TRUE

ACTIVITY → WHAT HAPPENED

ANALYTICS → WHAT THE DATA SHOWS

PERSONALIZATION → WHAT MAY BE USEFUL

AI → HOW INFORMATION MAY BE EXPLAINED

SCHEDULER → WHAT SHOULD BE PLANNED

USER → FINAL CONTROL
```

Therefore:

> **The system learns from observed behavior without allowing derived analytics or AI inference to silently become authoritative user state.**
