# 09 — Deployment Architecture

## Adaptive Personal Planning System

**Document type:** Deployment, Infrastructure, Environment, CI/CD, Operations  
**Diagram ID:** A09  
**Status:** Baseline deployment architecture  
**Depends on:** `01-system-context.md`, `02-high-level-system-architecture.md`, `03-low-level-backend-architecture.md`, `05-backend-module-architecture.md`, `06-modular-monolith-boundaries.md`, `07-request-and-data-flow.md`, `08-async-background-job-architecture.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`  
**Purpose:** Define how the mobile application, API, workers, database, storage, queue, external providers, automation, observability, and delivery pipeline are deployed, secured, operated, scaled, tested, and promoted across environments.

---

# 1. Deployment Principle

The deployment architecture must preserve the product architecture:

```text
Flutter
   ↓
HTTPS
   ↓
FastAPI Modular Monolith
   ↓
PostgreSQL / Storage / Auth
   ↓
Workers / Queue
   ↓
External Providers
```

The deployment layer must not introduce unnecessary architectural complexity.

Primary principle:

> **Deploy the modular monolith as a small number of independently scalable runtime processes before considering service decomposition.**

---

# 2. Deployment Goals

The deployment architecture must provide:

```text
security
availability
repeatability
observability
rollback
scalability
cost awareness
environment isolation
safe migrations
secret protection
background-job reliability
```

---

# 3. Deployment Topology

```mermaid
flowchart TB

    USER["User"]

    MOBILE["Flutter Mobile App"]

    INTERNET["Public Internet / HTTPS"]

    API["FastAPI API"]

    WORKER["Background Worker"]

    JOBS["Queue / Broker"]

    DB[("Supabase PostgreSQL")]

    AUTH["Supabase Auth"]

    STORAGE["Supabase Storage"]

    AI["AI / Vision / STT Provider"]

    GOOGLE["Google Calendar"]

    GITHUB["GitHub"]

    NOTION["Notion"]

    YOUTUBE["YouTube"]

    N8N["n8n"]

    FCM["Firebase Cloud Messaging"]

    OBS["Observability"]

    USER --> MOBILE
    MOBILE --> INTERNET
    INTERNET --> API

    API --> AUTH
    API --> DB
    API --> STORAGE
    API --> JOBS

    JOBS --> WORKER
    WORKER --> DB
    WORKER --> STORAGE

    WORKER --> AI
    WORKER --> GOOGLE
    WORKER --> GITHUB
    WORKER --> NOTION
    WORKER --> YOUTUBE
    WORKER --> FCM

    N8N --> API

    API --> OBS
    WORKER --> OBS
```

---

# 4. Runtime Components

The production system consists conceptually of:

```text
1. Flutter application
2. FastAPI API runtime
3. Background worker runtime
4. Queue/broker
5. Supabase Auth
6. Supabase PostgreSQL
7. Supabase Storage
8. External AI providers
9. External integrations
10. n8n automation
11. FCM notification infrastructure
12. Observability platform
```

Not every component must be hosted by the same provider.

---

# 5. Deployment Philosophy

Prefer:

```text
managed infrastructure
+
stateless application processes
+
automated deployment
+
minimum operational burden
```

Avoid premature:

```text
Kubernetes
microservices
service mesh
custom orchestration
multi-region complexity
```

unless actual scale or reliability requirements justify them.

---

# 6. Environment Model

Minimum environments:

```text
development
test
staging
production
```

Recommended relationship:

```text
feature/*
   ↓
test
   ↓
dev/staging
   ↓
main
   ↓
production
```

---

# 7. Environment Responsibilities

## Development

Purpose:

```text
local implementation
debugging
unit tests
developer integration
```

## Test

Purpose:

```text
integration
contract
component
system
security regression
```

## Staging / Dev

Purpose:

```text
manual validation
UI inspection
E2E testing
release candidate verification
```

## Production

Purpose:

```text
real users
real persistent data
real operational monitoring
```

---

# 8. Environment Isolation

Each environment should have isolated:

```text
database
storage
authentication configuration
API secrets
queue
workers
external integration credentials
observability configuration
```

Do not accidentally connect staging to production PostgreSQL.

---

# 9. Environment Diagram

```mermaid
flowchart TB

    DEV["Development"]

    TEST["Test"]

    STAGING["Staging / Dev"]

    PROD["Production"]

    DEV --> TEST
    TEST --> STAGING
    STAGING --> PROD
```

The promotion path is controlled by Git and CI/CD rather than manual code copying.

---

# 10. Repository Structure

Deployment-relevant repository layout:

```text
/
├── mobile/
├── backend/
├── workflows/
│   └── n8n/
├── docs/
├── .github/
│   └── workflows/
├── IDEA.md
├── PLANNING.md
├── ARCHITECTURE.md
├── DATABASE_SCHEMA.md
├── API_SPECIFICATION.md
├── CODE_GUIDELINES.md
├── context.md
├── repeated bugs.md
├── README.md
└── .gitignore
```

---

# 11. Source Control as Deployment Source

