# CODE_GUIDELINES.md

# Adaptive Personal Planning System — Engineering & Coding Guidelines

**Status:** Engineering source of truth  
**Applies to:** Frontend, Backend, Database, Testing, Requirements, Git, CI/CD, Deployment, Security, Performance, Documentation  
**Primary stack:** Flutter/Dart + FastAPI/Python + PostgreSQL/Supabase  
**Repository model:** `feature/* → test → dev → main`

---

# 1. Purpose

This document defines how the Adaptive Personal Planning System must be analyzed, designed, coded, tested, reviewed, integrated, deployed, and maintained.

It is written for both human developers and coding agents.

The central objective is:

> Build the smallest correct, secure, maintainable, testable, production-ready implementation that satisfies the requirement without unnecessary code, unnecessary abstractions, unnecessary dependencies, or unnecessary infrastructure.

This document exists specifically to prevent common AI-assisted development failures such as:

- writing 500 lines for a 50-line problem
- duplicating existing logic
- creating unnecessary abstractions
- introducing libraries without need
- ignoring existing architecture
- patching symptoms instead of fixing root causes
- implementing features without tests
- testing only the happy path
- leaking secrets
- trusting client input
- introducing N+1 database queries
- creating oversized API responses
- adding Redis/Kafka/microservices without measurable need
- mixing frontend, backend, and business logic
- breaking existing modules while implementing new ones
- leaving debug code or temporary workarounds
- changing APIs without considering existing consumers
- merging code without integration testing

---

# 2. Source-of-Truth Hierarchy

Before changing code, the agent must understand the project documentation hierarchy.

```text
IDEA.md
   ↓
PLANNING.md
   ↓
ARCHITECTURE.md
   ↓
DATABASE_SCHEMA.md
   ↓
API_SPECIFICATION.md
   ↓
CODE_GUIDELINES.md
   ↓
context.md
   ↓
repeated bugs.md
   ↓
Actual source code
```

Interpretation:

- `IDEA.md` defines what the product is.
- `PLANNING.md` defines implementation order and workflow.
- `ARCHITECTURE.md` defines system boundaries.
- `DATABASE_SCHEMA.md` defines the data model.
- `API_SPECIFICATION.md` defines backend contracts.
- `CODE_GUIDELINES.md` defines implementation standards.
- `context.md` preserves recent implementation context.
- `repeated bugs.md` records recurring failures and permanent fixes.
- Existing code reveals the current implementation state.

If existing code conflicts with documentation, do not silently choose one.

Stop and determine whether:

1. the documentation is outdated,
2. the implementation is incorrect,
3. the architecture has intentionally changed.

Then update the relevant source of truth.

---

# 3. Core Engineering Philosophy

The project follows these principles:

```text
Correctness
   ↓
Security
   ↓
Maintainability
   ↓
Testability
   ↓
Performance
   ↓
Scalability
   ↓
Optimization
```

Optimization must never be used to justify incorrect or insecure behavior.

---

# 4. The Minimal Correct Solution Rule

The agent must always ask:

> What is the smallest clean implementation that completely satisfies the requirement?

If a feature can correctly be implemented in:

```text
50 lines
```

do not write:

```text
500 lines
```

just because additional abstractions are possible.

The objective is not minimum line count at all costs.

The objective is:

```text
minimum necessary complexity
+
clear readability
+
correct architecture
+
security
+
testability
```

---

# 5. Code Size Is a Signal, Not the Goal

Shorter code is not automatically better.

Bad:

```python
# compressed into one unreadable expression
```

Good:

```python
# small, explicit, readable functions
```

Avoid both extremes:

```text
over-engineering
```

and:

```text
clever under-engineering
```

Prefer simple code that another developer can understand quickly.

---

# 6. Before Writing Code

No feature implementation should begin immediately.

The agent must first:

```text
1. Read the requirement.
2. Identify the expected behavior.
3. Read relevant architecture documentation.
4. Inspect existing implementation.
5. Search for reusable existing logic.
6. Identify affected modules.
7. Identify data changes.
8. Identify API changes.
9. Identify security implications.
10. Identify testing requirements.
11. Identify integration risks.
12. Define the smallest implementation plan.
```

Then code.

---

# 7. Requirements Analysis

Every requirement must be converted into explicit behavior.

Example:

> "User should be able to reschedule a task."

This is insufficient as an implementation instruction.

Translate it into:

```text
Actor:
Authenticated user

Input:
Task ID
Optional preferred time/window

Preconditions:
Task belongs to user
Task is not completed
Requested time is valid

Business rules:
Fixed events cannot be violated
Availability must be respected
Dependencies must remain valid

Output:
Updated schedule block

Failure cases:
Task not found
Invalid time
Conflict
Unauthorized access
Impossible schedule

Tests:
Happy path
Unauthorized
Conflict
Boundary cases
Regression
```

---

# 8. Requirement Acceptance Criteria

Every non-trivial feature must have acceptance criteria.

Use:

```text
Given
When
Then
```

Example:

```text
Given the user has a task with 90 minutes remaining
When the user completes a 30-minute schedule block
Then remaining effort becomes 60 minutes
And progress is recorded
And future scheduling reflects the new remaining effort
```

Acceptance criteria must be testable.

Avoid vague requirements such as:

```text
"Make the UI better."
"Make the API fast."
"Make scheduling intelligent."
```

Convert them into observable behavior.

---

# 9. Requirements Traceability

For significant modules, maintain:

```text
Requirement
   ↓
Implementation
   ↓
Test Case
   ↓
Integration Test
   ↓
Acceptance Validation
```

A requirement without a validation method is incomplete.

---

# 10. Scope Control

Do not implement features that were not requested merely because they seem useful.

If implementation reveals a necessary architectural change:

```text
identify
→ document
→ assess
→ approve
→ implement
```

Do not silently expand scope.

---

# 11. Change Impact Analysis

Before modifying an existing component, identify:

```text
Who calls it?
What data does it modify?
Which API depends on it?
Which UI depends on it?
Which tests cover it?
Which integrations depend on it?
Does scheduler behavior depend on it?
Does the database schema depend on it?
```

Only then modify it.

---

# 12. Existing Code First

Before creating a new helper/service/component:

```text
Search repository
→ find similar implementation
→ determine whether it can be reused
→ reuse or refactor
```

Never create duplicate logic because the existing implementation was not inspected.

---

# 13. No Duplicate Business Logic

Business logic must have one authoritative implementation.

Bad:

```text
Flutter calculates task remaining time
Backend calculates task remaining time
Worker calculates task remaining time
```

Good:

```text
Backend/domain service owns remaining-time calculation.
```

Clients may display derived values but should not become competing authorities.

---

# 14. Architecture Boundaries

The system must preserve:

```text
Frontend
   ↓
API
   ↓
Service/Domain
   ↓
Repository
   ↓
Database
```

External integrations remain behind adapters/services.

AI remains an assistant/proposal layer.

Scheduler remains an explicit deterministic domain subsystem.

---

# 15. Frontend Engineering Guidelines

## 15.1 Frontend Responsibility

Flutter is responsible for:

- UI
- navigation
- user interaction
- local presentation state
- local cache where defined
- optimistic UX only where safe
- API consumption
- validation for immediate user feedback

Flutter is not the authority for:

- ownership
- permissions
- scheduling rules
- task remaining effort
- security decisions
- database integrity
- critical business rules

---

# 16. Flutter Project Organization

Use feature-oriented organization.

Recommended:

