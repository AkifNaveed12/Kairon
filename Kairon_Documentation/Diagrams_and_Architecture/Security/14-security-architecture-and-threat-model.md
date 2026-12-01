# 14 — Security Architecture and Threat Model

## Adaptive Personal Planning System

**Document type:** Security architecture, trust boundaries, threat model, controls, abuse cases, secure workflows, privacy, authentication, authorization, data protection, AI security, integration security, file security, operational security, and security verification  
**Diagram ID:** A14  
**Status:** Baseline security architecture specification  
**Depends on:** `01-system-context.md` through `13-ai-and-intelligence-architecture.md`, `API_SPECIFICATION.md`, `CODE_GUIDELINES.md`, `DATABASE_SCHEMA.md`  
**Purpose:** Define the security model for the complete system and establish security as an architectural property rather than a final checklist.

---

# 1. Security Objective

Security must be built into:

```text
architecture
data model
API design
authentication
authorization
Flutter
backend
AI
file processing
integrations
background jobs
database
deployment
observability
testing
operations
```

Security is not a separate layer added after development.

---

# 2. Security Principles

The system follows:

```text
least privilege
deny by default
defense in depth
zero trust between components
explicit ownership
minimal data exposure
secure defaults
fail closed
validate at boundaries
short-lived credentials where practical
no secrets in clients
no implicit trust in AI
no implicit trust in external data
auditable critical actions
```

---

# 3. Security North Star

```text
IDENTITY
   ↓
AUTHENTICATION
   ↓
AUTHORIZATION
   ↓
INPUT VALIDATION
   ↓
OWNERSHIP VALIDATION
   ↓
DOMAIN RULES
   ↓
SECURE PERSISTENCE
   ↓
AUDIT / OBSERVABILITY
```

---

# 4. Threat Model Scope

Security applies to:

```text
Flutter application
FastAPI API
Supabase Auth
PostgreSQL
Supabase Storage
background workers
queue
AI providers
Google Calendar
GitHub
Notion
YouTube
n8n
FCM
CI/CD
deployment infrastructure
developer machines
logs
backups
temporary files
```

---

# 5. Assets

Primary assets include:

```text
user identity
authentication sessions
profile information
goals
roadmaps
tasks
calendar events
availability
schedules
progress
activity data
uploaded files
voice recordings
transcripts
AI interactions
AI proposals
integration credentials
OAuth tokens
notification tokens
audit records
database credentials
API keys
service-role credentials
deployment secrets
source code
CI/CD credentials
```

---

# 6. Asset Classification

Conceptually:

```text
PUBLIC
INTERNAL
PRIVATE
SENSITIVE
SECRET
```

Examples:

| Asset | Classification |
|---|---|
| Public app metadata | Public |
| Internal application configuration | Internal |
| Goals/tasks/schedules | Private |
| Voice transcripts | Sensitive |
| OAuth access tokens | Secret |
| Provider API keys | Secret |
| Database credentials | Secret |
| Audit records | Private/Sensitive |

Exact classification should be refined during implementation.

---

# 7. Trust Boundaries

```mermaid
flowchart TB

    USER["User"]

    MOBILE["Flutter Client"]

    INTERNET["Internet"]

    API["FastAPI"]

    AUTH["Supabase Auth"]

    DB["PostgreSQL"]

    STORAGE["Object Storage"]

    WORKER["Background Worker"]

    AI["External AI Provider"]

    GOOGLE["Google"]

    GITHUB["GitHub"]

    NOTION["Notion"]

    YOUTUBE["YouTube"]

    N8N["n8n"]

    OBS["Observability"]

    USER --> MOBILE
    MOBILE --> INTERNET
    INTERNET --> API

    API --> AUTH
    API --> DB
    API --> STORAGE
    API --> WORKER

    WORKER --> AI
    WORKER --> GOOGLE
    WORKER --> GITHUB
    WORKER --> NOTION
    WORKER --> YOUTUBE

    API --> N8N
    API --> OBS
    WORKER --> OBS
```

Every boundary is treated as a potential attack surface.

---

# 8. Security Zones

Conceptual zones:

```text
Zone A — User Device
Zone B — Public Network
Zone C — API/Application
Zone D — Persistent Data
Zone E — Background Processing
Zone F — External Providers
Zone G — Operations/CI
```

No zone should automatically trust another zone.

---

# 9. Client Security

Flutter is treated as an untrusted client.

Never trust the client for:

```text
ownership
permissions
role
task completion authority
schedule validity
deadline authorization
database identifiers
pricing/limits if later introduced
security decisions
```

The backend remains authoritative.

---

# 10. Client Secrets

Never place long-lived secrets in:

```text
Flutter source
APK
AAB
Dart constants
asset files
environment files shipped to client
```

Public configuration is different from secret credentials.

---

# 11. Authentication Architecture

Supabase Auth is the authentication authority.

```mermaid
sequenceDiagram

    participant F as Flutter
    participant AUTH as Supabase Auth
    participant API as FastAPI
    participant DB as PostgreSQL

    F->>AUTH: Authenticate
    AUTH-->>F: Session/JWT

    F->>API: Bearer token
    API->>AUTH: Validate identity
    AUTH-->>API: Authenticated identity

    API->>DB: Load authorized application state
    DB-->>API: State

    API-->>F: Response
```

