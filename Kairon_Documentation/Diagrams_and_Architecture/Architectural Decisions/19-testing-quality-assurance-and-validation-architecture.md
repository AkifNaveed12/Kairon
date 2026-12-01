# A19 — Testing, Quality Assurance & Validation Architecture

## 1. Purpose

This document defines the testing, quality assurance, validation, regression, security, performance, reliability, and release-validation architecture for the Adaptive Personal Planning System.

The objective is not merely to achieve code coverage.

The objective is to prove, with appropriate evidence, that the system is:

- correct,
- secure,
- maintainable,
- testable,
- performant,
- reliable,
- observable,
- consistent with the architecture,
- safe under failure,
- safe under concurrency,
- safe under AI uncertainty,
- ready for integration and production.

The governing principle is:

```text
CODE COMPILES
    ≠
FEATURE WORKS
    ≠
SYSTEM IS CORRECT
    ≠
SYSTEM IS SECURE
    ≠
SYSTEM IS PRODUCTION-READY
```

A feature is complete only after its behavior has been validated at the appropriate levels.

---

# 2. Quality Model

Quality is evaluated across:

```text
FUNCTIONAL CORRECTNESS
        ↓
ARCHITECTURAL CONSISTENCY
        ↓
SECURITY
        ↓
DATA INTEGRITY
        ↓
PERFORMANCE
        ↓
RELIABILITY
        ↓
OBSERVABILITY
        ↓
USER EXPERIENCE
        ↓
DEPLOYMENT READINESS
```

No single test category is sufficient.

---

# 3. Testing Pyramid

The default testing strategy follows:

```text
                 E2E
                /   \
          System / Integration
              /       \
          Service / Component
            /             \
        Unit / Domain / Repository
```

More tests should generally exist at the lower, faster layers.

Expensive E2E tests should validate critical user journeys rather than every internal branch.

---

# 4. Test Layers

| Layer | Purpose |
|---|---|
| Static analysis | Catch structural/code problems |
| Unit | Validate isolated logic |
| Domain | Validate business rules |
| Repository | Validate persistence behavior |
| Service | Validate application orchestration |
| API | Validate contracts/security |
| Component | Validate Flutter components |
| Integration | Validate module/provider interaction |
| System | Validate complete backend behavior |
| E2E | Validate user journeys |
| Security | Validate threat controls |
| Performance | Validate latency/load/scalability |
| Reliability | Validate failure/recovery |
| AI evaluation | Validate AI-specific behavior |
| Release validation | Validate production readiness |

---

# 5. Test Ownership

Every module owns its tests.

```text
MODULE
  ↓
IMPLEMENTATION
  ↓
UNIT TESTS
  ↓
INTEGRATION TESTS
  ↓
SYSTEM IMPACT
```

Cross-module tests belong at the integration/system level rather than duplicating internal tests everywhere.

---

# 6. Requirement Traceability

Every significant requirement should map to:

```text
REQUIREMENT
    ↓
DESIGN
    ↓
IMPLEMENTATION
    ↓
UNIT TEST
    ↓
INTEGRATION TEST
    ↓
E2E / ACCEPTANCE TEST
```

Example:

```text
Requirement:
Missed task causes dynamic rescheduling.

Implementation:
DynamicRescheduler

Tests:
- unit
- service
- scheduler integration
- API
- E2E
```

This prevents requirements from becoming undocumented assumptions.

---

# 7. Test Case Structure

Tests should make intent obvious.

Preferred structure:

```text
Given
When
Then
```

Example:

```text
Given a task with 60 minutes remaining
And a missed scheduled block

When dynamic rescheduling runs

Then remaining effort is preserved
And hard constraints are respected
And a new valid schedule is generated
```

---

# 8. Test Naming

Test names should describe behavior.

Good:

```text
rescheduler_preserves_remaining_effort_after_missed_block
```

Weak:

```text
test_rescheduler_1
```

For Flutter:

```text
shows_retry_state_when_schedule_request_fails
```

---

# 9. Unit Testing

Unit tests validate isolated behavior.

Good unit-test targets:

- domain entities,
- value objects,
- validation,
- prioritization,
- scheduling heuristics,
- conflict classification,
- notification policies,
- analytics formulas,
- personalization thresholds,
- retry policies,
- serialization,
- utility logic.

Unit tests should be deterministic.

---

# 10. Domain Testing

Domain rules are high-value test targets because they define correctness independent of infrastructure.

Test:

- hard constraints,
- task state transitions,
- goal rules,
- roadmap rules,
- dependency rules,
- schedule validation,
- dynamic rescheduling,
- weekly target calculations,
- notification lifecycle,
- conflict rules.

Domain tests should not require HTTP, Flutter, or real provider APIs.

---

# 11. Repository Testing

Repository tests validate:

- queries,
- ownership filtering,
- transactions,
- pagination,
- ordering,
- concurrency,
- constraints,
- indexes/query behavior where practical.

Important:

```text
Repository test
≠
business-rule test
```

Repositories should not become the place where business decisions are hidden.

---

# 12. Service Testing

Service tests validate application orchestration.

Example:

```text
TaskService
    ↓
Authorization
    ↓
Validation
    ↓
Domain rule
    ↓
Repository
    ↓
Notification
```

Test:

- correct calls,
- transaction boundaries,
- failure handling,
- authorization,
- idempotency,
- integration orchestration.

---

# 13. API Testing

API tests validate:

- authentication,
- authorization,
- request validation,
- response schema,
- status codes,
- pagination,
- filtering,
- rate limits,
- idempotency,
- concurrency,
- error envelopes.

Every protected endpoint should have unauthorized and cross-user access tests.

---

# 14. Contract Testing

API contracts must remain synchronized between Flutter and FastAPI.

Test:

```text
Request schema
Response schema
Error schema
Enum values
Nullable fields
Pagination
Versioning
```

Generated OpenAPI should be reviewed when contracts change.

---

# 15. Flutter Testing

Flutter tests should cover:

### Widget tests

- rendering,
- states,
- interactions,
- accessibility semantics.

### Component tests

- shared buttons,
- cards,
- inputs,
- navigation,
- loading/error states.

### Feature tests

- screen behavior,
- API state handling,
- local cache behavior.

### Integration tests

- authentication,
- navigation,
- synchronization,
- schedule interaction,
- task completion.

---

# 16. UI State Matrix

Every important screen should be tested for:

```text
LOADING
SUCCESS
EMPTY
ERROR
RETRY
OFFLINE
SYNCING
CONFLICT
PARTIAL
```

Do not test only the happy path.

---

# 17. UI Visual Validation

For Stitch-derived screens:

```text
Stitch Reference
      ↓
Flutter Implementation
      ↓
Screenshot
      ↓
Visual Comparison
```

Validate:

- spacing,
- typography,
- colors,
- alignment,
- component sizing,
- icons,
- navigation,
- states,
- animations where applicable.

Visual fidelity must not be sacrificed for convenience.

---

# 18. Accessibility Testing

Validate:

- semantic labels,
- screen-reader navigation,
- keyboard/accessibility navigation where applicable,
- touch targets,
- contrast,
- text scaling,
- focus order,
- non-color-only status communication.

Accessibility is part of feature correctness.

---

# 19. Integration Testing

Integration tests validate interactions between real architectural boundaries.

Examples:

```text
Service → Repository → Database
Service → Scheduler
Service → NotificationService
AI Service → Validation
Integration Service → Provider Adapter
Worker → Job Handler
```

Use controlled test infrastructure rather than production services.

---

# 20. Database Integration Tests

Test:

- migrations,
- constraints,
- foreign keys,
- RLS,
- transactions,
- rollback,
- concurrent updates,
- ownership isolation,
- pagination.

Important scenarios:

```text
User A cannot read User B data
User A cannot mutate User B data
Stale version cannot overwrite newer version
```

---

# 21. RLS Testing

RLS should have explicit tests.

Example:

```text
User A:
SELECT own task → allowed

User A:
SELECT User B task → denied

User A:
UPDATE User B task → denied
```

RLS tests should run against the actual configured policy layer.

---

# 22. Authorization Testing

Authentication alone is insufficient.

Test:

```text
Unauthenticated → reject

Authenticated + wrong owner → reject

Authenticated + correct owner → allow
```

This protects against IDOR/BOLA.

---

# 23. Security Test Categories

Security testing includes:

- authentication,
- authorization,
- IDOR/BOLA,
- injection,
- SSRF,
- file upload,
- secrets,
- OAuth,
- webhook verification,
- rate limiting,
- replay,
- prompt injection,
- tool abuse,
- data leakage,
- cache isolation.

---

# 24. Input Validation Tests

Test:

- missing fields,
- wrong types,
- oversized strings,
- invalid UUIDs,
- invalid enums,
- invalid dates,
- invalid ranges,
- malicious payloads,
- unexpected nested objects,
- extra fields where forbidden.

The API must fail safely.