```text
mobile/
└── lib/
    ├── core/
    │   ├── config/
    │   ├── networking/
    │   ├── errors/
    │   ├── storage/
    │   ├── routing/
    │   ├── theme/
    │   └── utilities/
    │
    ├── features/
    │   ├── auth/
    │   ├── profile/
    │   ├── goals/
    │   ├── roadmaps/
    │   ├── tasks/
    │   ├── schedule/
    │   ├── calendar/
    │   ├── progress/
    │   ├── notifications/
    │   ├── ai/
    │   └── integrations/
    │
    └── shared/
        ├── widgets/
        ├── models/
        └── constants/
```

Avoid a giant:

```text
widgets/
services/
screens/
```

directory containing hundreds of unrelated files.

---

# 17. Flutter UI Components

Components should be:

```text
small
focused
reusable when genuinely shared
easy to test
```

Do not create:

```text
UniversalMegaWidget
```

that handles unrelated screens and dozens of optional parameters.

---

# 18. Flutter Screen Rule

A screen should coordinate presentation.

Avoid putting:

```text
HTTP calls
SQL logic
scheduler algorithms
large transformation algorithms
```

directly inside widget build methods.

---

# 19. Flutter State Management

Use the project's selected state-management approach consistently.

Do not introduce a second state-management library for one screen without a strong reason.

State should be separated into:

```text
UI state
server state
local/cache state
```

Do not duplicate server state unnecessarily.

---

# 20. Flutter Build Method Rule

`build()` must remain lightweight.

Do not perform:

```text
network calls
database writes
heavy calculations
file processing
```

inside `build()`.

---

# 21. Flutter Async State

Every network-driven UI should account for:

```text
loading
success
empty
error
retry
```

Where appropriate:

```text
offline
partial data
refreshing
```

Do not assume the API always succeeds.

---

# 22. Flutter API Layer

Create a centralized HTTP client.

It should handle:

```text
base URL
authentication headers
request IDs
timeouts
serialization
error mapping
retry policy where appropriate
```

Do not duplicate raw HTTP configuration across screens.

---

# 23. Flutter Models

Separate:

```text
API DTO
domain model
UI model
```

only where the distinction is useful.

Do not create three copies of every model without a reason.

For simple resources, one well-defined model may be sufficient.

---

# 24. Flutter Error Handling

Never display raw backend errors such as:

```text
SQLAlchemy exception
PostgreSQL error
stack trace
```

Map API error codes to user-friendly messages.

Example:

```text
SCHEDULE_CONFLICT
→
"This time overlaps with a fixed event."
```

---

# 25. Flutter Security

Never place in the app:

```text
Supabase service-role key
LLM provider secret
Google client secret
GitHub client secret
database password
private signing secret
```

Anything shipped inside the application package must be considered potentially discoverable.

---

# 26. Flutter Performance

Avoid:

```text
unnecessary rebuilds
huge widget trees
large images without optimization
unbounded lists
repeated API calls
duplicate serialization
```

Use:

```text
ListView.builder
lazy loading
pagination
image sizing
memoization only where useful
```

Optimize based on actual bottlenecks.

---

# 27. Flutter Navigation

Navigation rules should be centralized.

Do not scatter route strings throughout the application.

Handle:

```text
authentication state
deep links
protected routes
unknown routes
```

consistently.

---

# 28. Flutter Offline Behavior

Offline support must be intentional.

Define:

```text
what can be viewed offline
what can be edited offline
what requires server confirmation
how conflicts are resolved
```

Never silently pretend a server write succeeded when it did not.

---

# 29. Flutter Accessibility

Where applicable:

```text
semantic labels
sufficient touch target sizes
keyboard/focus support
text scaling
contrast
meaningful error messages
```

Accessibility must not be added as an afterthought.

---

# 30. Frontend Testing

Test:

```text
widgets
state transitions
API parsing
navigation
error states
empty states
important user flows
```

Critical user journeys require integration/E2E testing.

---

# 31. Backend Engineering Guidelines

## 31.1 FastAPI Layering

Use:

```text
Router
 ↓
Dependency/Auth
 ↓
Schema Validation
 ↓
Service
 ↓
Repository
 ↓
Database
```

---

# 32. FastAPI Router Rule

Routers should be thin.

A router should primarily:

```text
receive request
validate dependencies
call service
return response
```

Avoid 100+ line route functions.

---

# 33. Service Layer

Services own:

```text
business rules
authorization checks
transactions
domain coordination
integration orchestration
```

A service should not know Flutter-specific details.

---

# 34. Repository Layer

Repositories own:

```text
database queries
persistence
query construction
pagination
```

Repositories should not decide product behavior.

---

# 35. Pydantic Schemas

Separate models when responsibilities differ:

```text
Create
Update
Read
Internal
```

Do not allow clients to submit server-owned fields.

---

# 36. Backend Validation

Validation occurs at multiple levels:

```text
Pydantic
   ↓
Service/business rules
   ↓
Database constraints
```

Never rely on only one layer.

---

# 37. Authentication

Authentication must come from the configured identity provider.

Never implement:

```text
custom password storage
custom JWT generation
```

when Supabase Auth is the selected authentication system.

---

# 38. Authorization

Every resource operation must verify:

```text
authenticated user
+
resource ownership
+
operation permission
```

Never trust:

```text
request.user_id
body.user_id
query.user_id
```

for normal user operations.

---

# 39. IDOR/BOLA Prevention

Every query involving a user-owned resource must be tenant-scoped.

Bad:

```python
task = repository.get(task_id)
```

Safe conceptual behavior:

```python
task = repository.get_for_user(task_id, current_user.id)
```

The same rule applies to:

```text
goals
roadmaps
roadmap items
resources
tasks
dependencies
calendar events
schedule blocks
progress
notifications
integrations
AI interactions
uploaded files
```

---

# 40. SQL Injection Prevention

Never:

```python
f"SELECT ... WHERE title = '{user_input}'"
```

Use:

```text
SQLAlchemy parameters
```

or safely parameterized SQL.

---

# 41. Query Optimization

Before writing a query, ask:

```text
How many rows can this return?
Which indexes support it?
Does it need joins?
Can the response be paginated?
Can it cause N+1?
Does it need a transaction?
```

---

# 42. N+1 Prevention

Bad:

```text
get 100 tasks
→ query goal for every task
→ query roadmap for every task
```

Prefer:

```text
one optimized query
or
bounded eager loading
or
batched query
```

Do not blindly eager-load every relationship either.

Load only what the endpoint needs.

---

# 43. Database Query Projection

Do not select every column when only a few are needed.

Example:

```text
dashboard summary
```

should not retrieve:

```text
full AI metadata
large descriptions
unused integration metadata
```

---

# 44. Pagination

Every potentially large collection must be paginated.

Examples:

```text
tasks
activity
progress
notifications
audit logs
resources
```

Never return millions of rows.

---

# 45. Transactions

Transactions should be:

```text
short
atomic
purposeful
```

Never keep a database transaction open while waiting for:

```text
LLM
Google
GitHub
Notion
YouTube
HTTP request
file processing
```

---

# 46. External API Calls

Every external call must define:

```text
timeout
retry behavior
failure mapping
rate limit behavior
authentication
```

Never wait indefinitely.

---

# 47. Retry Rule

Retry only when failure is plausibly transient.

Do not retry:

```text
invalid credentials
invalid request
authorization denied
schema errors
```

Use bounded exponential backoff for transient failures.

---

# 48. Background Processing

Move expensive work out of normal HTTP requests when it exceeds acceptable request latency.

Examples:

```text
vision extraction
large PDF processing
long AI workflows
large synchronization jobs
bulk analytics
```

Return:

```text
202 Accepted
```

with job status when appropriate.

---