---

# 12. Authentication Requirements

Authentication must support:

```text
secure session handling
token validation
expiration
refresh
logout
invalid-session handling
account lifecycle
```

The API must reject missing/invalid credentials.

---

# 13. Token Handling

Tokens must:

```text
be transmitted only over HTTPS
not appear in logs
not appear in analytics
not be stored in plaintext unnecessarily
not be included in error messages
```

Flutter should use platform-appropriate secure storage for sensitive session material where applicable.

---

# 14. Authorization

Authentication answers:

```text
Who are you?
```

Authorization answers:

```text
Are you allowed to perform this operation on this resource?
```

Both are required.

---

# 15. Authorization Layers

```mermaid
flowchart LR

    REQUEST["Request"]

    AUTH["Authentication"]

    API_AUTHZ["API Authorization"]

    OWNERSHIP["Ownership / Tenant Check"]

    DOMAIN["Domain Authorization"]

    RLS["Database RLS"]

    REQUEST --> AUTH
    AUTH --> API_AUTHZ
    API_AUTHZ --> OWNERSHIP
    OWNERSHIP --> DOMAIN
    DOMAIN --> RLS
```

Not every request requires every layer in identical form, but defense in depth must remain.

---

# 16. Multi-Tenant Isolation

Every user-owned record must be scoped to the correct user/tenant context.

Conceptually:

```text
request.user_id
       ↓
authorized resource
       ↓
database query
       ↓
returned state
```

Never trust:

```text
user_id supplied by client
```

as proof of ownership.

---

# 17. IDOR / BOLA Protection

Bad pattern:

```text
GET /tasks/{task_id}
```

followed by:

```text
SELECT * FROM tasks WHERE id = task_id
```

without ownership validation.

Correct conceptual pattern:

```text
SELECT task
WHERE id = task_id
AND owner_id = authenticated_user
```

and equivalent authorization at the application layer.

---

# 18. Object Ownership

Ownership must be checked for:

```text
goals
roadmaps
roadmap items
resources
tasks
calendar events
availability
schedule versions
schedule blocks
progress
activity
files
AI interactions
AI proposals
integrations
notifications
jobs
```

---

# 19. Database Row-Level Security

Supabase PostgreSQL RLS provides database-level defense in depth.

RLS policies should:

```text
deny by default
scope records to authenticated identity
prevent cross-user reads
prevent cross-user updates
prevent cross-user deletes
```

RLS must complement application authorization, not replace it.

---

# 20. Service-Role Protection

Supabase service-role credentials bypass normal RLS protections.

Therefore:

```text
never expose service-role key to Flutter
never commit it
never log it
never send it to AI
never place it in user-controlled workflows
```

Use it only in tightly controlled backend/worker contexts where required.

---

# 21. Input Validation

Every external input is untrusted.

Validate:

```text
type
length
range
format
enum
ownership
relationships
business constraints
file metadata
pagination
sorting
filters
```

Use Pydantic at API boundaries and domain validation after parsing.

---

# 22. Validation Layers

```text
HTTP parsing
 ↓
Pydantic schema
 ↓
authorization
 ↓
ownership
 ↓
domain validation
 ↓
database constraints
```

No single validation layer is sufficient for all cases.

---

# 23. SQL Injection

Use:

```text
SQLAlchemy parameterized queries
```

or safe query APIs.

Never concatenate untrusted strings into SQL.

Forbidden:

```python
f"SELECT * FROM tasks WHERE title = '{user_input}'"
```

---

# 24. Dynamic Query Security

Sorting/filtering fields must come from allowlists.

Do not allow arbitrary client input to become:

```text
column name
table name
SQL fragment
ORDER BY expression
WHERE expression
```

---

# 25. Pagination Abuse

Protect APIs against:

```text
huge page sizes
deep offset abuse
unbounded exports
expensive filters
```

Use bounded pagination.

---

# 26. API Rate Limiting

Rate limits should protect:

```text
authentication
AI endpoints
file uploads
search
integration sync
resource discovery
expensive scheduling
public endpoints
```

Rate limits may be applied per:

```text
user
IP
endpoint
capability
provider
```

as appropriate.

---

# 27. Abuse Prevention

Potential abuse cases:

```text
AI spam
file upload flooding
repeated schedule generation
OAuth abuse
notification flooding
provider quota exhaustion
brute-force authentication
large request bodies
malformed payload flooding
```

Controls should include:

```text
rate limits
size limits
timeouts
quotas where appropriate
authentication
monitoring
backpressure
```

---

# 28. API Error Security

Never expose:

```text
stack traces
SQL queries
database credentials
provider tokens
internal filesystem paths
secret configuration
raw provider exceptions containing secrets
```

Return safe structured errors.

---

# 29. Security Error Flow