---

# 25. SQL Injection Testing

Repository/API tests should verify that malicious values remain data rather than executable SQL.

Never construct SQL using unsafe string concatenation.

Use:

- parameterized queries,
- ORM-safe expressions,
- validated filters.

---

# 26. SSRF Testing

For user-controlled URLs:

Test:

```text
localhost
127.0.0.1
private IP ranges
link-local addresses
metadata endpoints
internal hostnames
redirect chains
unsupported protocols
```

The system must enforce an explicit outbound-request policy.

---

# 27. File Security Testing

Test:

- oversized files,
- invalid MIME,
- extension mismatch,
- malicious filenames,
- path traversal,
- executable content,
- malformed PDFs/images,
- unauthorized file access,
- expired signed URLs.

Uploaded content must not become executable application code.

---

# 28. AI Security Testing

Test:

- prompt injection,
- malicious task titles,
- malicious resource content,
- oversized context,
- unsupported tool requests,
- malformed structured outputs,
- hallucinated fields,
- unauthorized data requests,
- stale AI proposals,
- model/provider failures.

AI outputs must be treated as untrusted.

---

# 29. AI Functional Evaluation

AI behavior requires more than ordinary unit tests.

Evaluate:

```text
accuracy
schema validity
instruction adherence
grounding
consistency
safety
latency
cost
fallback behavior
```

Use representative evaluation datasets.

---

# 30. AI Regression Dataset

Maintain controlled examples for:

- voice extraction,
- roadmap extraction,
- task extraction,
- timetable extraction,
- planning explanation,
- personalization explanation.

When prompts/models/providers change:

```text
Run evaluation set
    ↓
Compare results
    ↓
Detect regression
    ↓
Approve / reject change
```

---

# 31. Structured AI Output Testing

Test invalid model outputs:

```text
missing required field
wrong type
unknown enum
extra dangerous instruction
invalid date
invalid duration
contradictory values
```

The validator must reject unsafe/invalid outputs.

---

# 32. Scheduler Testing

The scheduler is a critical subsystem.

Test:

- hard constraints,
- soft preferences,
- availability,
- deadlines,
- task priorities,
- dependencies,
- task splitting,
- remaining effort,
- schedule conflicts,
- infeasible plans,
- deterministic behavior,
- stale context,
- manual overrides,
- dynamic rescheduling.

---

# 33. Scheduler Invariant Tests

Examples:

```text
No schedule block overlaps a hard commitment.

No scheduled block exceeds available capacity.

No task receives negative remaining effort.

No dependency is scheduled after a dependent task.

No deadline is silently violated.

Hard constraints are never treated as soft preferences.
```

---

# 34. Scheduler Property Testing

Where practical, generate combinations of:

```text
tasks
durations
deadlines
availability
fixed commitments
dependencies
preferences
```

Then assert global invariants.

This is more powerful than testing only hand-written examples.

---

# 35. Scheduler Determinism

Given identical inputs:

```text
PlanningContext + SchedulerVersion
```

the scheduler should produce deterministic results where deterministic behavior is intended.

If randomness is introduced later:

- seed it where testing requires determinism,
- record algorithm/version,
- preserve reproducibility.

---

# 36. Dynamic Rescheduling Tests

Test:

```text
missed task
partial completion
new urgent task
deadline moved
availability changed
fixed commitment added
schedule conflict
manual override
```

Verify:

```text
remaining effort preserved
completed effort not duplicated
hard constraints preserved
old schedule invalidated appropriately
new schedule version created
```

---

# 37. Offline Testing

Test:

- cached reads,
- queued mutations,
- retry,
- app restart,
- conflict,
- stale version,
- multi-device updates,
- temporary IDs,
- dependency ordering,
- cache rebuild.

Offline functionality must be tested under actual disconnected conditions where practical.

---

# 38. Synchronization Property Tests

Invariants:

```text
Duplicate mutation → one logical effect.

Stale version → no silent overwrite.

Unauthorized mutation → no state change.

Failed mutation → remains observable.

Successful sync → local state converges toward server state.
```

---

# 39. Notification Testing

Test:

- category policies,
- preferences,
- quiet hours,
- timezone,
- deduplication,
- retries,
- invalid tokens,
- stale reminders,
- deep links,
- read state,
- delivery failure.

Provider calls should be mocked/contract-tested outside provider integration tests.

---

# 40. Analytics Testing

Test:

- formulas,
- time boundaries,
- timezone,
- zero baseline,
- missing data,
- late events,
- duplicate events,
- corrections,
- metric versioning,
- evidence thresholds.