Production artifacts must originate from version-controlled code.

Avoid:

```text
manual production edits
local-only hotfixes
untracked deployment files
secret files committed to Git
```

---

# 12. Branch Promotion

Frozen workflow:

```text
feature/*
     ↓
test
     ↓
dev
     ↓
main
```

Production deployment is associated with:

```text
main
+
validated release
+
successful CI
```

---

# 13. Feature Branch

Feature branches contain:

```text
one coherent feature/fix
```

Before merge:

```text
tests
security review
performance review
consistency review
context update
```

---

# 14. Test Branch

The `test` branch is the integration gate.

It validates:

```text
multiple feature interactions
API contracts
database integration
worker integration
Flutter/backend compatibility
```

---

# 15. Dev / Staging

The `dev` environment is the human validation environment.

Akif's manual review should cover:

```text
UI consistency
navigation
real API behavior
authentication
major workflows
error states
offline behavior
notifications
schedule behavior
```

---

# 16. Main / Production

Only release-ready changes reach:

```text
main
```

Production deployment should be automated.

---

# 17. CI/CD Architecture

```mermaid
flowchart LR

    DEV["Developer"]

    GIT["Git Repository"]

    CI["CI Pipeline"]

    TESTS["Tests"]

    SECURITY["Security Checks"]

    BUILD["Build"]

    ARTIFACT["Versioned Artifact"]

    DEPLOY["Deployment"]

    STAGE["Staging"]

    PROD["Production"]

    DEV --> GIT
    GIT --> CI

    CI --> TESTS
    CI --> SECURITY
    CI --> BUILD

    BUILD --> ARTIFACT
    ARTIFACT --> DEPLOY
    DEPLOY --> STAGE
    STAGE --> PROD
```

---

# 18. CI Pipeline

Minimum CI stages:

```text
checkout
 ↓
dependency installation
 ↓
format check
 ↓
lint
 ↓
type/static checks
 ↓
unit tests
 ↓
integration tests
 ↓
security checks
 ↓
build
```

---

# 19. Backend CI

Backend CI should include:

```text
Python formatting
linting
type checking
unit tests
service tests
repository tests
API tests
migration checks
security tests
```

Exact tools are implementation choices and should not be assumed until selected.

---

# 20. Flutter CI

Flutter CI should include:

```text
format check
analysis
unit tests
widget tests
integration tests
build verification
```

---

# 21. API Contract CI

When API contracts are frozen:

```text
OpenAPI generation
 ↓
contract validation
 ↓
client compatibility checks
```

Breaking API changes should be intentional.

---

# 22. Database Migration CI

Migration pipeline should verify:

```text
migration syntax
forward migration
schema consistency
constraints
indexes
rollback strategy where applicable
```

Never deploy application code that requires a schema change before the required migration is safely available.

---

# 23. Migration Principle

Prefer:

```text
expand
 ↓
deploy compatible code
 ↓
migrate/backfill
 ↓
switch behavior
 ↓
contract/cleanup
```

Avoid destructive one-step migrations when compatibility is required.

---

# 24. Production Migration

Production migration should be:

```text
reviewed
tested
versioned
observable
recoverable
```

Database backups must exist according to the chosen managed database capabilities and operational policy.

---

# 25. Flutter Release Pipeline

Conceptually:

```mermaid
flowchart LR

    CODE["Flutter Source"]

    CI["CI"]

    TEST["Tests"]

    BUILD["Release Build"]

    SIGN["Signing"]

    APK["APK"]

    AAB["AAB"]

    STORE["Play Store"]

    CODE --> CI
    CI --> TEST
    TEST --> BUILD
    BUILD --> SIGN
    SIGN --> APK
    SIGN --> AAB
    AAB --> STORE
```

APK is useful for development/testing.

AAB is the normal Play Store distribution artifact.

---

# 26. Mobile Environment Configuration

Flutter must never contain:

```text
database password
service-role key
private provider API key
worker credential
```

Client configuration may include only intentionally public values.

---

# 27. Public Client Configuration

Examples:

```text
API base URL
public Supabase configuration where appropriate
feature flags intended for clients
non-secret analytics identifiers
```

Every value must be classified before shipping.

---

# 28. Backend Secrets

Server-side secrets may include:

```text
LLM API keys
Google OAuth secrets
GitHub OAuth secrets
Notion credentials
FCM server credentials
database/service credentials
Sentry DSN where server-side confidentiality requires it
queue credentials
```

Store them in the deployment platform's secret manager/environment configuration.

---

# 29. Secret Rule

Never commit:

```text
.env
production credentials
OAuth client secrets
service-role keys
private certificates
tokens
```

Use:

```text
.env.example
```

for documentation only.

---

# 30. Secret Rotation

Secrets should be replaceable without code changes.

Rotation procedure:

```text
create replacement
 ↓
configure new secret
 ↓
deploy/reload
 ↓
verify
 ↓
revoke old secret
```

---

# 31. API Runtime

FastAPI should run as a stateless application process.

Stateless means:

```text
no user session state in local process memory
no authoritative data in process memory
no required local filesystem persistence
```