```mermaid
flowchart TB

    ERROR["Internal Exception"]

    HANDLER["Central Error Handler"]

    LOG["Secure Structured Log"]

    RESPONSE["Safe Client Error"]

    REQUEST_ID["Request ID"]

    ERROR --> HANDLER
    HANDLER --> LOG
    HANDLER --> RESPONSE
    RESPONSE --> REQUEST_ID
```

---

# 30. CORS

CORS must explicitly allow only intended application origins.

Avoid:

```text
allow_origins=["*"]
```

for authenticated production APIs unless there is a documented reason and no credential exposure.

---

# 31. HTTPS

Production traffic must use HTTPS.

Security-sensitive flows include:

```text
Flutter → API
Flutter → Auth
API → provider
Worker → provider
API → storage
```

TLS certificates and secure transport should be managed by deployment infrastructure.

---

# 32. Security Headers

Where applicable, the web/API layer should configure appropriate headers such as:

```text
Strict-Transport-Security
Content-Security-Policy
X-Content-Type-Options
Referrer-Policy
```

Exact headers depend on whether a browser-facing web surface exists.

---

# 33. CSRF

For bearer-token APIs where authentication is not cookie-based, traditional CSRF exposure differs from cookie-authenticated web applications.

If browser cookie authentication is later introduced:

```text
CSRF protection becomes mandatory
```

Do not assume one authentication mechanism forever.

---

# 34. File Upload Threat Model

File uploads are a major attack surface.

Potential threats:

```text
malware
polyglot files
decompression bombs
oversized files
malicious PDFs
malicious images
fake MIME types
path traversal
resource exhaustion
prompt injection through documents
```

---

# 35. File Security Pipeline

```mermaid
flowchart LR

    UPLOAD["Upload"]

    AUTH["Authenticate + Authorize"]

    SIZE["Size Check"]

    TYPE["MIME / Extension Check"]

    CONTENT["Content Validation"]

    STORAGE["Private Storage"]

    SCAN["Malware / Safety Scan"]

    PROCESS["Sandboxed Processing"]

    OUTPUT["Validated Result"]

    UPLOAD --> AUTH
    AUTH --> SIZE
    SIZE --> TYPE
    TYPE --> CONTENT
    CONTENT --> STORAGE
    STORAGE --> SCAN
    SCAN --> PROCESS
    PROCESS --> OUTPUT
```

---

# 36. File Names

Never use raw user filenames as filesystem paths.

Use:

```text
generated object IDs
safe storage keys
controlled extensions
```

---

# 37. Path Traversal

Reject or normalize dangerous paths such as:

```text
../../file
..\..\file
absolute filesystem paths
```

Storage keys must be generated by the application.

---

# 38. File Size Limits

Set limits for:

```text
request body
individual file
PDF pages
image dimensions
audio duration
total processing volume
```

Different limits may apply to different capabilities.

---

# 39. File Processing Isolation

Untrusted files should be processed in controlled environments.

Where practical:

```text
sandbox
resource limits
CPU limit
memory limit
timeout
no unnecessary network access
read-only input
controlled output
```

---

# 40. Signed URLs

Private objects should be accessed using short-lived signed URLs where applicable.

Do not expose permanent public object URLs for private data.

---

# 41. AI Security

AI follows the rules from A13 plus:

```text
AI is untrusted
AI output is untrusted
external content is untrusted
prompts are not authorization
model confidence is not permission
```

---

# 42. Prompt Injection

Potential injection sources:

```text
uploaded timetable
PDF text
calendar description
GitHub README
Notion page
YouTube metadata
user task text
resource description
```

All such content must be treated as data.

---

# 43. Prompt Injection Defense

```mermaid
flowchart TB

    DATA["Untrusted Content"]

    CLASSIFY["Mark as Data"]

    CONTEXT["Bounded Context"]

    POLICY["Trusted Instructions"]

    MODEL["AI Model"]

    VALIDATE["Output Validation"]

    DATA --> CLASSIFY
    CLASSIFY --> CONTEXT
    POLICY --> MODEL
    CONTEXT --> MODEL
    MODEL --> VALIDATE
```

---

# 44. AI Tool Security

If AI can invoke tools:

```text
tool allowlist
argument schema
authorization
ownership check
rate limit
domain validation
audit
```

No arbitrary:

```text
SQL
shell
filesystem
network
```

---

# 45. AI Data Exfiltration

Prevent an AI workflow from returning data belonging to another user by enforcing authorization before context construction.

The model must never be the component deciding tenant access.

---

# 46. AI Output Validation

Every action-oriented AI result must pass:

```text
schema
authorization
ownership
domain
state/version
```

before application.

---

# 47. OAuth Security

OAuth credentials are sensitive.

Never:

```text
log authorization codes
store client secrets in Flutter
send tokens to AI
place tokens in URLs
```

where avoidable.

---

# 48. OAuth State Protection

OAuth flows should use a secure state mechanism to prevent authorization response injection/CSRF-style attacks.

The callback must verify that the response belongs to the initiated connection flow.

---

# 49. OAuth Token Storage

Store provider tokens in protected backend storage.

Use:

```text
encryption at rest where appropriate
least privilege scopes
token rotation/refresh
secure deletion on disconnect
```