Analytics must never invent values.

---

# 41. Personalization Testing

Test:

```text
insufficient evidence
sufficient evidence
signal confidence
manual override
rejection
preference decay
changed behavior
```

Verify that personalization does not silently modify hard constraints.

---

# 42. Background Job Testing

Test:

- queue submission,
- job claim,
- retry,
- backoff,
- timeout,
- cancellation,
- duplicate execution,
- stale lease,
- dead-letter,
- graceful worker shutdown.

The handler must be safe under at-least-once delivery.

---

# 43. Integration Provider Testing

For Google Calendar, GitHub, Notion, YouTube, AI, FCM, and other providers:

Use:

```text
Unit
+
Adapter contract
+
Mock provider
+
Sandbox/integration environment where available
+
Failure simulation
```

Do not make ordinary unit tests depend on live third-party services.

---

# 44. OAuth Testing

Test:

- authorization initiation,
- state validation,
- callback validation,
- token exchange,
- token refresh,
- revoked authorization,
- expired token,
- insufficient scope,
- disconnect,
- reauthorization.

Never expose provider tokens to Flutter unnecessarily.

---

# 45. Webhook Testing

Test:

- signature validation,
- timestamp/replay protection where supported,
- malformed payload,
- duplicate webhook,
- unknown event,
- unauthorized provider,
- processing failure,
- retry behavior.

Webhook handlers must be idempotent.

---

# 46. Performance Testing

Performance testing measures:

```text
latency
throughput
resource usage
database load
external dependency latency
queue delay
memory
CPU
```

Use:

```text
p50
p95
p99
```

Do not rely solely on average latency.

---

# 47. Performance Test Types

### Load test

Expected traffic.

### Stress test

Beyond expected traffic.

### Spike test

Sudden traffic increase.

### Soak test

Long-duration workload.

### Capacity test

Determine practical system limits.

---

# 48. API Performance

Measure representative endpoints:

```text
authentication
dashboard
task list
task mutation
schedule generation
notification list
analytics
AI request
integration sync
```

AI and provider endpoints must be measured separately because external latency can dominate.

---

# 49. Database Performance

Monitor:

- slow queries,
- query count,
- index usage,
- lock contention,
- connection pool saturation,
- transaction duration,
- N+1 behavior.

Performance optimization must begin with measurement.

---

# 50. Queue Performance

Measure:

```text
queue depth
enqueue latency
wait time
processing time
retry rate
failure rate
worker utilization
```

Backpressure must be tested.

---

# 51. Reliability Testing

Reliability tests intentionally exercise failures.

Examples:

```text
database unavailable
queue unavailable
provider timeout
provider rate limit
worker crash
API restart
network loss
partial deployment
```

The system should recover or fail safely.

---

# 52. Graceful Degradation

Test:

```text
AI unavailable
    → deterministic core still works

Google unavailable
    → internal calendar still works

GitHub unavailable
    → planning still works

FCM unavailable
    → notification intent remains persisted

Analytics unavailable
    → core task/schedule functions still work

n8n unavailable
    → core backend still works
```

External providers are dependencies, not the core source of truth.

---

# 53. Disaster Recovery Testing

Validate:

- database backup restoration,
- migration recovery,
- rollback procedure,
- configuration restoration,
- secret rotation,
- queue recovery,
- worker recovery.

A backup that has never been restored is not fully validated.

---

# 54. Deployment Testing

Before production:

```text
Build
 ↓
Unit
 ↓
Integration
 ↓
Security
 ↓
Performance smoke
 ↓
Migration validation
 ↓
Artifact validation
 ↓
Staging deployment
 ↓
E2E smoke
 ↓
Manual acceptance
 ↓
Production
```

---

# 55. CI Pipeline

Conceptual pipeline:

```mermaid
flowchart LR

    COMMIT["Commit / PR"]
    FORMAT["Format"]
    LINT["Lint"]
    TYPE["Type Check"]
    UNIT["Unit Tests"]
    SECURITY["Security Checks"]
    BUILD["Build"]
    INTEGRATION["Integration Tests"]
    E2E["E2E"]
    ARTIFACT["Release Artifact"]

    COMMIT --> FORMAT
    FORMAT --> LINT
    LINT --> TYPE
    TYPE --> UNIT
    UNIT --> SECURITY
    SECURITY --> BUILD
    BUILD --> INTEGRATION
    INTEGRATION --> E2E
    E2E --> ARTIFACT
```