---

# 32. API Scaling

```mermaid
flowchart TB

    LB["HTTPS / Load Balancer"]

    API1["FastAPI Instance 1"]
    API2["FastAPI Instance 2"]
    API3["FastAPI Instance N"]

    DB[("PostgreSQL")]

    LB --> API1
    LB --> API2
    LB --> API3

    API1 --> DB
    API2 --> DB
    API3 --> DB
```

Any instance must be able to serve any authenticated request.

---

# 33. Horizontal Scaling

Scale API instances when:

```text
CPU pressure
memory pressure
request latency
concurrent requests
throughput
```

require it.

Do not scale merely because multiple instances are possible.

---

# 34. Worker Scaling

Workers scale independently.

```mermaid
flowchart TB

    QUEUE["Queue"]

    W1["Worker 1"]
    W2["Worker 2"]
    W3["Worker N"]

    QUEUE --> W1
    QUEUE --> W2
    QUEUE --> W3
```

This is one reason background jobs must remain outside request processes.

---

# 35. Worker Pools

Different workloads may eventually use different worker pools:

```text
general jobs
AI jobs
file-processing jobs
integration jobs
```

Start with a simple worker pool.

Split only when workload isolation is justified.

---

# 36. Worker Isolation

A CPU-heavy file-processing job should not be able to starve:

```text
notification jobs
critical integration jobs
```

Use:

```text
bounded concurrency
separate queues
priority
resource limits
```

when measurements justify them.

---

# 37. Queue Architecture

```text
API
 ↓
Job Dispatcher
 ↓
Queue
 ↓
Worker
```

The exact queue technology remains an infrastructure decision.

Possible implementations may include a Redis-backed queue or another durable queue system.

Do not hard-code architecture documentation to a package that has not been selected.

---

# 38. PostgreSQL

PostgreSQL is the persistent source of truth for:

```text
users/profile state
goals
roadmaps
resources
tasks
availability
calendar state
schedule state
targets
progress
activities
notifications
integrations metadata
job state
audit records
```

---

# 39. Supabase Role

Supabase provides infrastructure around PostgreSQL and may provide:

```text
PostgreSQL
Auth
Storage
database management
managed operational features
```

The application architecture remains independent of vendor-specific business logic.

---

# 40. Supabase Auth

Auth is responsible for:

```text
identity
session
credential lifecycle
authentication
```

Application backend remains responsible for:

```text
authorization
ownership
business permissions
```

---

# 41. Storage

Supabase Storage is used for:

```text
private uploaded files
timetable images
PDFs
voice/audio
other approved user assets
```

Use private buckets by default.

---

# 42. Storage Access

Preferred:

```text
Flutter
 ↓
authenticated API
 ↓
authorization
 ↓
signed URL / controlled storage access
```

Do not expose private objects publicly unless explicitly intended.

---

# 43. Storage Lifecycle

```text
Upload
 ↓
Validation
 ↓
Private storage
 ↓
Async processing
 ↓
Result
 ↓
Retention / cleanup
```

---

# 44. File Upload Deployment Limits

Enforce limits at:

```text
reverse proxy / platform
API
application validation
storage
worker
```

where appropriate.

Do not rely on only one layer.

---

# 45. API Networking

Production API should use:

```text
HTTPS
TLS
secure headers
strict CORS
```

Do not expose internal services directly to the public internet.

---

# 46. Public vs Private Components

Public:

```text
Flutter-facing HTTPS API
```

Normally private/restricted:

```text
PostgreSQL
queue
worker
internal metrics
job administration
secret stores
```

---

# 47. Network Boundary

```mermaid
flowchart TB

    INTERNET["Public Internet"]

    API["Public HTTPS API"]

    PRIVATE["Private Application Infrastructure"]

    DB["PostgreSQL"]
    QUEUE["Queue"]
    WORKER["Workers"]
    OBS["Observability"]

    INTERNET --> API
    API --> PRIVATE

    PRIVATE --> DB
    PRIVATE --> QUEUE
    PRIVATE --> WORKER
    PRIVATE --> OBS
```

The exact network isolation capabilities depend on hosting providers.

---

# 48. CORS

Allow only known application origins where applicable.

Avoid:

```text
allow all origins
```

in production unless there is a documented reason.

---

# 49. API Rate Limiting

Rate limits should protect:

```text
authentication
AI endpoints
file uploads
job creation
integration synchronization
expensive scheduling
```

Limits should reflect actual workload.

---

# 50. Health Endpoint

Expose:

```text
GET /health
```

for basic process health.

It should be lightweight.

---

# 51. Readiness Endpoint

Expose:

```text
GET /ready
```

to determine whether the runtime can safely serve traffic.

Readiness may check critical dependencies without becoming excessively expensive.

---

# 52. Health vs Readiness

```text
/health
= process is alive

/ready
= process is ready to serve
```

Do not make `/health` depend on every external provider.

---

# 53. Worker Health

Workers should expose or report:

```text
worker alive
queue connectivity
last successful job
active jobs
```