# 49. AI Backend Rule

AI output is untrusted input.

Always:

```text
AI output
→ schema validation
→ business validation
→ authorization/ownership validation
→ persistence only after validation
```

AI cannot directly bypass domain rules.

---

# 50. Scheduler Rule

The scheduler is deterministic domain logic.

Do not make the LLM responsible for:

```text
hard constraint enforcement
database writes
fixed event protection
dependency validation
```

AI can suggest.

The scheduler decides.

---

# 51. File Upload Security

Every uploaded file must pass:

```text
size validation
MIME validation
extension validation
content validation
safe generated filename
private storage
processing limits
```

Never execute uploaded content.

---

# 52. SSRF Prevention

If backend fetches a URL supplied by a user:

```text
validate protocol
resolve safely
block private/internal destinations
limit redirects
set timeout
limit response size
```

Never implement an unrestricted URL fetch endpoint.

---

# 53. Secrets

Secrets belong in:

```text
environment variables
deployment secret manager
```

Never:

```text
Git
source code
README
tests
logs
Flutter bundle
API responses
```

---

# 54. Error Handling

Use centralized exception handling.

Do not expose:

```text
stack traces
SQL statements
filesystem paths
provider credentials
internal implementation details
```

Errors should have stable machine-readable codes.

---

# 55. API Response Size

Return only required data.

Avoid giant nested responses.

Prefer:

```text
resource summary
+
dedicated detail endpoints
```

---

# 56. Backend Code Style

Prefer:

```text
typed functions
small functions
explicit dependencies
clear names
single responsibility
```

Avoid:

```text
magic behavior
hidden global state
giant utility files
```

---

# 57. Python Typing

Use type hints for:

```text
function parameters
return values
important variables
service interfaces
repository interfaces
```

Use static analysis where practical.

---

# 58. Python Exception Handling

Never write:

```python
except Exception:
    pass
```

This hides failures.

Instead:

```text
catch expected exception
→ log safely
→ map to known behavior
```

Unexpected exceptions should reach centralized error handling.

---

# 59. Logging

Log:

```text
request ID
route
status
duration
safe error code
important state transitions
```

Never log:

```text
access tokens
refresh tokens
API keys
passwords
private secrets
```

Avoid logging full user prompts or uploaded documents unless explicitly justified.

---

# 60. Database Engineering Guidelines

## 60.1 Schema First

Database changes must follow:

```text
Requirement
→ schema design
→ migration
→ constraints
→ indexes
→ application model
→ repository
→ service
→ API
→ tests
```

Do not modify production tables manually without a migration strategy.

---

# 61. Database Constraints

Use database constraints for invariants such as:

```text
NOT NULL
UNIQUE
CHECK
FOREIGN KEY
```

Application validation improves UX, but database constraints protect integrity.

---

# 62. Foreign Keys

Use explicit foreign keys.

Choose deletion behavior intentionally:

```text
CASCADE
RESTRICT
SET NULL
```

Do not use cascading deletion merely because it is convenient.

---

# 63. Indexes

Create indexes based on real access patterns.

Common patterns:

```text
user_id
(user_id, status)
(user_id, deadline)
(user_id, start_at)
(user_id, created_at)
```

Do not index every column.

Every index adds:

```text
storage
write cost
maintenance
```

---

# 64. Composite Indexes

Column order must reflect query patterns.

Example:

```text
WHERE user_id = ?
AND status = ?
ORDER BY deadline
```

may justify an index aligned to that access pattern.

Do not create indexes blindly.

---

# 65. Database JSONB

Use JSONB for genuinely flexible metadata.

Do not use JSONB as an excuse to avoid designing relational columns for frequently queried core fields.

Bad:

```text
all task data in metadata JSON
```

Good:

```text
task.title
task.status
task.deadline
task.priority
metadata → uncommon extension data
```

---

# 66. Database Migration Rule

Every schema change must include:

```text
migration
+
rollback/recovery consideration
+
application compatibility consideration
+
test
```

Never manually change production schema and leave the repository unaware.

---

# 67. Database Concurrency

For concurrent updates:

```text
transaction
+
appropriate locking/versioning
+
conditional update
```

Do not assume requests execute sequentially.

---

# 68. Data Integrity

Never trust client-calculated:

```text
remaining_minutes
completion_rate
weekly_completed_minutes
ownership
```

Server/database logic should derive authoritative values.

---

# 69. Frontend-Backend Contract

Whenever an API changes:

```text
API schema
→ backend tests
→ frontend client model
→ frontend behavior
→ integration tests
```

must be considered together.

---

# 70. Git Guidelines

## 70.1 Branch Model

```text
feature/*
     ↓
   test
     ↓
    dev
     ↓
   main
```

---

# 71. Main Branch

`main` is production.

Rules:

```text
No direct commits.
No experimental code.
No untested code.
No incomplete features.
```

---

# 72. Test Branch

`test` is the integration branch.

Purpose:

```text
merge feature components
run integration tests
run regression tests
run security tests
run system tests
```

---

# 73. Dev Branch

`dev` is the staging/manual inspection branch.

Akif manually validates:

```text
UI consistency
full user flows
realistic scenarios
integration behavior
edge cases
deployment-like environment
```

---

# 74. Feature Branches

Every feature or meaningful fix gets:

```text
feature/<short-name>
```

Examples:

```text
feature/task-api
feature/schedule-generator
feature/login-ui
feature/google-calendar-sync
fix/task-dependency-cycle
```

---

# 75. Commit Quality

Commits should be:

```text
small
focused
descriptive
buildable where practical
```

Examples:

```text
feat(tasks): add task creation API
fix(schedule): prevent fixed-event overlap
test(tasks): add ownership tests
refactor(api): centralize error handling
docs(api): update schedule contract
```

---

# 76. No Junk Commits

Avoid commits such as:

```text
changes
final
final2
new
test123
fix again
AI generated
```

Commit messages should explain intent.

---

# 77. Pull Request Requirements

Every PR should state:

```text
Purpose
Changes
Affected modules
Database changes
API changes
Security considerations
Tests
Performance considerations
Known limitations
Screenshots if UI
Migration details if applicable
```

---

# 78. Pre-Merge Workflow

Before feature → test:

```text
Read relevant docs
→ inspect changed files
→ run formatter
→ run linter/static checks
→ run unit tests
→ run feature tests
→ run security checks
→ review diff
→ inspect secrets
→ update context.md
→ update repeated bugs.md if needed
→ commit
→ push
→ PR
```

---

# 79. Test Branch Workflow

After merge into `test`:

```text
unit tests
+
integration tests
+
component tests
+
API contract tests
+
database tests
+
security tests
+
regression tests
+
E2E tests
```

Only after passing:

```text
test → dev
```

---

# 80. Dev Validation

On `dev`, perform realistic manual validation:

```text
login
goal creation
roadmap creation
task creation
schedule generation
calendar conflict
task completion
partial completion
missed session
dynamic rescheduling
notifications
offline behavior
AI flow
integration flow
```

---

# 81. Main Merge

Only after `dev` validation:

```text
dev → main
```

Then:

```text
deploy
→ smoke test
→ monitor
```

---

# 82. CI/CD Guidelines

CI should automatically perform appropriate checks such as:

```text
format
lint
type checks
unit tests
backend tests
frontend tests
API contract tests
security scans
dependency checks
build validation
```

Do not make CI unnecessarily slow by running expensive jobs at every tiny stage if they are better suited to integration/release stages.

---

# 83. Deployment Configuration

Deployment files must be:

```text
minimal
explicit
documented
environment-aware
secret-safe
```

Do not commit secrets into:

```text
Dockerfile
docker-compose.yml
vercel.json
railway configuration
render configuration
GitHub Actions YAML
```

Use environment variables/secrets.

---

# 84. Docker Guidelines

Docker images should:

```text
use appropriate base images
install only required dependencies
avoid development-only packages in production
run as non-root where practical
use health checks where useful
keep layers efficient
```

Do not put application secrets inside the image.

---

# 85. Dockerfile Rule

Prefer:

```text
multi-stage build where useful
```

and:

```text
small production image
```

Do not optimize image size so aggressively that maintainability or security suffers.

---

# 86. Docker Compose

Local Compose files should be for development/testing.

Do not assume:

```text
localhost
local volumes
development secrets
```

are valid in production.

---

# 87. Vercel Configuration

If Vercel is used for the frontend:

```text
Vercel handles Flutter web or supporting web assets only where applicable.
```

Do not place backend secrets in frontend environment variables.

Any variable exposed to client-side code must be treated as public.

---

# 88. FastAPI Deployment

Production FastAPI must:

```text
run behind HTTPS
use production server configuration
use bounded workers
use environment configuration
expose health/readiness endpoints
emit structured logs
```

Worker count must be based on deployment resources.

Do not blindly set:

```text
100 workers
```

because it appears scalable.

---

# 89. Database Pool and Deployment

If:

```text
5 FastAPI instances
```

each has:

```text
20 DB connections
```

the potential database connection demand can become:

```text
100 connections
```

Therefore pool configuration must account for total deployment scale.

---

# 90. Environment Separation

Maintain:

```text
development
staging
production
```

with separate:

```text
credentials
database configuration
API keys
OAuth redirect URLs
storage buckets where appropriate
```

Never use production secrets locally.

---

# 91. Deployment Migration Safety

Production deployment involving database changes:

```text
backup/recovery consideration
→ migration
→ compatible application version
→ validation
```

Avoid migrations that make the previous application version immediately incompatible unless deployment strategy explicitly supports it.

---

# 92. Health Checks

Deployment health checks should use:

```text
/health
```

for liveness and:

```text
/ready
```

for readiness where supported.

Health checks must be:

```text
cheap
safe
non-destructive
```

---

# 93. Supabase Operational Rule

Supabase is managed infrastructure.

The application should not attempt to maintain artificial activity through:

```text
fake rows
fake users
fake tasks
fake events
```

If periodic activity is required operationally:

```text
external scheduler
→ safe health/readiness endpoint
```

Keep operational behavior separate from product data.

---

# 94. Testing Philosophy

Testing is not:

```text
"run a few tests after coding."
```

Testing is part of implementation.

The workflow is:

```text
Requirement
→ Acceptance Criteria
→ Test Cases
→ Implementation
→ Test Execution
→ Integration
→ Regression
→ Production Validation
```

---

# 95. Test Case Structure

Every important test should define:

```text
ID
Requirement
Preconditions
Input
Steps
Expected result
Actual result
Status
```

Example:

```text
TC-TASK-001

Requirement:
Create task

Precondition:
Authenticated user exists

Input:
Valid task payload

Expected:
201 Created
Task stored
Owner = authenticated user
```

---

# 96. Test Categories

Use:

```text
Unit
Integration
Component
API contract
Database
Security
Regression
E2E
Performance
Load
```

Not every tiny change requires every category locally, but release validation must cover appropriate levels.

---

# 97. Unit Tests

Test pure logic:

```text
scheduler scoring
date calculations
validation helpers
serialization
state transitions
```

Unit tests should be fast and deterministic.

---

# 98. Service Tests

Test:

```text
business rules
ownership
transactions
domain behavior
```

Use controlled dependencies.

---

# 99. Repository Tests

Test:

```text
queries
filters
pagination
constraints
relationships
```

Use a real test database where database behavior matters.

Do not mock away the very thing being tested.

---

# 100. API Tests

Test:

```text
status code
response body
schema
authorization
validation
error behavior
```

---

# 101. Security Tests

Every major protected resource requires:

```text
no token
invalid token
expired token
correct user
wrong user
malformed ID
malicious input
```

---

# 102. IDOR Security Test

Example:

```text
User A creates Task A.
User B attempts:
GET Task A
PATCH Task A
DELETE Task A
POST Task A/complete
```

Every unauthorized operation must fail safely.

---

# 103. Input Security Tests

Test:

```text
oversized strings
oversized arrays
invalid UUIDs
invalid enum values
malformed JSON
unexpected fields
dangerous URLs
malicious filenames
```

---

# 104. SQL Injection Tests

Where user input reaches database queries, test malicious strings such as:

```text
'
"
' OR '1'='1
```

The application must treat them as data, not SQL.

---

# 105. XSS Tests

For user-generated text displayed in web surfaces:

```text
<script>...</script>
```

must remain data and never become executable content.

Flutter rendering and any web dashboard must use appropriate output handling.

---

# 106. SSRF Tests

If URL fetching exists, test attempts to access:

```text
localhost
127.0.0.1
private network ranges
cloud metadata endpoints
internal hostnames
```

Requests must be blocked according to the SSRF policy.

---

# 107. File Security Tests

Test:

```text
wrong extension
wrong MIME
oversized file
malicious filename
corrupt file
unexpected file content
```

---

# 108. AI Security Tests

Test:

```text
prompt injection
malicious instructions
invalid structured output
missing fields
extra fields
unexpected tool instructions
oversized input
```

AI output must never bypass validation.

---

# 109. Scheduler Test Matrix

At minimum:

```text
fixed events
availability
deadlines
priority
dependencies
task splitting
hard constraints
soft constraints
empty availability
overloaded workload
impossible deadline
timezone
midnight crossing
repeated generation
locked blocks
manual blocks
partial completion
missed sessions
determinism
concurrent generation
```

---

# 110. Regression Testing

Every production bug should result in:

```text
root cause
+
fix
+
regression test
```

Do not close a bug merely because the visible symptom disappeared.

---

# 111. Repeated Bugs

If the same class of bug appears more than once:

```text
document in repeated bugs.md
```

Record:

```text
Problem
Root cause
Why it repeated
Correct permanent solution
Files/modules affected
Regression test
```

The goal is to remove the entire bug pattern.

---

# 112. Root-Cause Rule

Bad:

```text
Patch symptom
→ move on
```

Good:

```text
Observe failure
→ reproduce
→ isolate
→ identify root cause
→ fix underlying design
→ add regression test
→ document
```

---

# 113. Integration Testing

After features merge into `test`, verify interactions.

Example:

```text
Task API
+
Schedule API
+
Progress API
```

Test:

```text
task completion
→ progress update
→ remaining effort update
→ schedule recalculation
```

A feature is not considered complete if it works only in isolation.

---

# 114. Full System Testing

Test complete user journeys.

Example:

```text
User login
→ timetable
→ availability
→ goal
→ roadmap
→ task
→ schedule
→ execution
→ progress
→ reschedule
→ notification
```

---

# 115. Performance Testing

Measure before optimizing.

Capture:

```text
p50
p95
p99
throughput
DB queries
query duration
memory
CPU
external latency
```

---

# 116. Performance Anti-Patterns

Avoid:

```text
N+1 queries
unbounded queries
large JSON responses
repeated API calls
unnecessary polling
CPU-heavy work inside request handlers
long transactions
duplicate computation
```

---

# 117. Caching Rule

Do not add caching simply because:

```text
"production systems use Redis."
```

First:

```text
measure
→ identify bottleneck
→ optimize query/code
→ measure again
→ determine whether caching is necessary
```

---

# 118. Infrastructure Rule