Not every expensive test must run on every developer commit, but protected branches must have appropriate gates.

---

# 56. Branch Testing Strategy

The project workflow is:

```text
feature/*
    ↓
test
    ↓
dev
    ↓
main
```

## Feature branch

Fast feedback:

- format,
- lint,
- type checks,
- unit tests,
- focused integration tests.

## test branch

Integration validation:

- complete unit suite,
- integration suite,
- component tests,
- system tests,
- relevant E2E,
- security checks.

## dev branch

Staging validation:

- deployment smoke,
- full E2E,
- UI review,
- integration validation,
- production-like configuration.

## main

Production-ready artifact only.

---

# 57. Pull Request Quality Gate

A feature PR should include:

```text
Requirement
Implementation summary
Tests added
Tests executed
Security considerations
Performance considerations
Migration impact
API impact
UI impact
Known limitations
```

Keep PRs reviewable.

---

# 58. Test Environment Separation

Environments:

```text
development
test
dev/staging
production
```

Test environments must not accidentally point to production databases or provider credentials.

---

# 59. Test Data

Test data should be:

- synthetic,
- deterministic where needed,
- isolated,
- reproducible,
- privacy-safe.

Never copy production private data into development casually.

---

# 60. Test Fixtures

Fixtures should be:

```text
small
reusable
explicit
version-controlled
```

Avoid enormous fixture files that obscure test intent.

---

# 61. Mocking Strategy

Mock:

- external providers,
- expensive AI calls,
- network failures,
- FCM,
- Google/GitHub/Notion/YouTube APIs.

Do not mock the code under test so heavily that the test only verifies the mock.

---

# 62. Contract vs Mock

Use mocks for:

```text
fast deterministic tests
```

Use contract/integration tests for:

```text
actual adapter compatibility
```

Both are required for important external providers.

---

# 63. Test Isolation

Tests must not depend on execution order.

Avoid:

```text
test A modifies shared global state
test B expects it
```

Each test should create/clean its own required state.

---

# 64. Database Transaction Tests

Where transaction rollback is required:

```text
BEGIN
  operation A
  operation B fails
ROLLBACK
```

Verify:

```text
A is not partially committed
```

---

# 65. Concurrency Tests

Test simultaneous operations:

```text
Two task updates
Two schedule generations
Two notification jobs
Two webhook deliveries
Two sync mutations
```

Verify:

- no lost updates,
- no duplicate logical effects,
- no corrupted state.

---

# 66. Race Condition Testing

Important race scenarios:

```text
task completion vs reschedule
schedule generation vs availability update
notification delivery vs cancellation
OAuth refresh vs disconnect
sync mutation vs server update
AI proposal vs schedule version change
```

These tests protect architecture boundaries.

---

# 67. Migration Testing

Every DB migration must test:

```text
upgrade
fresh install
rollback strategy where supported
existing data compatibility
indexes
constraints
RLS
```

Do not treat migrations as simple SQL files with no validation.

---

# 68. Backward Compatibility

When APIs or database schemas change:

```text
old client
+
new backend
```

must remain safe for the supported compatibility window.

Use additive changes where practical.

Avoid breaking fields without migration planning.

---

# 69. Feature Flags

Feature flags may be used for:

- gradual rollout,
- risky AI capabilities,
- experimental scheduler behavior,
- new notification policies.

Flags must:

- have owners,
- have clear defaults,
- be observable,
- be removable.

Do not leave permanent flag complexity.

---

# 70. Canary / Gradual Rollout

For risky production changes:

```text
small rollout
    ↓
observe
    ↓
expand
    ↓
full rollout
```

Monitor:

- errors,
- latency,
- user-facing failures,
- AI regressions,
- scheduler anomalies.

---

# 71. Release Smoke Tests

Immediately after deployment:

```text
health
readiness
authentication
task read/write
schedule read
notification state
database connectivity
worker processing
critical integration path
```

Only minimal high-value checks should block release.

---

# 72. Production Monitoring

Monitor:

```text
API error rate
p95/p99 latency
DB health
queue depth
worker failure
external provider errors
AI failure/cost
notification failure
sync conflicts
security events
```

Alerts must be actionable.

---

# 73. Error Budgets

Where operational maturity permits, track:

```text
availability
error rate
latency
failed jobs
```

Do not define arbitrary targets without measurement and product requirements.

---

# 74. Observability Correlation

A production incident should be traceable through:

```text
request_id
correlation_id
job_id
notification_id
schedule_version
user-scoped entity IDs
```