Monitoring should detect workers that appear alive but are not processing.

---

# 54. Deployment Health Flow

```mermaid
flowchart LR

    DEPLOY["New Deployment"]

    START["Start"]

    HEALTH["Health Check"]

    READY["Readiness Check"]

    TRAFFIC["Receive Traffic"]

    ROLLBACK["Rollback"]

    DEPLOY --> START
    START --> HEALTH
    HEALTH --> READY
    READY --> TRAFFIC
    HEALTH --> ROLLBACK
    READY --> ROLLBACK
```

---

# 55. Zero / Low-Downtime Deployment

Preferred sequence:

```text
build artifact
 ↓
start new version
 ↓
health check
 ↓
readiness check
 ↓
route traffic
 ↓
monitor
 ↓
retire old version
```

Exact support depends on hosting infrastructure.

---

# 56. Backward Compatibility During Deployment

During rolling deployment:

```text
old API
+
new API
```

may temporarily coexist.

Therefore API/database changes must be compatible during the transition.

---

# 57. Worker Deployment Compatibility

Likewise:

```text
old worker
+
new worker
+
existing queued jobs
```

may coexist.

Job payloads must be version-compatible.

---

# 58. Database Migration Ordering

Preferred:

```text
compatible schema migration
 ↓
deploy application
 ↓
backfill if needed
 ↓
activate new behavior
 ↓
remove obsolete schema later
```

---

# 59. Destructive Migration Rule

Do not immediately remove a database column if:

```text
old application version
```

may still access it.

Use staged removal.

---

# 60. Rollback Principle

Application rollback should not automatically mean:

```text
database rollback
```

Database migrations can be difficult to reverse safely.

Prefer forward-compatible migrations.

---

# 61. Release Versioning

Each production deployment should be traceable to:

```text
Git commit
release identifier
build artifact
database migration version
environment
deployment timestamp
```

---

# 62. Release Tag

Production releases should use immutable Git tags where appropriate.

Example:

```text
v1.0.0
v1.0.1
```

Exact semantic-versioning policy can be finalized later.

---

# 63. Deployment Metadata

Record:

```text
commit SHA
release version
deployment time
environment
builder
migration state
```

This enables reliable incident investigation.

---

# 64. Observability Architecture

```mermaid
flowchart TB

    API["FastAPI"]

    WORKER["Workers"]

    DB["PostgreSQL"]

    QUEUE["Queue"]

    MOBILE["Flutter"]

    LOGS["Structured Logs"]

    METRICS["Metrics"]

    TRACES["Tracing"]

    ERROR["Error Tracking"]

    DASH["Observability Dashboard"]

    API --> LOGS
    API --> METRICS
    API --> TRACES
    API --> ERROR

    WORKER --> LOGS
    WORKER --> METRICS
    WORKER --> TRACES
    WORKER --> ERROR

    DB --> METRICS
    QUEUE --> METRICS
    MOBILE --> ERROR

    LOGS --> DASH
    METRICS --> DASH
    TRACES --> DASH
    ERROR --> DASH
```

---

# 65. Structured Logging

Production logs should be machine-readable where practical.

Include:

```text
timestamp
level
service
environment
request_id
correlation_id
job_id
operation
duration
error code
```

---

# 66. Log Levels

Use:

```text
DEBUG
INFO
WARNING
ERROR
```

Avoid excessive debug logging in production.

---

# 67. Sensitive Logging Rule

Never log:

```text
password
access token
refresh token
API key
service-role key
full private AI prompt
private user content unnecessarily
```

---

# 68. Error Tracking

Use an error-tracking system such as Sentry or equivalent where appropriate.

Capture:

```text
exception
stack
release
environment
request/job context
```

Filter sensitive data.

---

# 69. Metrics

Minimum production metrics:

```text
request rate
error rate
p50 latency
p95 latency
p99 latency
DB latency
queue depth
job duration
job failure rate
provider latency
worker utilization
```

---

# 70. Alerts

Alert on meaningful operational conditions:

```text
API error spike
high p95 latency
database connectivity failure
queue backlog
stuck jobs
worker failure
provider outage
storage failure
authentication failure spike
```

Avoid alerting on every transient error.

---

# 71. Deployment Monitoring Window

After production deployment:

```text
deploy
 ↓
health
 ↓
errors
 ↓
latency
 ↓
job queue
 ↓
database
 ↓
critical user flows
```

The deployment is not complete until post-deploy health is confirmed.

---

# 72. Rollback Flow

```mermaid
flowchart TB

    RELEASE["Production Release"]

    MONITOR["Monitor"]

    ISSUE{"Critical Issue?"}

    KEEP["Keep Release"]

    STOP["Stop / Rollback"]

    PREVIOUS["Previous Known-Good Artifact"]

    VERIFY["Verify"]

    RELEASE --> MONITOR
    MONITOR --> ISSUE

    ISSUE -->|No| KEEP
    ISSUE -->|Yes| STOP
    STOP --> PREVIOUS
    PREVIOUS --> VERIFY
```

---

# 73. Rollback Triggers