Do not introduce:

```text
Redis
Kafka
microservices
event buses
complex orchestration
```

unless the actual workload requires them.

The initial architecture is intentionally:

```text
Flutter
+
FastAPI
+
PostgreSQL/Supabase
+
Supabase Storage
+
external APIs
```

---

# 119. Dependency Rule

Before adding a package, ask:

```text
Can the standard library do this?
Can existing project code do this?
Is the package actively maintained?
Does it solve a real problem?
Does it introduce security risk?
Does it increase bundle/image size?
Does it create licensing concerns?
```

Do not add packages for trivial functionality.

---

# 120. Dependency Hygiene

Regularly inspect:

```text
outdated dependencies
known vulnerabilities
unused dependencies
duplicate libraries
transitive dependency risk
```

Remove unused packages.

---

# 121. Code Duplication

Before adding code:

```text
search repository
```

If logic already exists:

```text
reuse
or
refactor
```

Do not copy/paste and slightly modify.

---

# 122. Utility Functions

Utilities should be:

```text
small
generic enough
well-defined
well-tested
```

Do not create a giant:

```text
utils.py
```

containing unrelated functions.

---

# 123. Naming

Names should communicate intent.

Good:

```text
calculate_remaining_effort()
validate_schedule_window()
get_user_task()
```

Bad:

```text
process()
handle()
doThing()
helper()
```

unless context makes meaning obvious.

---

# 124. Comments

Comments should explain:

```text
why
```

not merely:

```text
what
```

Bad:

```python
# increment i
i += 1
```

Good:

```python
# Preserve the previous ordering because schedule blocks are displayed chronologically.
```

Avoid comments that become stale.

---

# 125. TODO Policy

Do not leave vague TODOs.

Bad:

```text
TODO: fix later
```

Good:

```text
TODO(#123): replace temporary provider fallback after OAuth migration.
```

Before production release, unresolved TODOs must be reviewed.

---

# 126. Debug Code

Never merge:

```text
print()
debug logs
temporary bypasses
test credentials
hard-coded IDs
mock responses
```

unless explicitly required and properly isolated.

---

# 127. Feature Flags

Feature flags may be used when rollout requires them.

Do not create flags for every tiny change.

Every flag must have:

```text
owner
purpose
default
removal plan
```

---

# 128. Configuration

Configuration belongs in:

```text
environment
typed settings
```

Avoid scattered:

```python
if production:
```

throughout the application.

---

# 129. Time and Timezones

Always define timezone behavior.

Store timestamps consistently.

Convert for display at the client/user boundary.

Scheduler logic must explicitly account for:

```text
user timezone
DST where applicable
midnight
date boundaries
```

Never assume:

```text
server timezone == user timezone
```

---

# 130. IDs

Use the database-defined identifier strategy consistently.

Do not mix:

```text
integer IDs
UUIDs
random strings
```

without an architectural reason.

Never expose sequential IDs where they create unnecessary enumeration risk.

---

# 131. API Contract Changes

When changing an API:

```text
identify consumers
→ update schema
→ update tests
→ update frontend
→ update documentation
→ test compatibility
```

Never silently rename a field.

---

# 132. Backward Compatibility

Prefer additive changes:

```text
new optional field
```

over destructive changes.

For breaking changes:

```text
version
```

or execute a coordinated migration.

---

# 133. Production Readiness Gate

A module is not production-ready until:

```text
✓ Requirement understood
✓ Acceptance criteria defined
✓ Architecture respected
✓ Database changes reviewed
✓ API contract reviewed
✓ Frontend behavior reviewed
✓ Unit tests
✓ Integration tests
✓ Security tests
✓ Regression tests
✓ Error states
✓ Loading states
✓ Empty states
✓ Performance reviewed
✓ Secrets reviewed
✓ Dependencies reviewed
✓ Logs reviewed
✓ Deployment reviewed
✓ Documentation updated
✓ context.md updated
✓ repeated bugs.md reviewed
✓ No debug code
✓ No unnecessary code
✓ No duplicate logic
✓ No known critical vulnerability
```

---

# 134. Module Quality Gate

Every module's third-last implementation step must be:

```text
Detailed Testing
+
Integration
+
Security/Vulnerability Checks
+
Performance/Optimization
+
Production Readiness
```

This is mandatory.

---

# 135. Module Consistency Gate

Every module's second-last implementation step must be:

```text
Full Consistency Review
```

Review:

```text
architecture
database
API
frontend
security
environment
imports
dependencies
error handling
logging
tests
documentation
```

Check:

```text
No exposed secrets
No regressions
No duplicated logic
No dead code
No unnecessary abstractions
No conflicting contracts
No temporary workaround left behind
```

---

# 136. Module Context/Git Gate

Every module's final implementation step must be:

```text
Update context.md
Review repeated bugs.md
Commit
Push feature branch
Create PR
Merge feature → test
```

---

# 137. Context.md Rule

Before merging a feature branch to `test`, add approximately 3–4 lines:

```text
## [DATE] — [FEATURE]

Changed: ...
Issue / Root Cause: ...
Resolution: ...
Affected: ...
```

This is the project's centralized implementation memory.

---

# 138. Agent Context Recovery

When context is limited or a new coding agent is used:

```text
Read IDEA.md
Read PLANNING.md
Read ARCHITECTURE.md
Read DATABASE_SCHEMA.md
Read API_SPECIFICATION.md
Read CODE_GUIDELINES.md
Read context.md
Read repeated bugs.md
Inspect current branch
Inspect current tests
```

Do not start coding from memory.

---

# 139. Repeated Bug Recovery

Before modifying a file that has previously caused regressions:

```text
search repeated bugs.md
```

If the same bug pattern exists:

```text
understand permanent fix
```

Do not apply another temporary patch.

---

# 140. AI Coding Agent Operating Rules

The agent must not assume:

```text
"this probably exists"
"this API probably works"
"this package is installed"
"this field probably exists"
"this endpoint probably returns..."
```

Verify by inspecting:

```text
source
schema
API contract
tests
configuration
```

---

# 141. Agent Search Before Create Rule

Before creating:

```text
file
class
function
endpoint
component
service
repository
database table
migration
utility
```

search the repository.

The agent must avoid creating duplicate implementations.

---

# 142. Agent Diff Review

Before finalizing a change, inspect the actual diff.

Check:

```text
changed files
added lines
removed lines
imports
dependencies
configuration
secrets
tests
```

Ask:

> Did this change modify anything unrelated to the requirement?

If yes, revert unrelated changes.

---

# 143. Agent Line-Count Warning

A large implementation is not automatically wrong.

But if a small requirement produces disproportionately large code, stop and investigate.

Example:

```text
Requirement:
Add a simple PATCH endpoint.

Expected:
schema + service + repository + router + tests.

Actual:
900 lines across 15 files.
```

This should trigger architectural review.

---

# 144. Complexity Review

For every significant implementation, ask:

```text
Can this be simpler?
Can an existing function be reused?
Can a dependency be avoided?
Can a class be removed?
Can the query be simpler?
Can the API response be smaller?
Can duplicated state be removed?
Can the number of files be reduced?
```

Simplify without sacrificing architecture.

---

# 145. Abstraction Review

Before introducing:

```text
factory
manager
registry
adapter
base class
generic repository
generic service
event bus
```

ask:

```text
Is there a real repeated use case?
Is the abstraction stable?
Does it reduce complexity?
Does it improve testability?
```

If not, do not add it.

---

# 146. Generic Repository Warning

Do not create a generic repository abstraction solely to make CRUD look uniform.

Repositories should expose meaningful domain queries.