Sensitive data must remain protected.

---

# 75. Audit Verification

Security-sensitive actions should have audit tests.

Examples:

```text
OAuth connected
OAuth disconnected
security preference changed
important schedule override
AI proposal accepted
notification policy changed
```

---

# 76. Test Failure Classification

When a test fails, classify:

```text
CODE DEFECT
TEST DEFECT
ENVIRONMENT FAILURE
DEPENDENCY FAILURE
FLAKINESS
EXPECTED CONTRACT CHANGE
```

Do not randomly modify production code until the cause is understood.

---

# 77. Flaky Test Policy

Flaky tests must not be ignored.

Process:

```text
Detect
 ↓
Quarantine only when necessary
 ↓
Investigate root cause
 ↓
Fix
 ↓
Restore to required gate
```

A permanently skipped test is a hidden defect.

---

# 78. Regression Testing

Every production defect should produce:

```text
Root cause
+
Fix
+
Regression test
```

If the same class of defect repeats:

```text
Add repeated bugs.md entry
```

and evaluate whether the architecture/code guideline needs strengthening.

---

# 79. Security Regression

Security bugs require regression tests that prove:

```text
attack fails
```

not merely:

```text
normal request succeeds
```

Examples:

```text
User A cannot access User B resource.

Malicious URL cannot reach internal network.

Expired OAuth token cannot be used.

Prompt injection cannot bypass tool authorization.
```

---

# 80. Performance Regression

Track important baselines.

Example:

```text
Dashboard p95
Schedule generation p95
Task API p95
Sync duration
Queue wait time
```

A major regression should block or trigger explicit review.

---

# 81. Test Coverage

Coverage is useful but not sufficient.

Do not optimize for:

```text
100% lines
```

at the expense of meaningful behavior.

Prioritize:

```text
business rules
security
critical workflows
failure handling
concurrency
data integrity
```

---

# 82. Critical Path Coverage

Highest-value paths include:

```text
authentication
task lifecycle
goal/roadmap lifecycle
schedule generation
dynamic rescheduling
offline synchronization
notification lifecycle
AI proposal validation
OAuth lifecycle
file processing
authorization
```

---

# 83. Test Data Boundaries

Never let test data accidentally cross:

```text
test → staging
staging → production
```

Use environment-specific credentials and databases.

---

# 84. Secrets in Testing

Tests must never hard-code:

- production API keys,
- service-role secrets,
- OAuth client secrets,
- FCM credentials,
- database passwords.

Use secure CI secret storage.

---

# 85. Dependency Security

CI should check:

- vulnerable dependencies,
- lockfile consistency,
- malicious packages where supported,
- container base image vulnerabilities,
- secret leaks.

Dependency updates must still be tested for compatibility.

---

# 86. Static Analysis

Run appropriate:

```text
formatter
linter
type checker
dead-code checks where available
security scanner
dependency scanner
```

Static analysis is a first-line defense, not a substitute for runtime testing.

---

# 87. Build Validation

Verify:

```text
Flutter build
FastAPI startup
worker startup
database migrations
configuration loading
Docker image
CI artifact
```

A successful compile is only the first gate.

---

# 88. Environment Configuration Tests

Test missing/invalid configuration.

Example:

```text
Missing DATABASE_URL
Invalid AI key
Missing FCM config
Invalid OAuth config
```

The application should fail clearly and safely.

Never silently use production credentials as fallback.

---

# 89. Health Checks

Production health tests:

```text
/health
/ready
```

Health should distinguish:

```text
process alive
```

from:

```text
dependencies ready
```

Do not make health checks unnecessarily expensive.

---

# 90. Worker Health

Worker monitoring should detect:

- heartbeat absence,
- queue starvation,
- stuck jobs,
- excessive retry rate,
- dead-letter growth.

A healthy API does not imply a healthy worker system.

---

# 91. End-to-End Critical Journey

A primary E2E scenario:

```mermaid
sequenceDiagram
    participant User
    participant App as Flutter
    participant API as FastAPI
    participant DB as PostgreSQL
    participant Scheduler
    participant Worker

    User->>App: Sign in
    App->>API: Authenticate/session
    API-->>App: Session

    User->>App: Create goal
    App->>API: Goal request
    API->>DB: Persist goal
    DB-->>API: Goal
    API-->>App: Goal created

    User->>App: Create roadmap/task
    App->>API: Request
    API->>DB: Persist
    DB-->>API: Saved
    API-->>App: State

    User->>App: Generate schedule
    App->>API: Planning request
    API->>Scheduler: Build PlanningContext
    Scheduler->>DB: Persist schedule version
    DB-->>Scheduler: Saved
    Scheduler-->>API: Schedule
    API-->>App: Schedule

    User->>App: Complete task
    App->>API: Completion
    API->>DB: Persist activity/state
    DB-->>API: Saved
    API-->>App: Updated state

    Worker->>API: Analytics/background processing
    API->>DB: Derived processing
```