Do not expose raw tokens to Flutter unless the provider architecture explicitly requires it.

---

# 50. OAuth Scope Minimization

Request only scopes required for actual functionality.

Example:

```text
calendar read/write
```

only when calendar write is actually needed.

Do not request broad account access unnecessarily.

---

# 51. Integration Security

External provider adapters must:

```text
validate provider responses
enforce timeouts
use safe retries
normalize data
handle rate limits
avoid leaking credentials
handle revocation
support disconnect
```

---

# 52. SSRF Protection

Any server-side feature that fetches a URL must defend against SSRF.

Never blindly fetch:

```text
user-supplied URL
AI-generated URL
document-supplied URL
```

---

# 53. SSRF Controls

Use:

```text
URL allowlists where possible
scheme restrictions
DNS/IP validation
private-network blocking
redirect validation
timeout
response-size limits
```

Do not assume a hostname is safe without resolving/validating it appropriately.

---

# 54. Web Content Security

If the system later imports external web content:

```text
fetch
 ↓
validate
 ↓
sanitize
 ↓
mark untrusted
 ↓
AI context
```

External content never becomes trusted system instructions.

---

# 55. n8n Security Boundary

n8n is external automation infrastructure.

It must not bypass:

```text
authentication
authorization
application services
domain validation
audit rules
```

---

# 56. n8n Webhook Security

Protect inbound automation endpoints with appropriate:

```text
authentication
secret/signature
rate limits
request validation
replay protection where required
```

Do not expose unrestricted mutation webhooks.

---

# 57. Background Job Security

Job payloads must not contain unnecessary secrets.

Prefer:

```text
job_id
entity_id
operation
version
small metadata
```

rather than:

```text
OAuth access token
full user dataset
large file contents
raw secret
```

---

# 58. Job Authorization Context

Workers must verify:

```text
job ownership/tenant
operation authorization
entity ownership
current state
```

Do not assume a valid job ID automatically means permission to mutate the referenced entity.

---

# 59. Job Poisoning

Potential attack:

```text
attacker creates malicious/repeated jobs
```

Controls:

```text
authenticated job creation
rate limits
payload validation
quotas
idempotency
maximum attempts
dead-letter handling
```

---

# 60. Queue Security

Queue access must be restricted to trusted backend/worker infrastructure.

Never expose queue credentials to Flutter.

---

# 61. Database Security

PostgreSQL security includes:

```text
RLS
least-privilege database roles
parameterized queries
encrypted connections
constraints
foreign keys
audit
backups
migration controls
```

---

# 62. Database Credentials

Never store database credentials in:

```text
Git
Flutter
logs
AI prompts
public CI artifacts
screenshots
README
```

Use environment/secret management.

---

# 63. Database Least Privilege

Different components should receive only required database privileges where practical.

Avoid giving every component unrestricted superuser-like access.

---

# 64. Data Encryption

Use encryption:

```text
in transit
at rest
```

according to infrastructure/provider capabilities.

Especially protect:

```text
OAuth tokens
sensitive user data
uploaded files
backups
```

---

# 65. Application-Level Encryption

Application-level encryption may be appropriate for especially sensitive fields.

If implemented:

```text
key management must be separate from application data
key rotation must be planned
search/indexing limitations must be understood
```

Do not invent custom cryptography.

---

# 66. Backup Security

Backups must be:

```text
protected
access controlled
encrypted
retained according to policy
tested for restoration
```

A backup that cannot be restored is not a reliable recovery mechanism.

---

# 67. Backup Access

Only authorized operational roles should access backups.

Backup credentials must not be available to:

```text
Flutter
AI
n8n
ordinary users
```

---

# 68. Audit Logging

Audit important security/business actions such as:

```text
login/security events
integration connect/disconnect
AI proposal acceptance
critical schedule changes
goal deletion
roadmap deletion
permission changes if introduced
administrative actions
```

---

# 69. Audit Integrity

Audit records should be:

```text
append-oriented
timestamped
user-scoped
request-correlated
protected from ordinary user modification
```

---

# 70. Audit vs Application Logs

Application logs answer:

```text
What happened technically?
```

Audit logs answer:

```text
What important user/security action occurred?
```

Do not treat them as identical systems.

---

# 71. Logging Security

Logs must not contain:

```text
passwords
access tokens
refresh tokens
API keys
service-role keys
database credentials
raw sensitive documents
unnecessary voice transcripts
```

---

# 72. Log Redaction

Use centralized redaction for known secret-bearing fields.

Potential fields:

```text
authorization
cookie
token
secret
api_key
client_secret
refresh_token
```

---

# 73. Observability Access

Observability systems may contain sensitive metadata.

Restrict access according to:

```text
role
environment
operational need
```

---

# 74. Development Environment Security

Developers must not use production secrets locally.

Use:

```text
development credentials
test projects
sandbox providers
local configuration
```

---

# 75. Environment Separation

```text
development
test
staging/dev
production
```

must have separate credentials and data boundaries where practical.

---

# 76. Production Data in Development

Do not copy production user data into development casually.

If test data is needed:

```text
synthetic data
anonymized data
minimal approved subset
```

---

# 77. Git Security

Never commit:

```text
.env
API keys
OAuth secrets
service-role keys
database passwords
private certificates
production credentials
```

---

# 78. Secret Scanning

CI should include secret scanning.

If a secret is accidentally committed:

```text
revoke/rotate immediately
remove from repository history where necessary
investigate exposure
```

Deleting the visible file alone does not make the secret safe.

---

# 79. Dependency Security

Dependencies should be:

```text
tracked
updated
reviewed
scanned
```

Security updates should be evaluated promptly.

Avoid unnecessary dependencies.

---

# 80. Supply Chain Security

Review:

```text
package source
maintainer reputation
release history
permissions
transitive dependencies
known vulnerabilities
```

Do not install packages merely because an agent suggests them.

---

# 81. Flutter Dependency Security

Avoid packages that:

```text
request unnecessary permissions
embed unknown remote code
have abandoned maintenance
perform unexplained network activity
```

Review platform permissions.

---

# 82. Backend Dependency Security

Pin or constrain versions appropriately and test updates before production.

Do not blindly run:

```text
latest everything
```

in production.

---

# 83. Container Security

If Docker is used:

```text
minimal base image
non-root user where practical
no embedded secrets
small image
dependency scanning
read-only filesystem where practical
resource limits
```

---

# 84. CI/CD Security

CI should enforce:

```text
secret scanning
dependency scanning
linting
tests
security tests
artifact integrity
protected deployment credentials
```

---

# 85. CI Credential Security

Use short-lived or narrowly scoped credentials where supported.

Production deployment credentials must not be available to arbitrary pull requests.

---

# 86. Branch Protection

Production branch should enforce:

```text
pull requests
required checks
review
no direct arbitrary pushes
```

Consistent with:

```text
feature/*
→ test
→ dev
→ main
```

---

# 87. Security Testing Pipeline

```mermaid
flowchart LR

    CODE["Code Change"]

    UNIT["Unit Tests"]

    INTEGRATION["Integration Tests"]

    SECURITY["Security Tests"]

    DEP["Dependency Scan"]

    SECRET["Secret Scan"]

    BUILD["Build"]

    DEPLOY["Deploy"]

    CODE --> UNIT
    UNIT --> INTEGRATION
    INTEGRATION --> SECURITY
    SECURITY --> DEP
    DEP --> SECRET
    SECRET --> BUILD
    BUILD --> DEPLOY
```

---

# 88. API Security Tests

Test:

```text
missing authentication
expired token
invalid token
cross-user access
invalid IDs
mass assignment
invalid enum
oversized input
pagination abuse
rate limits
malformed JSON
unexpected fields
```

---

# 89. Database Security Tests

Test:

```text
RLS isolation
cross-user read
cross-user update
cross-user delete
constraint enforcement
migration permissions
transaction behavior
```

---

# 90. AI Security Tests

Test:

```text
prompt injection
data leakage
cross-user context
malicious document
tool abuse
invalid structured output
stale proposal
unauthorized action
```

---

# 91. File Security Tests

Test:

```text
oversized file
fake MIME
wrong extension
malicious PDF
malicious image
path traversal
too many pages
decompression bomb
processing timeout
unauthorized download
```

---

# 92. Integration Security Tests

Test:

```text
invalid OAuth state
expired token
revoked token
insufficient scope
provider timeout
provider rate limit
malformed provider response
disconnect
reconnect
```

---

# 93. Threat Modeling Method

For every major feature:

```text
1. Identify assets.
2. Identify actors.
3. Identify trust boundaries.
4. Identify entry points.
5. Identify abuse cases.
6. Identify impact.
7. Identify controls.
8. Test controls.
```

---

# 94. Threat Actor Categories

Potential actors:

```text
unauthenticated internet user
authenticated malicious user
compromised user account
malicious uploaded content
malicious external provider content
compromised integration
malicious automation trigger
insider/operator misuse
compromised dependency
compromised developer credential
```

---

# 95. STRIDE-Oriented Threat Categories

Use:

```text
Spoofing
Tampering
Repudiation
Information Disclosure
Denial of Service
Elevation of Privilege
```

as a threat-modeling checklist.

---

# 96. STRIDE Example — Task API

| Threat | Example | Control |
|---|---|---|
| Spoofing | Forged identity | Auth/JWT validation |
| Tampering | Change another user's task | Ownership + RLS |
| Repudiation | Deny critical change | Audit |
| Disclosure | Read private task | AuthZ/RLS |
| DoS | Huge repeated requests | Rate limits |
| Privilege escalation | Modify protected state | Server-side authorization |

---

# 97. STRIDE Example — AI

| Threat | Example | Control |
|---|---|---|
| Spoofing | Fake integration identity | Auth |
| Tampering | Prompt injection | Trust boundaries |
| Repudiation | Untracked AI action | AI/audit records |
| Disclosure | Cross-user context | Authorization |
| DoS | AI spam | Rate limits/quotas |
| Privilege escalation | AI executes arbitrary tool | Tool allowlist |

---

# 98. Threat Severity