Potential triggers:

```text
critical crash
data corruption
auth failure
unrecoverable migration issue
severe performance regression
security vulnerability
major integration break
```

Rollback decisions should be based on observed evidence.

---

# 74. Feature Flags

Feature flags may be used for:

```text
new scheduler
new AI workflow
new integration
experimental UI
high-risk migration
```

Flags must be:

```text
server-controlled where sensitive
auditable
temporary where possible
removed after stabilization
```

---

# 75. Feature Flag Security

Never use a client-side flag as the only authorization mechanism.

Example:

```text
show admin feature
```

must still be enforced by backend authorization.

---

# 76. Environment Variables

Environment variables may configure:

```text
database URL
provider endpoints
feature settings
timeouts
queue configuration
observability
```

Validate required variables during application startup.

---

# 77. Configuration Validation

Application should fail fast for missing critical configuration.

Example:

```text
missing production database configuration
→ startup failure
```

Do not silently use:

```text
localhost
development defaults
empty secrets
```

in production.

---

# 78. Configuration Separation

Keep:

```text
code
configuration
secrets
```

separate.

Do not bake environment-specific secrets into Docker images.

---

# 79. Containerization

Containerization may be used for:

```text
FastAPI
worker
n8n where self-hosted
local development dependencies
```

The architecture does not require containers for every component.

---

# 80. Backend Container

Conceptually:

```text
Docker image
 ↓
FastAPI runtime
 ↓
application
```

The image should be:

```text
small
repeatable
non-root where practical
free of secrets
versioned
```

---

# 81. Worker Container

Workers may use the same base application image with a different command:

```text
API command
```

versus:

```text
Worker command
```

This reduces dependency duplication.

---

# 82. Container Security

Use:

```text
non-root user
minimal base image
pinned dependencies where practical
regular vulnerability scanning
no embedded secrets
read-only filesystem where feasible
resource limits
```

---

# 83. Dependency Security

CI should inspect dependencies for known vulnerabilities.

Review:

```text
Python packages
Flutter/Dart packages
Node dependencies
container base images
```

Do not blindly auto-upgrade production dependencies.

---

# 84. Supply Chain

Production dependencies should come from trusted sources.

Lock versions where appropriate.

Review:

```text
new package
maintainer
permissions
license
security history
```

before adding it.

---

# 85. Build Reproducibility

Production builds should be reproducible as much as practical.

Record:

```text
dependency versions
build environment
commit SHA
artifact version
```

---

# 86. CI Secrets

GitHub Actions or equivalent CI must use secret storage.

Never:

```text
echo secret
commit secret
hard-code secret
```

into workflow files.

---

# 87. CI Permission Minimization

CI tokens should receive only the permissions required.

Example:

```text
read repository
build
test
publish artifact
```

Do not grant broad write permissions by default.

---

# 88. Deployment Credentials

Deployment credentials should be:

```text
environment-scoped
rotatable
least-privileged
auditable
```

---

# 89. Database Backups

Production database backups should be enabled according to the managed database provider's capabilities.

Define:

```text
backup frequency
retention
recovery procedure
restore testing
```

Do not assume a backup is useful until restore has been tested.

---

# 90. Disaster Recovery

Define:

```text
RPO
RTO
```

before production scale requires them.

Do not invent target values without operational requirements.

---

# 91. Disaster Recovery Scope

Recovery planning should cover:

```text
database
storage
application
queue
secrets
external integrations
```

---

# 92. Storage Recovery

Uploaded files may require separate retention/backup policy from PostgreSQL.

Track:

```text
file metadata
storage object
processing result
retention
```

---

# 93. Queue Recovery

Queue recovery should ensure:

```text
important jobs are not silently lost
```

through:

```text
durable queue configuration
job database state
outbox/reconciliation
```

as appropriate.

---

# 94. External Provider Outage

The system should degrade gracefully.

Examples:

```text
Google unavailable
→ local calendar state remains available

AI provider unavailable
→ core planning remains available

GitHub unavailable
→ activity sync delayed

FCM unavailable
→ notification delivery retries
```

---

# 95. Core vs Optional Dependencies

Core:

```text
PostgreSQL
Auth
API
core scheduling
core task/goal state
```

Optional/replaceable:

```text
AI
Google
GitHub
Notion
YouTube
n8n
FCM delivery
```

The product should not collapse merely because an optional provider is unavailable.

---

# 96. External Provider Timeout

Every provider call must have:

```text
timeout
retry policy
error mapping
```

Never allow an external service to hold a request indefinitely.

---

# 97. External Provider Circuit Protection

If a provider repeatedly fails, consider:

```text
temporary suppression
backoff
circuit breaker
```

when justified by actual traffic.

Do not blindly retry every request.

---

# 98. Deployment of n8n

n8n is an automation layer.

It should not become:

```text
primary application backend
database source of truth
scheduler authority
business-logic replacement
```

---

# 99. n8n Boundary

Preferred:

```text
n8n
 ↓
authenticated API / webhook
 ↓
backend service
 ↓
database
```

Not:

```text
n8n
 ↓
direct arbitrary database mutation
```

for core business state.

---

# 100. n8n Failure

If n8n is unavailable:

```text
core application remains functional
```

except for workflows explicitly dependent on n8n.

---

# 101. Google Calendar Deployment

Google integration should use:

```text
OAuth
secure token storage
scoped permissions
background synchronization
rate limiting
retry
```

---

# 102. OAuth Secret Boundary

OAuth secrets remain:

```text
server-side
```

Tokens should be encrypted/protected at rest where appropriate.

---

# 103. AI Provider Deployment

AI provider keys remain server-side.

Flutter communicates with:

```text
FastAPI
```

not directly with private provider APIs.

---

# 104. AI Failover

If multiple providers are eventually supported:

```text
AI adapter
 ↓
provider selection
 ↓
provider
```

Provider selection remains infrastructure/service policy, not Flutter logic.

---

# 105. Static Assets

Flutter owns mobile UI assets.

Backend should not serve large static application bundles unnecessarily.

Uploaded user assets belong in object storage.

---

# 106. CDN

A CDN may be introduced for:

```text
public static assets
high-volume public resources
```

but should not expose private user files accidentally.

---

# 107. Caching Deployment

Cache layers may include:

```text
Flutter local cache
backend in-memory cache
Redis
CDN
```

Each cache must have an explicit ownership and invalidation strategy.

---

# 108. Cache Rule

Never cache mutable authoritative state blindly.

Especially:

```text
schedule
tasks
permissions
auth state
```

must have deliberate invalidation/versioning.

---

# 109. Database Connection Pooling

Production API instances must use bounded DB connections.

If:

```text
N API instances
```

each create too many connections, PostgreSQL can become saturated.

Pool sizing must be based on:

```text
database limits
instance count
query concurrency
```

---

# 110. Connection Pool Scaling

Do not assume:

```text
more connections = more performance
```

Too many connections can reduce performance.

---

# 111. API Performance Deployment

Monitor:

```text
CPU
memory
request latency
DB latency
external provider latency
connection pool saturation
```

Scale based on bottlenecks.

---

# 112. Worker Performance

Monitor:

```text
queue depth
job wait time
job execution time
CPU
memory
provider latency
```

A growing queue indicates either:

```text
insufficient workers
slow provider
job explosion
downstream bottleneck
```

---

# 113. Autoscaling

Autoscaling may eventually use:

```text
CPU
memory
request rate
queue depth
job age
```

Do not autoscale blindly on CPU for I/O-heavy workers.

---

# 114. Cost Control

Track expensive resources:

```text
AI calls
database usage
storage
worker runtime
queue
external APIs
observability
```

Cost controls should prevent accidental runaway jobs.

---

# 115. AI Cost Protection

Use:

```text
rate limits
input limits
output limits
deduplication
caching where safe
bounded retries
model selection
```

Do not retry expensive AI calls indefinitely.

---

# 116. File Cost Protection

Use:

```text
file-size limits
page limits
image resolution limits
processing timeouts
deduplication
retention policy
```

---

# 117. Production Readiness Gate

Before production:

```text
[ ] CI green
[ ] Security checks green
[ ] Database migration tested
[ ] Secrets configured
[ ] HTTPS enabled
[ ] CORS reviewed
[ ] Rate limits enabled
[ ] Health endpoint working
[ ] Readiness endpoint working
[ ] Worker healthy
[ ] Queue healthy
[ ] Storage private
[ ] Backups configured
[ ] Observability configured
[ ] Error tracking configured
[ ] Rollback artifact available
[ ] Critical E2E tests pass
[ ] External integrations tested
[ ] Job retries tested
[ ] Idempotency tested
```

---

# 118. Pre-Release Smoke Test

Minimum critical flow:

```text
Install/open app
 ↓
Authenticate
 ↓
Create profile
 ↓
Create goal
 ↓
Create roadmap
 ↓
Create task
 ↓
Set availability
 ↓
Generate schedule
 ↓
Complete task
 ↓
Verify progress
 ↓
Trigger background operation
 ↓
Verify job
 ↓
Verify notification/result
```

---

# 119. Production Smoke Test

After deployment:

```text
GET /health
GET /ready
login
read profile
read goals
create test-safe resource if appropriate
schedule operation
worker job
notification path
error tracking
```

Avoid creating permanent test data in production.

---

# 120. Deployment Failure

If deployment fails before traffic switch:

```text
keep existing version
```

If deployment fails after traffic switch:

```text
assess
rollback if required
preserve evidence
```

---

# 121. Incident Procedure

```text
Detect
 ↓
Assess
 ↓
Contain
 ↓
Recover
 ↓
Verify
 ↓
Document
 ↓
Root cause
 ↓
Regression prevention
```

---

# 122. Incident Evidence

Preserve:

```text
release version
commit SHA
request IDs
job IDs
logs
metrics
provider errors
migration version
timeline
```

Avoid exposing private user data in incident artifacts.

---

# 123. Post-Incident

Every significant production bug should result in:

```text
root cause
fix
regression test
context.md update
repeated bugs.md update if recurring
```

---

# 124. Production Deployment Flow

```mermaid
sequenceDiagram

    participant Developer
    participant Git
    participant CI
    participant Registry
    participant Staging
    participant Production
    participant Monitor

    Developer->>Git: Merge dev → main
    Git->>CI: Trigger release pipeline
    CI->>CI: Test + security + build
    CI->>Registry: Publish artifact
    CI->>Staging: Deploy release candidate
    Staging->>CI: Health / smoke checks
    CI->>Production: Promote artifact
    Production->>Monitor: Health metrics
    Monitor-->>CI: Deployment healthy
```

---

# 125. Deployment Artifact Principle

Build once:

```text
validated artifact
```

then promote the same artifact across environments where practical.

Avoid rebuilding different code for production after staging validation.

---

# 126. Environment Promotion

```text
Source
 ↓
CI
 ↓
Artifact
 ↓
Test
 ↓
Staging
 ↓
Production
```

The artifact should remain identifiable throughout.

---

# 127. Versioned API Deployment

API changes must consider:

```text
mobile app version
backend version
database version
```

Mobile clients may remain on older versions longer than web clients.

---

# 128. Mobile Backward Compatibility

Backend should avoid breaking older supported app versions without a deliberate compatibility plan.

Possible mechanisms:

```text
API versioning
feature flags
capability negotiation
graceful fallback
```

---

# 129. API Versioning

Current API baseline:

```text
/api/v1
```

Breaking changes should not silently alter existing semantics.

---

# 130. Mobile Forced Update

If an old client becomes unsafe/incompatible, the backend may require an update through a controlled mechanism.

This must not be implemented as an arbitrary client-side flag.

---

# 131. Deployment Documentation

Every production-relevant infrastructure change should update:

```text
architecture document
deployment configuration
README where necessary
context.md
runbook where necessary
```

---

# 132. Agent Deployment Rule

An agent must never invent:

```text
hosting provider
queue technology
database topology
secret name
production URL
```

if not already established.

It should inspect the repository and existing deployment configuration first.

---

# 133. Agent Rule — Existing Infrastructure First

Before adding infrastructure:

```text
inspect existing deployment files
inspect Dockerfiles
inspect CI workflows
inspect environment templates
inspect package manifests
inspect README
```

Do not create duplicate deployment infrastructure.

---

# 134. Agent Rule — No Provider Lock-In by Assumption

Architecture may define:

```text
managed PostgreSQL
object storage
queue
worker runtime
```

without prematurely freezing exact vendors unless selected.

---

# 135. Agent Rule — No Secret Guessing

Never infer:

```text
SECRET_KEY
DATABASE_URL
API_KEY
```

values.

Inspect documented configuration and environment templates.

---

# 136. Agent Rule — No Production Debugging by Guess

Production failures should be investigated through:

```text
logs
metrics
traces
request IDs
job IDs
deployment versions
```

not random configuration changes.

---

# 137. Agent Rule — Deployment Is Code

Treat:

```text
Dockerfiles
CI workflows
migration scripts
deployment configuration
health checks
environment templates
```

as production code.

They require:

```text
review
testing
version control
```

---

# 138. Agent Rule — No Direct Production Edits

Do not manually modify production application code.

Use:

```text
feature branch
test
dev
main
deployment
```

except emergency operational actions explicitly documented and audited.

---

# 139. Agent Rule — Migration Safety

Before changing schema:

```text
inspect current schema
inspect migration history
inspect dependent code
inspect indexes/constraints
test migration
```

Never assume database state.

---

# 140. Agent Rule — Deployment Diff

Before release inspect:

```text
Git diff
database migrations
environment changes
dependency changes
API changes
worker changes
Flutter changes
```

---

# 141. Agent Rule — Rollback Plan

Every significant deployment should answer:

```text
What is the previous known-good version?
Can application code be rolled back?
Is the database compatible?
What happens to queued jobs?
What happens to mobile clients?
```

---

# 142. Security Deployment Checklist

```text
[ ] HTTPS
[ ] secure headers
[ ] CORS restricted
[ ] rate limits
[ ] secrets externalized
[ ] least-privilege credentials
[ ] private database
[ ] private storage
[ ] service-role credentials server-only
[ ] OAuth secrets server-only
[ ] dependency scan
[ ] container scan if applicable
[ ] upload limits
[ ] SSRF protection
[ ] authorization tests
[ ] IDOR/BOLA tests
[ ] audit logging
```

---

# 143. Performance Deployment Checklist

```text
[ ] DB indexes verified
[ ] connection pools bounded
[ ] API latency monitored
[ ] queue depth monitored
[ ] worker concurrency bounded
[ ] external timeouts configured
[ ] retry limits configured
[ ] payload sizes bounded
[ ] file processing bounded
[ ] AI usage bounded
[ ] N+1 queries checked
[ ] caching intentional
```

---

# 144. Reliability Checklist