---

# 92. Release Candidate Validation

Before release candidate:

```text
All required tests pass
        ↓
Security scan passes
        ↓
Migration validated
        ↓
Build reproducible
        ↓
Staging E2E passes
        ↓
Manual UI review passes
        ↓
Performance smoke passes
        ↓
Release candidate approved
```

---

# 93. Production Release Gate

The final gate is:

```text
FEATURE
 ↓
UNIT
 ↓
INTEGRATION
 ↓
SECURITY
 ↓
PERFORMANCE
 ↓
E2E
 ↓
STAGING
 ↓
MANUAL REVIEW
 ↓
CONTEXT UPDATE
 ↓
GIT CLEAN
 ↓
MAIN
 ↓
DEPLOY
 ↓
POST-DEPLOY SMOKE
 ↓
MONITOR
```

---

# 94. Rollback Validation

Rollback procedures should be tested.

Possible rollback targets:

```text
application artifact
feature flag
database-compatible code
configuration
provider integration
AI model/prompt
```

Never assume rollback is safe if the database schema has already moved incompatibly.

---

# 95. Database Rollback Principle

Prefer:

```text
expand
 ↓
deploy compatible code
 ↓
migrate data
 ↓
contract later
```

over:

```text
breaking schema change
 ↓
hope rollback works
```

This reduces deployment coupling.

---

# 96. Test Documentation

Every major feature should document:

```text
What was tested
What was not tested
Known limitations
Environment used
External dependencies
Manual steps
```

Do not claim tests that were not executed.

---

# 97. Context Update Requirement

After a feature passes its quality gates:

```text
context.md
```

must record:

```text
## [DATE] — [FEATURE]

Changed: ...
Issue / Root Cause: ...
Resolution: ...
Affected: ...
```

Keep entries concise and factual.

---

# 98. Repeated Bug Analysis

If a bug appears repeatedly:

```text
Bug
 ↓
Root cause
 ↓
Repeated pattern?
 ↓
repeated bugs.md
 ↓
Architecture/guideline improvement
```

The objective is to eliminate classes of defects rather than repeatedly patch symptoms.

---

# 99. Agent Testing Rules

An implementation agent must:

1. Read relevant architecture documents before coding.
2. Search the repository before assuming test structure.
3. Reuse existing test utilities.
4. Add tests with new behavior.
5. Run focused tests first.
6. Run broader tests after local validation.
7. Inspect failures before changing implementation.
8. Never delete a failing test merely to make CI pass.
9. Never weaken assertions without documented reason.
10. Test security boundaries explicitly.
11. Test failure paths.
12. Test concurrency where relevant.
13. Test migrations when schema changes.
14. Test API contracts when endpoints change.
15. Test Flutter offline/error states where relevant.
16. Test AI outputs as untrusted.
17. Test scheduler invariants.
18. Test synchronization idempotency.
19. Inspect the final diff.
20. Update context.md after the module gate.
21. Record recurring failures.
22. Commit/push the feature branch only after required gates pass.

---

# 100. Quality Gate Matrix

| Gate | Required Evidence |
|---|---|
| Requirement | Requirement understood |
| Design | Architecture aligned |
| Implementation | Smallest correct code |
| Unit | Relevant unit tests pass |
| Integration | Module boundaries pass |
| Security | Security checks pass |
| Performance | Relevant performance validated |
| E2E | Critical flows pass |
| Consistency | No architectural contradictions |
| Documentation | Context updated |
| Git | Feature branch committed/pushed |
| Test branch | Full integration passes |
| Dev branch | Staging/manual validation |
| Main | Production-ready artifact |

---

# 101. Frozen Architectural Invariants

The following rules are mandatory unless this document is intentionally revised.