Security findings should consider:

```text
likelihood
impact
exploitability
affected users
data sensitivity
detectability
```

Do not use a simplistic score without considering context.

---

# 99. Critical Security Failures

Treat these as release blockers unless explicitly accepted:

```text
cross-user data access
credential leakage
authentication bypass
authorization bypass
service-role exposure
SQL injection
arbitrary code execution
unrestricted SSRF
arbitrary AI tool execution
private file exposure
```

---

# 100. Security Incident Workflow

```mermaid
flowchart TB

    DETECT["Detect"]

    CONTAIN["Contain"]

    INVESTIGATE["Investigate"]

    ROTATE["Rotate Credentials"]

    PATCH["Patch"]

    VERIFY["Verify"]

    RECOVER["Recover"]

    DOCUMENT["Document"]

    DETECT --> CONTAIN
    CONTAIN --> INVESTIGATE
    INVESTIGATE --> ROTATE
    ROTATE --> PATCH
    PATCH --> VERIFY
    VERIFY --> RECOVER
    RECOVER --> DOCUMENT
```

---

# 101. Credential Compromise

If a secret is exposed:

```text
1. Revoke/rotate.
2. Identify scope.
3. Inspect access logs.
4. Determine affected systems.
5. Remove exposure.
6. Deploy corrected configuration.
7. Verify.
8. Document incident.
```

Do not merely delete the secret from source code.

---

# 102. Account Compromise

Potential controls:

```text
session revocation
credential reset
integration token revocation
audit review
suspicious activity detection
re-authentication for sensitive actions
```

---

# 103. Sensitive Action Re-Authentication

For particularly sensitive future operations, consider requiring recent authentication.

Examples:

```text
disconnect critical integration
change security settings
delete account
rotate sensitive credentials
```

Exact product policy is implementation-specific.

---

# 104. Account Deletion Security

Account deletion must define:

```text
owned records
integration tokens
files
AI interactions
notifications
audit retention
backups
external provider connections
```

Do not assume deleting the profile row automatically handles every dependency.

---

# 105. Privacy by Design

The system should collect:

```text
only required data
```

and retain it:

```text
only as long as needed
```

---

# 106. Data Lifecycle

```mermaid
flowchart LR

    COLLECT["Collect"]

    USE["Use"]

    STORE["Store"]

    RETAIN["Retain"]

    DELETE["Delete / Anonymize"]

    COLLECT --> USE
    USE --> STORE
    STORE --> RETAIN
    RETAIN --> DELETE
```

---

# 107. Data Minimization

Avoid collecting:

```text
unnecessary contacts
unnecessary location
unnecessary device identifiers
unnecessary personal metadata
```

unless required by an explicit feature.

---

# 108. User Data Export

If data export is implemented, export only data belonging to the authenticated user and ensure export jobs are:

```text
authorized
rate-limited
time-limited
securely delivered
audited
```

---

# 109. Export Security

Do not create public permanent download links for sensitive exports.

Use:

```text
short-lived signed URL
authenticated download
```

as appropriate.

---

# 110. Notification Security

Push notifications should avoid exposing sensitive information in lock-screen text unless explicitly intended.

Prefer:

```text
"You have a planning update."
```

over unnecessary private content.

---

# 111. Deep Link Security

Deep links must validate:

```text
route
entity ownership
authentication
expiration
one-time tokens where needed
```

Never assume a deep link token grants access by itself.

---

# 112. Webhook Security

Inbound webhooks should use:

```text
signature verification
timestamp/replay protection where supported
schema validation
rate limiting
idempotency
```

---

# 113. Webhook Replay Protection

Store or validate:

```text
event ID
timestamp
signature
processed state
```

to prevent duplicate processing.

---

# 114. Security for Scheduler

The scheduler must not be tricked into violating hard constraints through:

```text
client manipulation
AI output
malformed availability
malicious calendar data
stale requests
```

All planning inputs are validated.

---

# 115. Schedule Authorization

Users may manipulate only their own:

```text
schedule versions
schedule blocks
availability
calendar data
tasks
```

unless future shared-workspace permissions explicitly grant access.

---

# 116. Security for Dynamic Rescheduling

Replanning jobs must verify:

```text
job tenant
current schedule version
current task state
current availability
current deadlines
```

before replacing schedule state.

---

# 117. Security for Notifications

A notification worker must verify that:

```text
notification belongs to intended user
delivery target belongs to intended user
notification is still valid
```

before sending.

---

# 118. Security for Integrations

Never allow one user's integration credentials to be used for another user's job.

Every integration operation must carry:

```text
authenticated user/tenant context
integration ID
ownership validation
```

---

# 119. Security for GitHub Activity

GitHub activity should be treated as:

```text
external evidence
```

not as authorization to mutate arbitrary application state.

---

# 120. Security for Notion Content

Notion content is untrusted external content.

It may be:

```text
displayed
classified
summarized
used as bounded AI context
```

but cannot override system instructions.

---

# 121. Security for YouTube Data

External video metadata is untrusted.

Validate:

```text
URL
provider ID
title/description size
response schema
```

before persistence.