Good:

```text
get_task_for_user()
get_tasks_due_before()
```

Less useful:

```text
generic_repository.execute_magic()
```

---

# 147. Service Class Warning

Do not create classes for every function.

Use a class/service when it provides:

```text
cohesive state/dependencies
meaningful interface
testable domain behavior
```

Simple pure functions should remain functions.

---

# 148. Frontend Abstraction Warning

Do not create:

```text
GenericScreen
GenericCard
GenericButtonBuilder
```

unless multiple real screens need the same behavior.

Reuse should emerge from real requirements.

---

# 149. API Endpoint Warning

Do not create an endpoint for every tiny UI action.

Prefer meaningful resources and commands.

Example:

```text
POST /tasks/{id}/complete
```

is meaningful.

Avoid:

```text
POST /tasks/{id}/set-status-completed-now
```

---

# 150. Database Warning

Do not create tables for transient UI state.

Database tables should represent durable domain state.

---

# 151. State Ownership

Every piece of important state must have one authority.

Example:

```text
Authentication
→ Supabase Auth

Persistent user data
→ PostgreSQL

Schedule
→ Scheduler + PostgreSQL

AI proposal
→ AI service until confirmed

UI selection
→ Flutter
```

Avoid multiple competing sources of truth.

---

# 152. API as Contract

The API is a contract, not an implementation detail.

Frontend should depend on:

```text
documented request/response behavior
```

not internal SQL or service implementation.

---

# 153. Security Review Checklist

For every feature:

```text
Authentication?
Authorization?
Tenant isolation?
IDOR?
Input validation?
SQL injection?
XSS?
SSRF?
CSRF if browser cookies?
File upload risk?
OAuth risk?
Secret exposure?
Sensitive logging?
Rate limiting?
DoS/resource exhaustion?
Dependency vulnerabilities?
```

---

# 154. Resource Exhaustion

Bound:

```text
request body
array length
pagination limit
file size
AI input
AI output
date ranges
schedule windows
background jobs
```

Unbounded work is a scalability/security risk.

---

# 155. Denial-of-Service Consideration

Every endpoint must have a reasonable maximum workload.

For expensive operations:

```text
rate limit
bounded input
timeout
background job
```

where appropriate.

---

# 156. Database DoS Prevention

Avoid queries that can scan huge tables from an unbounded endpoint.

Require:

```text
pagination
bounded date range
indexed filters
```

where appropriate.

---

# 157. Sensitive Data

Minimize storage and logging of:

```text
OAuth tokens
voice recordings
private documents
AI prompts
personal schedule data
```

Store only what the product needs.

---

# 158. Auditability

Important state changes should be traceable.

Examples:

```text
task completed
schedule regenerated
calendar sync
integration connected
AI proposal accepted
```

Audit data must not become a second source of truth.

---

# 159. Observability

Every production issue should be diagnosable using:

```text
request ID
structured logs
error code
database/application context
deployment version
```

without exposing private secrets.

---

# 160. Deployment Rollback

Every production release should have a rollback consideration.

For application rollback:

```text
previous deployable version
```

For database changes:

```text
backward-compatible migration strategy
```

Do not assume application rollback is safe after an irreversible schema change.

---

# 161. Release Checklist

Before `dev → main`:

```text
✓ All feature PRs integrated
✓ Unit tests pass
✓ Integration tests pass
✓ E2E tests pass
✓ Security checks pass
✓ Performance checks pass
✓ Database migrations tested
✓ Environment variables verified
✓ Secrets verified
✓ Production configuration verified
✓ Health endpoint verified
✓ Readiness verified
✓ Monitoring verified
✓ Manual dev validation complete
✓ context.md updated
✓ repeated bugs.md reviewed
✓ No debug code
✓ No accidental files
✓ No unnecessary dependencies
```

---

# 162. Post-Deployment Smoke Test

Immediately after deployment:

```text
GET /health
GET /ready
login
fetch profile
fetch dashboard
create/read/update/delete test-safe resource where appropriate
schedule read
```

Do not create destructive production test data unless the environment has an explicit smoke-test strategy.

---

# 163. Production Monitoring

After deployment, observe:

```text
5xx rate
4xx anomalies
latency
database errors
provider failures
AI failures
scheduler failures
resource usage
```

A successful deployment is not the end of validation.

---

# 164. Production Bug Workflow

```text
Detect
 ↓
Reproduce
 ↓
Contain
 ↓
Identify root cause
 ↓
Fix
 ↓
Regression test
 ↓
Review
 ↓
Deploy
 ↓
Monitor
 ↓
Document if recurring
```

---

# 165. Hotfix Rule

Hotfixes still require:

```text
security
testing
review
```

Do not bypass engineering discipline merely because the change is urgent.

---

# 166. Code Review Questions

Every reviewer/agent should ask:

### Correctness

```text
Does it actually satisfy the requirement?
```

### Security

```text
Can an unauthorized user access or modify data?
```

### Performance

```text
What happens at 10 users? 1,000 users? 100,000 users?
```

The goal is not to predict exact scale, but to identify obvious architectural bottlenecks.

### Maintainability

```text
Can another developer understand this?
```

### Simplicity

```text
Is there unnecessary code?
```

### Regression

```text
What existing behavior could this break?
```

---

# 167. Multi-User Scalability Rules

The system must remain correct when multiple users operate simultaneously.

Never assume:

```text
one user
one request
one scheduler run
```

Consider:

```text
concurrent task edits
concurrent schedule generation
calendar synchronization
simultaneous notifications
duplicate requests
```

---

# 168. Concurrency Test Examples

Test:

```text
Two requests complete the same task.
Two schedule generations start simultaneously.
Task deadline changes while schedule is generated.
Calendar sync overlaps with manual event edit.
```

Expected behavior must be defined and deterministic.

---

# 169. Race Condition Rule

If a state transition depends on current database state:

```text
read
+
validate
+
write
```

must be protected appropriately.

Do not rely solely on application timing.

---

# 170. Idempotency Rule

Operations likely to be retried must be safe.

Examples:

```text
schedule generation
external synchronization
notification creation
job submission
```

Repeated requests must not create unintended duplicates.

---

# 171. Frontend Request Retry

The frontend must not blindly retry every failed request.

Safe retry candidates are usually:

```text
GET
```

and explicitly idempotent operations.

Do not automatically retry arbitrary:

```text
POST
```

operations.

---

# 172. API Timeout Rule

The client must use bounded request timeouts.

The backend must also use bounded external dependency timeouts.

A timeout should become a controlled error, not an infinite spinner.

---

# 173. Loading UX Rule

Long-running operations must show:

```text
processing
```

rather than appearing frozen.

For background jobs:

```text
queued
processing
completed
failed
```

---

# 174. Empty State Rule

Every collection UI should define an empty state.

Example:

```text
No tasks yet.
Create your first task.
```

Do not show an empty blank screen.

---

# 175. Error State Rule

Every major screen must define:

```text
initial load failure
retry
partial failure where applicable
offline behavior
```

---

# 176. Mobile Performance Rule

Avoid sending the entire user's dataset to the phone.

Use:

```text
pagination
date windows
summaries
incremental synchronization
```

---

# 177. API Payload Rule

The best API is not the one with the most data.

It is the one that returns:

```text
exactly the data required
```

for the operation.

---

# 178. Database/API Alignment

Every endpoint should have an efficient database access path.

Before finalizing:

```text
endpoint
→ query
→ index
→ expected cardinality
```

should be understood.

---

# 179. No Premature Microservices

The initial system remains a modular monolith.

Use:

```text
modules
interfaces
services
repositories
```