1. Compilation is not proof of correctness.
2. Passing unit tests is not proof of system correctness.
3. Testing must exist at multiple architectural layers.
4. Every significant requirement must be traceable to validation evidence.
5. Business rules receive dedicated tests.
6. Security boundaries receive dedicated tests.
7. Critical workflows receive integration/E2E tests.
8. Tests must verify behavior, not implementation details unnecessarily.
9. Unit tests should remain deterministic.
10. Tests must not depend on execution order.
11. Tests must not depend on production data.
12. Test environments must remain isolated from production.
13. Production secrets must never be committed to tests.
14. Repository tests must verify ownership and query correctness.
15. Service tests must verify orchestration.
16. API tests must verify authentication and authorization.
17. RLS must have explicit isolation tests.
18. IDOR/BOLA must be explicitly tested.
19. Input validation must be tested with malicious and malformed inputs.
20. File upload security must be tested.
21. SSRF defenses must be tested.
22. OAuth lifecycle must be tested.
23. Webhook authenticity and idempotency must be tested.
24. AI outputs must be treated as untrusted.
25. AI structured outputs must be validated.
26. AI regression datasets must be maintained for critical capabilities.
27. Scheduler hard constraints must have invariant tests.
28. Scheduler deterministic behavior must be tested where required.
29. Dynamic rescheduling must preserve remaining effort.
30. Dynamic rescheduling must preserve hard constraints.
31. Offline mutations must be idempotent.
32. Offline synchronization must prevent stale overwrites.
33. Conflict handling must be domain-aware.
34. Notification delivery must tolerate duplicate jobs.
35. Analytics formulas must have explicit tests.
36. Personalization must require sufficient evidence.
37. External providers must be tested through adapters/contracts.
38. Provider failures must be simulated.
39. Background jobs must be tested for retry/recovery.
40. Worker crashes must have recovery tests.
41. Queue backpressure must be tested where applicable.
42. Database migrations must be validated.
43. Concurrency must be tested for shared mutable state.
44. Race-prone workflows require targeted tests.
45. Performance must be measured, not assumed.
46. p50/p95/p99 should be used for meaningful latency measurements.
47. N+1 query behavior must be detected.
48. Unbounded queries must be prohibited.
49. Performance regressions require investigation.
50. Reliability failures must not corrupt authoritative state.
51. Core functionality must degrade gracefully when external providers fail.
52. Production bugs require regression tests.
53. Repeated bug classes require architectural review.
54. Flaky tests must be investigated, not permanently ignored.
55. Skipped tests require explicit justification.
56. CI must block unsafe protected-branch changes.
57. Staging validation must occur before production.
58. Release smoke tests must verify critical paths.
59. Rollback procedures must account for database compatibility.
60. Test results must be truthful; never claim an unexecuted test passed.
61. Agents must inspect existing tests before adding new infrastructure.
62. Agents must not delete tests merely to pass CI.
63. Agents must inspect the final diff.
64. Architecture changes require corresponding test updates.
65. Quality gates are part of implementation, not post-production cleanup.

---

# 102. Definition of Done

A feature is production-ready only when:

- requirements are understood,
- architecture is aligned,
- implementation is complete,
- unit tests pass,
- domain tests pass,
- repository tests pass,
- service tests pass,
- API tests pass,
- relevant Flutter tests pass,
- integration tests pass,
- security tests pass,
- relevant performance checks pass,
- failure scenarios are validated,
- critical E2E flows pass,
- migrations are validated where applicable,
- observability is verified,
- staging deployment succeeds,
- manual validation succeeds,
- no known critical regression remains,
- `context.md` is updated,
- recurring bugs are recorded where applicable,
- feature branch is committed and pushed,
- feature merges to `test`,
- integration gates pass,
- feature reaches `dev`,
- staging validation passes,
- feature merges to `main`,
- production deployment succeeds,
- post-deployment smoke tests pass,
- monitoring confirms healthy behavior.

---

# 103. Final Quality Principle

The testing architecture follows:

```text
REQUIREMENT
    ↓
DESIGN
    ↓
IMPLEMENT
    ↓
UNIT
    ↓
INTEGRATION
    ↓
SECURITY
    ↓
PERFORMANCE
    ↓
E2E
    ↓
STAGING
    ↓
MANUAL VALIDATION
    ↓
PRODUCTION
    ↓
MONITOR
    ↓
LEARN
    ↓
REGRESSION TEST
```

The fundamental principle is:

```text
TEST THE BUSINESS RULE
TEST THE SECURITY BOUNDARY
TEST THE FAILURE
TEST THE INTEGRATION
TEST THE USER JOURNEY
TEST THE PERFORMANCE
TEST THE RECOVERY
```

Therefore:

> **A feature is not finished when its code works in isolation; it is finished when its behavior, security, integration, performance, failure handling, and production readiness have been validated with evidence.**