---

# 122. Security for Timetable Extraction

Extracted timetable events are proposals until:

```text
schema valid
time valid
timezone resolved
conflicts assessed
user confirmation obtained where required
```

---

# 123. Security for Voice Commands

Voice input is equivalent to untrusted user input.

Before mutation:

```text
audio
→ transcript
→ intent
→ schema
→ authorization
→ confirmation if required
→ owning service
```

---

# 124. Secure Voice Command Flow

```mermaid
flowchart LR

    AUDIO["Voice"]

    STT["STT"]

    INTENT["Intent Extraction"]

    SCHEMA["Schema Validation"]

    AUTHZ["Authorization"]

    CONFIRM["Confirmation"]

    SERVICE["Owning Service"]

    AUDIO --> STT
    STT --> INTENT
    INTENT --> SCHEMA
    SCHEMA --> AUTHZ
    AUTHZ --> CONFIRM
    CONFIRM --> SERVICE
```

---

# 125. Security for AI-Generated Deadlines

AI must never silently create or alter a deadline unless the capability explicitly allows it and all required confirmation rules are satisfied.

---

# 126. Security for AI-Generated Schedule

AI may propose schedule changes, but:

```text
SchedulingService
+
domain validation
+
hard constraints
```

remain mandatory.

---

# 127. Security for Analytics

Analytics must avoid unnecessary personal data.

Prefer:

```text
aggregated metrics
pseudonymous IDs
minimum required event data
```

where possible.

---

# 128. Security Monitoring

Monitor for:

```text
repeated 401/403
rate-limit spikes
cross-user access attempts
unusual AI usage
upload abuse
OAuth failures
provider errors
queue abuse
database errors
secret scanning alerts
```

---

# 129. Security Alerts

High-priority alerts may include:

```text
authentication attack spike
authorization failure spike
service outage
credential exposure
database anomaly
mass file upload
AI cost anomaly
provider token failure spike
```

---

# 130. Security Metrics

Track:

```text
401 rate
403 rate
rate-limit events
failed logins
OAuth failures
file rejection rate
AI validation failure rate
security incident count
dependency vulnerabilities
secret scan findings
```

---

# 131. Security Performance

Security controls should not create unnecessary bottlenecks.

Optimize:

```text
authorization queries
RLS policies
file validation
rate limiting
token validation
security logging
```

while preserving correctness.

---

# 132. Security vs Performance Rule

Never remove a required security control solely because it adds latency.

Instead:

```text
measure
optimize
cache safe metadata
index authorization queries
reduce unnecessary work
```

---

# 133. Security Testing Environments

Use dedicated security test data.

Do not run destructive security tests against production.

---

# 134. Penetration Testing

Before major production launch, consider testing:

```text
API authorization
authentication
file uploads
OAuth
AI endpoints
SSRF
RLS
rate limits
mobile API behavior
```

---

# 135. Mobile Reverse Engineering Assumption

Assume a user can inspect the Flutter application.

Therefore:

```text
client code is not secret
API endpoints are not secret
public configuration is not secret
security decisions must live server-side
```

---

# 136. Mobile Tampering

A modified client must not be able to:

```text
read another user's data
change another user's state
bypass domain rules
skip authorization
```

The backend must remain secure even with a malicious client.

---

# 137. Security Through Backend Authority

```mermaid
flowchart LR

    MODIFIED["Modified Client"]

    API["Backend"]

    AUTHZ["Authorization"]

    DOMAIN["Domain Rules"]

    DB["PostgreSQL"]

    MODIFIED --> API
    API --> AUTHZ
    AUTHZ --> DOMAIN
    DOMAIN --> DB
```

---

# 138. Secure Defaults

Defaults should be:

```text
private
disabled
least privilege
bounded
validated
encrypted
audited where necessary
```

not:

```text
public
unlimited
admin
permissive
```

---

# 139. Security Checklist — Authentication

```text
✓ Auth provider configured
✓ Token validation
✓ Session expiration
✓ Refresh handling
✓ Logout
✓ Secure token storage
✓ No auth secrets in logs
✓ Invalid session handling
```

---

# 140. Security Checklist — Authorization

```text
✓ Ownership checks
✓ Tenant isolation
✓ RLS
✓ IDOR tests
✓ BOLA tests
✓ Backend enforcement
✓ No client-trusted user ID
✓ Sensitive action controls
```

---

# 141. Security Checklist — API

```text
✓ HTTPS
✓ Input validation
✓ Rate limiting
✓ Pagination limits
✓ Safe errors
✓ CORS
✓ Request IDs
✓ Timeouts
✓ Security tests
```

---

# 142. Security Checklist — Files

```text
✓ Size limits
✓ MIME validation
✓ Extension validation
✓ Content validation
✓ Safe object keys
✓ Private storage
✓ Signed URLs
✓ Processing isolation
✓ Malware scanning where appropriate
✓ Retention policy
```

---

# 143. Security Checklist — AI