```text
[ ] health
[ ] readiness
[ ] backups
[ ] restore procedure
[ ] worker recovery
[ ] queue recovery
[ ] retry policy
[ ] idempotency
[ ] graceful shutdown
[ ] deployment rollback
[ ] provider failure handling
[ ] incident procedure
```

---

# 145. Deployment Architecture Invariants

```text
1. Production source is version-controlled.
2. Main is the production release branch.
3. API processes are stateless.
4. PostgreSQL is the persistent source of truth.
5. Supabase Auth owns authentication identity/session.
6. Backend owns authorization and business rules.
7. Scheduler owns product scheduling decisions.
8. Queue transports background work; it does not own product state.
9. Workers reuse application services.
10. Secrets never ship to Flutter.
11. Production and non-production data are isolated.
12. Storage is private by default.
13. External providers are behind adapters.
14. Optional providers must fail gracefully.
15. Health and readiness are distinct.
16. Deployments are observable.
17. Production artifacts are traceable to Git commits.
18. Database migrations are versioned and tested.
19. Rollback is planned before release.
20. Mobile/backend compatibility is considered.
21. CI validates code before deployment.
22. Infrastructure configuration is version-controlled.
23. No production architecture is invented by an agent without evidence.
24. Scaling is driven by measured bottlenecks.
25. Complexity is added only when justified.
```

---

# 146. Final Production Topology

```mermaid
flowchart TB

    USER["End User"]

    subgraph CLIENT["Client"]
        FLUTTER["Flutter App"]
    end

    subgraph EDGE["Public Edge"]
        HTTPS["HTTPS / Routing"]
        API["FastAPI API"]
    end

    subgraph APP["Application Runtime"]
        SERVICES["Modular Monolith"]
        SCHED["Scheduler"]
        AI["AI Orchestration"]
        INTEGRATIONS["Integration Adapters"]
        JOBDISPATCH["Job Dispatcher"]
    end

    subgraph ASYNC["Async Runtime"]
        QUEUE["Queue / Broker"]
        WORKERS["Worker Pool"]
    end

    subgraph DATA["Managed Data Layer"]
        AUTH["Supabase Auth"]
        POSTGRES[("Supabase PostgreSQL")]
        STORAGE["Supabase Storage"]
    end

    subgraph EXT["External Providers"]
        LLM["AI / Vision / STT"]
        GOOGLE["Google Calendar"]
        GITHUB["GitHub"]
        NOTION["Notion"]
        YOUTUBE["YouTube"]
        FCM["FCM"]
    end

    subgraph AUTOMATION["Automation"]
        N8N["n8n"]
    end

    subgraph OBS["Operations"]
        LOGS["Logs"]
        METRICS["Metrics"]
        TRACES["Traces"]
        ERRORS["Error Tracking"]
    end

    USER --> FLUTTER
    FLUTTER --> HTTPS
    HTTPS --> API

    API --> AUTH
    API --> SERVICES
    SERVICES --> POSTGRES
    SERVICES --> STORAGE

    SERVICES --> SCHED
    SERVICES --> AI
    SERVICES --> INTEGRATIONS
    SERVICES --> JOBDISPATCH

    JOBDISPATCH --> QUEUE
    QUEUE --> WORKERS

    WORKERS --> SERVICES
    WORKERS --> SCHED
    WORKERS --> AI
    WORKERS --> INTEGRATIONS
    WORKERS --> STORAGE

    AI --> LLM
    INTEGRATIONS --> GOOGLE
    INTEGRATIONS --> GITHUB
    INTEGRATIONS --> NOTION
    INTEGRATIONS --> YOUTUBE
    WORKERS --> FCM

    N8N --> API

    API --> LOGS
    API --> METRICS
    API --> TRACES
    API --> ERRORS

    WORKERS --> LOGS
    WORKERS --> METRICS
    WORKERS --> TRACES
    WORKERS --> ERRORS
```

---

# 147. Final Deployment Loop

```text
CODE
 ↓
FEATURE BRANCH
 ↓
TEST
 ↓
SECURITY
 ↓
BUILD
 ↓
ARTIFACT
 ↓
STAGING
 ↓
SMOKE / E2E
 ↓
PRODUCTION
 ↓
HEALTH
 ↓
OBSERVE
 ↓
VERIFY
 ↓
RELEASE
```

Failure:

```text
DEPLOY
 ↓
DETECT
 ↓
ASSESS
 ↓
CONTAIN
 ↓
ROLLBACK / FIX
 ↓
VERIFY
 ↓
ROOT CAUSE
 ↓
REGRESSION TEST
 ↓
DOCUMENT
```

The deployment architecture must preserve the central system principle:

```text
SECURE
+
OBSERVABLE
+
REPEATABLE
+
ROLLBACKABLE
+
SCALABLE
+
COST-AWARE
+
MINIMAL
```

The production system should begin as a disciplined modular monolith with separately deployable API and worker runtimes, managed PostgreSQL/Auth/Storage, an explicit asynchronous boundary, controlled external integrations, automated CI/CD, and strong operational visibility.

Complexity should be introduced only when measured workload, reliability, security, or organizational requirements justify it.