inside one backend.

Extract services only after measured operational need.

---

# 180. No Premature Event Architecture

Do not introduce Kafka/event streaming merely because the system contains events.

A normal transactional database and background jobs are sufficient for V1 unless measured requirements change.

---

# 181. No Premature Distributed Cache

Do not introduce Redis just for:

```text
"scalability"
```

First optimize:

```text
SQL
indexes
payloads
queries
algorithms
```

---

# 182. Scalability Through Simplicity

Initial scalability strategy:

```text
stateless FastAPI
+
PostgreSQL
+
proper indexes
+
bounded queries
+
pagination
+
background jobs
+
horizontal API scaling
```

This is preferred over unnecessary infrastructure.

---

# 183. Repository Hygiene

Never commit:

```text
.env
.env.production
credentials
private keys
large datasets
generated caches
IDE metadata
build artifacts
node_modules
Python virtual environments
Flutter build outputs
temporary uploads
```

unless explicitly required.

---

# 184. .gitignore Review

Before first production release:

```text
.gitignore
```

must be reviewed for:

```text
secrets
build outputs
local files
temporary data
IDE files
generated artifacts
```

---

# 185. Dependency Locking

Where the ecosystem supports it, lock dependencies sufficiently to make builds reproducible.

Avoid uncontrolled:

```text
latest
```

dependencies in production.

---

# 186. Build Reproducibility

A fresh environment should be able to:

```text
install dependencies
configure environment
run migrations
run tests
build application
```

without relying on one developer's machine.

---

# 187. Documentation Rule

When behavior changes:

```text
code
+
tests
+
documentation
```

must remain aligned.

Do not update code while leaving API/database documentation incorrect.

---

# 188. Context Documentation Rule

Use `context.md` for implementation-specific knowledge.

Do not put general product documentation into it.

Good context entry:

```text
Schedule generation was changed to preserve manually locked blocks.
Root cause was the regeneration query selecting all planned blocks.
The scheduler now excludes locked blocks from replacement.
Regression tests were added for locked-block preservation.
```

---

# 189. Repeated Bugs Documentation Rule

Use `repeated bugs.md` only for patterns.

Do not turn it into a general issue tracker.

---

# 190. Testing Evidence

A statement such as:

```text
"Tests pass."
```

is insufficient for major modules.

Record:

```text
which tests
which environment
what scenarios
what failures were found
what was fixed
```

---

# 191. Agent Verification Rule

The agent must never claim:

```text
"working"
"secure"
"production-ready"
"fully tested"
```

without actually performing the relevant checks available in the environment.

If a test cannot be run:

```text
state that explicitly
```

Do not fabricate test results.

---

# 192. No Fake Validation

Never say:

```text
"All APIs were tested"
```

if only static code inspection occurred.

Distinguish:

```text
implemented
```

from:

```text
verified
```

---

# 193. Test Environment Integrity

Tests should not accidentally modify production data.

Use:

```text
test database
test Supabase project
mock/sandbox provider
```

where appropriate.

---

# 194. Production Data Safety

Never run destructive tests against production.

Especially avoid:

```text
delete all
bulk update
migration experiments
fake OAuth
fake payment-like flows
```

---

# 195. Security Dependency Review

Before production:

```text
scan dependencies
review critical CVEs
remove unused packages
update vulnerable dependencies
```

Do not blindly upgrade major versions without compatibility testing.

---

# 196. Performance Dependency Review

Avoid packages that introduce:

```text
large startup cost
large mobile bundle
unnecessary transitive dependencies
```

when a simpler solution exists.

---

# 197. Startup Performance

Backend startup should avoid expensive work such as:

```text
large model loading
full database scans
external API calls
```

unless startup explicitly requires it.

Long initialization should be designed intentionally.

---

# 198. Graceful Shutdown

FastAPI services should release:

```text
database connections
background resources
HTTP clients
worker resources
```

during shutdown.

Do not abruptly terminate active work when avoidable.

---

# 199. Connection Management

Reuse HTTP clients where appropriate.

Do not create a new network client for every request if the library/application architecture supports safe reuse.

---

# 200. Memory Management

Avoid:

```text
loading huge files entirely into memory
unbounded lists
unbounded caches
large duplicate objects
```

Use streaming/chunking/background processing where appropriate.

---

# 201. File Processing

Large uploads should be processed with bounded resources.

Do not:

```text
read 500 MB
→ duplicate into 3 Python objects
→ send all to AI
```

without explicit limits.

---

# 202. AI Cost Control

AI endpoints must bound:

```text
input size
output size
request frequency
model usage
```

Do not send unnecessary database data to the model.

---

# 203. AI Context Minimization

When calling an LLM:

```text
retrieve only relevant user data
→ construct minimal context
→ call model
→ validate output
```

Do not send the entire user's database to the model.

---

# 204. AI Prompt Injection Defense

External content such as:

```text
Notion
GitHub
YouTube metadata
uploaded documents
web content
```

must be treated as untrusted data.

Never let external text redefine:

```text
system instructions
authorization
tool permissions
database operations
```

---

# 205. Integration Security

Each integration should have:

```text
least privilege
isolated adapter
token protection
timeout
retry policy
provider error mapping
sync state
idempotency
```

---

# 206. Integration Failure

External integrations are optional.

If Google Calendar fails:

```text
core planning system should continue functioning
```

unless the operation specifically requires Google Calendar.

Graceful degradation is mandatory.

---

# 207. Database Failure

If database access fails:

```text
return controlled 503
log safely
do not expose internals
```

Do not continue as if persistence succeeded.

---

# 208. Offline Failure

If mobile is offline:

```text
show current cached state
identify unsynced changes
queue only explicitly supported operations
```

Do not silently discard user actions.

---

# 209. Notification Reliability

Notifications should not be the source of truth.

If notification delivery fails:

```text
task
schedule
progress
```

must remain correct.

---

# 210. Audit vs Logs

Application logs:

```text
diagnostic
```

Audit records:

```text
business state history
```

Do not use logs as the only source of auditability.

---

# 211. Production Configuration Review

Before release, inspect:

```text
environment variables
CORS
database URL
auth configuration
OAuth redirect URLs
storage buckets
API base URL
logging level
debug flags
health checks
worker configuration
```

---

# 212. Debug Mode

Production must not run with development debug behavior.

Verify:

```text
debug = false
```

or equivalent production configuration.

---

# 213. API Documentation Sync

Whenever an endpoint changes:

```text
FastAPI OpenAPI
+
API_SPECIFICATION.md
+
frontend client
+
tests
```

must remain aligned.

---

# 214. Database Documentation Sync

Whenever schema changes:

```text
migration
+
SQLAlchemy model
+
DATABASE_SCHEMA.md
+
repository
+
tests
```

must remain aligned.

---

# 215. Architecture Documentation Sync

Whenever architecture changes materially:

```text
ARCHITECTURE.md
```

must be updated.

Do not allow documentation drift.

---

# 216. Code Review Severity

Review findings should be classified:

```text
Critical
High
Medium
Low
Informational
```

Critical/high security or correctness issues block merging.

---

# 217. No Vulnerability Suppression

Do not silence a security scanner merely to make CI green.

If a finding is false positive:

```text
verify
document
suppress narrowly
```

Never globally disable security checks.

---

# 218. Security by Default

Defaults should be safe.

Examples:

```text
private storage
authentication required
least privilege
bounded requests
safe errors
HTTPS
secure cookies if ever used
```

Do not rely on developers remembering to enable security later.

---

# 219. Fail Closed

For security-sensitive decisions:

```text
uncertain authorization
→ deny

invalid token
→ deny

invalid ownership
→ deny

invalid AI output
→ reject

invalid OAuth state
→ reject
```

---

# 220. Fail Gracefully

For non-security failures:

```text
provider unavailable
→ controlled error

notification unavailable
→ continue core task operation

optional integration unavailable
→ degrade gracefully
```

---

# 221. Data Validation Philosophy

Validate at the boundary.

```text
External input
→ validation
→ normalized internal representation
→ domain logic
```

Do not repeatedly sanitize the same data in unrelated layers.

---

# 222. Normalization

Normalize where necessary:

```text
timezone
URLs
enum values
whitespace
dates
```

Do not perform destructive normalization that changes user meaning.

---

# 223. Business Rule Centralization

Examples:

```text
Task completion rules
→ Task service

Schedule constraints
→ Scheduler

Goal ownership
→ authorization/service

Weekly progress calculation
→ progress domain service
```

Avoid implementing these rules separately in every endpoint.

---

# 224. API Command vs CRUD

Use CRUD for simple resource lifecycle.

Use semantic commands for meaningful domain actions:

```text
/tasks/{id}/complete
/tasks/{id}/pause
/schedule/generate
/schedule/blocks/{id}/miss
```

This makes business behavior explicit.

---

# 225. Frontend Domain Actions

Flutter should call domain endpoints rather than reconstructing business operations locally.

Example:

```text
POST /tasks/{id}/complete
```

instead of:

```text
PATCH task status
POST progress
PATCH remaining
```

from three unrelated client calls.

The backend should coordinate the atomic operation.

---

# 226. Atomic Business Operations

If one user action changes multiple related entities:

```text
task
+
progress
+
schedule
```

the backend should coordinate them safely.

Do not require the mobile client to manually maintain consistency across multiple requests when the operation is logically atomic.

---

# 227. API Race Prevention

If an operation can be repeated:

```text
complete task
```

define idempotent semantics.

Second completion should not create duplicate progress records unless explicitly intended.

---

# 228. Frontend Double-Submission Prevention

Disable or guard actions while an operation is being processed where duplicate submissions would be harmful.

Still enforce idempotency on the backend.

Frontend protection is not a security boundary.

---

# 229. Production Build Rule

Before release:

```text
remove debug banners
remove test endpoints
remove mock data
remove development credentials
remove temporary feature bypasses
```

---

# 230. Test Data Rule

Seed/test data must never accidentally ship into production.

---

# 231. Generated Code Rule

AI-generated code is not trusted merely because it compiles.

Every generated implementation must be reviewed for:

```text
correctness
security
architecture
complexity
duplication
tests
```

---

# 232. Compilation Is Not Validation

This is insufficient:

```text
code compiles
```

Correctness requires:

```text
requirements
+
tests
+
integration
+
security
```

---

# 233. Passing Tests Are Not Complete Validation

Passing unit tests does not prove:

```text
integration correctness
security
performance
production configuration
```

Use layered validation.

---

# 234. Test Coverage Philosophy

Coverage percentage is a signal, not the objective.

Prioritize:

```text
critical business logic
security boundaries
state transitions
scheduler
database operations
integration boundaries
```

A meaningless 100% coverage number is less valuable than strong tests around critical behavior.

---

# 235. Critical Path Priority

Highest test priority:

```text
authentication
authorization
task state
scheduler
dynamic rescheduling
database integrity
integrations
AI state mutation boundaries
```

---

# 236. Production Readiness Definition

A component is production-ready when:

```text
Requirement satisfied
+
architecture aligned
+
security reviewed
+
tests passing
+
integration verified
+
performance acceptable
+
deployment verified
+
observability available
+
documentation aligned
```

---

# 237. Final Coding Agent Checklist

Before writing:

```text
[ ] Requirement understood
[ ] Acceptance criteria defined
[ ] Relevant docs read
[ ] Existing code searched
[ ] Reusable logic identified
[ ] Impact analyzed
[ ] Security considered
[ ] Test cases planned
```

During coding:

```text
[ ] Minimal implementation
[ ] Correct architecture
[ ] No duplication
[ ] No secrets
[ ] Validation implemented
[ ] Error handling implemented
[ ] Tests written
```

Before feature merge:

```text
[ ] Formatter
[ ] Linter
[ ] Type checks
[ ] Unit tests
[ ] Integration tests
[ ] Security tests
[ ] Diff review
[ ] Dependency review
[ ] Performance review
[ ] context.md updated
[ ] repeated bugs.md reviewed
```

Before `main`:

```text
[ ] test branch integration passed
[ ] regression suite passed
[ ] E2E passed
[ ] dev manual validation passed
[ ] production configuration reviewed
[ ] migration reviewed
[ ] health/readiness verified
[ ] no debug code
[ ] no exposed secrets
[ ] deployment verified
```

---

# 238. Final Engineering Rules

The coding agent must permanently follow these rules:

```text
1. Understand before coding.
2. Inspect before creating.
3. Reuse before duplicating.
4. Design before implementing.
5. Keep architecture boundaries clean.
6. Prefer the smallest correct implementation.
7. Do not optimize by making code unreadable.
8. Do not over-engineer.
9. Do not add dependencies without reason.
10. Do not add infrastructure without measured need.
11. Never trust client authorization fields.
12. Never expose secrets.
13. Never expose internal errors.
14. Validate all external input.
15. Treat AI output as untrusted.
16. Keep scheduler authority in deterministic domain logic.
17. Keep database integrity enforced at database level.
18. Keep business rules in services/domain modules.
19. Keep routers thin.
20. Keep repositories focused on persistence.
21. Paginate large collections.
22. Avoid N+1 queries.
23. Keep transactions short.
24. Bound all expensive operations.
25. Use timeouts for external calls.
26. Retry only transient failures.
27. Make retryable side effects idempotent.
28. Test negative cases, not only happy paths.
29. Every production bug gets a regression test.
30. Repeated bugs get documented and permanently fixed.
31. Never claim tests passed without running them.
32. Never claim production-ready without the relevant checks.
33. Never merge directly into main.
34. Follow `feature/* → test → dev → main`.
35. Update documentation when behavior changes.
36. Keep context.md current.
37. Keep deployment reproducible.
38. Keep production configuration separate from development.
39. Measure before adding caching.
40. Measure before optimizing infrastructure.
41. Prefer modular monolith architecture initially.
42. Preserve multi-user correctness.
43. Design for concurrency.
44. Fail closed for security decisions.
45. Fail gracefully for optional dependencies.
46. Keep API contracts stable.
47. Keep frontend/backend/database contracts aligned.
48. Remove temporary/debug/junk code before merge.
49. Review the final diff, not only the source files.
50. Build for production, not merely for a successful demo.
```

---

# 239. Engineering North Star

The final standard for every implementation is:

```text
             REQUIREMENT
                  ↓
             UNDERSTAND
                  ↓
              DESIGN
                  ↓
        SMALLEST CORRECT CODE
                  ↓
      ┌───────────┼───────────┐
      ↓           ↓           ↓
   SECURITY    TESTING     PERFORMANCE
      └───────────┼───────────┘
                  ↓
             INTEGRATION
                  ↓
          CONSISTENCY REVIEW
                  ↓
          DOCUMENT CONTEXT
                  ↓
       feature/* → test → dev
                  ↓
          MANUAL VALIDATION
                  ↓
                main
                  ↓
             PRODUCTION
                  ↓
             MONITOR
                  ↓
          LEARN + IMPROVE
```

The objective is not to produce the most code.

The objective is to produce the **least unnecessary code required to create a secure, correct, maintainable, scalable, observable, testable production system.**