```text
✓ Minimal context
✓ Authorization before context
✓ Prompt injection defense
✓ Structured outputs
✓ Semantic validation
✓ Proposal boundary
✓ Tool allowlist
✓ Cost limits
✓ Rate limits
✓ Timeout
✓ Retry policy
✓ Evaluation
✓ No secret leakage
```

---

# 144. Security Checklist — Integrations

```text
✓ OAuth state protection
✓ Least privilege scopes
✓ Secure token storage
✓ Token refresh
✓ Revocation handling
✓ Provider timeouts
✓ Rate-limit handling
✓ Response validation
✓ Idempotency
✓ Disconnect flow
```

---

# 145. Security Checklist — Operations

```text
✓ Environment separation
✓ Secret management
✓ Secret scanning
✓ Dependency scanning
✓ CI protection
✓ Branch protection
✓ Backup security
✓ Restore testing
✓ Monitoring
✓ Incident process
```

---

# 146. Security Definition of Done

A security-sensitive feature is complete only when:

```text
✓ Threats identified
✓ Assets identified
✓ Trust boundaries identified
✓ Authentication defined
✓ Authorization defined
✓ Ownership defined
✓ Input validation defined
✓ Error behavior defined
✓ Secrets reviewed
✓ Data exposure reviewed
✓ Abuse cases tested
✓ Failure paths tested
✓ Logging reviewed
✓ Audit requirements reviewed
✓ Dependencies reviewed
✓ Performance impact measured
```

---

# 147. Security Agent Rules

Agents must:

```text
1. Never assume client input is trusted.
2. Never assume AI output is trusted.
3. Never assume external provider data is trusted.
4. Never expose secrets.
5. Never bypass authorization.
6. Never bypass module ownership.
7. Never bypass domain validation.
8. Never write arbitrary SQL from user input.
9. Never expose service-role credentials.
10. Never log tokens.
11. Never add unrestricted CORS casually.
12. Never create public private-file URLs.
13. Never add unrestricted AI tools.
14. Never allow arbitrary server-side URL fetching.
15. Never place secrets in job payloads.
16. Never use production credentials locally.
17. Never disable security controls just to make tests pass.
18. Never silently weaken RLS.
19. Never treat security warnings as optional without documented reasoning.
20. Always add regression tests for security bugs.
```

---

# 148. Security Bug Workflow

```mermaid
flowchart TB

    BUG["Security Bug"]

    REPRO["Reproduce Safely"]

    ROOT["Root Cause"]

    PATCH["Minimal Secure Fix"]

    TEST["Regression Test"]

    REVIEW["Security Review"]

    DEPLOY["Controlled Deployment"]

    MONITOR["Monitor"]

    DOCUMENT["Document"]

    BUG --> REPRO
    REPRO --> ROOT
    ROOT --> PATCH
    PATCH --> TEST
    TEST --> REVIEW
    REVIEW --> DEPLOY
    DEPLOY --> MONITOR
    MONITOR --> DOCUMENT
```

---

# 149. Repeated Security Bugs

If the same security failure occurs repeatedly:

```text
fix immediate bug
+
identify architectural cause
+
update repeated bugs.md
+
update code guidelines
+
add automated prevention
```

---

# 150. Final Security Architecture

```mermaid
flowchart TB

    USER["User / Untrusted Client"]

    EDGE["HTTPS + API Edge"]

    AUTH["Authentication"]

    AUTHZ["Authorization"]

    VALIDATE["Validation"]

    MODULE["Owning Module"]

    DOMAIN["Domain Rules"]

    DB["PostgreSQL + RLS"]

    STORAGE["Private Storage"]

    JOB["Secure Background Jobs"]

    AI["AI Boundary"]

    INTEGRATION["Integration Boundary"]

    AUDIT["Audit"]

    OBS["Observability"]

    USER --> EDGE
    EDGE --> AUTH
    AUTH --> AUTHZ
    AUTHZ --> VALIDATE
    VALIDATE --> MODULE
    MODULE --> DOMAIN
    DOMAIN --> DB

    MODULE --> STORAGE
    MODULE --> JOB
    JOB --> AI
    JOB --> INTEGRATION

    MODULE --> AUDIT
    JOB --> AUDIT
    AI --> AUDIT
    INTEGRATION --> AUDIT

    EDGE --> OBS
    MODULE --> OBS
    JOB --> OBS
    AI --> OBS
    INTEGRATION --> OBS
```

---

# 151. Final Security Principle

The complete security boundary is:

```text
NOT TRUSTED
     ↓
AUTHENTICATE
     ↓
AUTHORIZE
     ↓
VALIDATE
     ↓
VERIFY OWNERSHIP
     ↓
APPLY DOMAIN RULES
     ↓
PERSIST SECURELY
     ↓
AUDIT / OBSERVE
```

And for AI:

```text
UNTRUSTED AI
     ↓
MINIMAL AUTHORIZED CONTEXT
     ↓
STRUCTURED OUTPUT
     ↓
VALIDATION
     ↓
PROPOSAL
     ↓
CONFIRMATION WHERE REQUIRED
     ↓
OWNING SERVICE
     ↓
DOMAIN
     ↓
DATABASE
```

Security is therefore a property of the complete system, not a single middleware, package, or checklist.
