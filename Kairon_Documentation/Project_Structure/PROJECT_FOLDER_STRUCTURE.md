# KYRON — Project Folder Structure & Progressive Repository Architecture

**Status:** Implementation baseline  
**Purpose:** Define how the Kyron repository grows from a minimal Day-1 Flutter project into the full production architecture without prematurely creating unnecessary folders, files, infrastructure, or abstractions.

---

## 1. Purpose and governing rules

This document is the implementation companion to:

1. `docs/IDEA.md`
2. `docs/PLANNING.md`
3. `docs/ARCHITECTURE.md`
4. `docs/DATABASE_SCHEMA.md`
5. `docs/API_SPECIFICATION.md`
6. `docs/CODE_GUIDELINES.md`
7. `docs/architecture/01–19`
9. `.agents/workflow.md`
10. `.agents/memory.md`

The repository structure must **grow with the product**.

### Core rule

> Do not create a folder, file, service, package, infrastructure component, or abstraction merely because the final architecture contains one.

Create it when the corresponding implementation phase actually requires it.

### Frozen architectural principles

- Flutter is the mobile client.
- FastAPI is the backend.
- PostgreSQL/Supabase is the source of truth.
- The backend owns critical business rules.
- The scheduler is authoritative for schedule decisions.
- LLM/AI output is untrusted and never becomes a direct source of critical state.
- n8n is an automation/integration layer, not the core business engine.
- Modular monolith first.
- Redis/Kafka/etc. are **not Day-1 requirements**.
- Docker is introduced where it provides a concrete development/deployment benefit.
- APK is the initial mobile release artifact; GitHub Releases are the initial distribution mechanism.
- The repository uses `feature/* → test → dev → main`.
- Agents must preserve existing architecture and avoid duplicate structures.

---

# 2. Repository naming conventions

## 2.1 Root directories

Use lowercase, descriptive directory names:

```text
mobile/
backend/
supabase/
docs/
tests/
scripts/
```

Infrastructure/tooling directories use their conventional names:

```text
.github/
```

## 2.2 Flutter naming

Use Dart conventions:

```text
snake_case.dart
```

Examples:

```text
task_card.dart
task_controller.dart
api_client.dart
app_theme.dart
```

Classes:

```dart
TaskCard
TaskController
ApiClient
AppTheme
```

## 2.3 Python naming

Use:

```text
snake_case.py
```

Classes:

```python
TaskService
TaskRepository
ScheduleService
```

## 2.4 Documentation

Stable major documents use uppercase names:

```text
IDEA.md
PLANNING.md
ARCHITECTURE.md
DATABASE_SCHEMA.md
API_SPECIFICATION.md
CODE_GUIDELINES.md
```

Detailed numbered architecture documents use lowercase descriptive names:

```text
01-system-context.md
02-high-level-system-architecture.md
...
```

## 2.5 Feature names

Use lowercase `snake_case`:

```text
weekly_targets/
roadmaps/
notifications/
integrations/
```

---

# 3. Phase 0 — Existing project documentation 

Before application implementation, the repository contains the already-prepared planning/architecture and agent system.

Target:

```text
kairon/
├
├── docs/
├── AGENTS.md
├── context.md
├── repeated bugs.md
└── README.md
```


Do not recreate agents manually if the prepared package is being installed.


### Documentation target

```text
docs/
├── IDEA.md
├── PLANNING.md
├── ARCHITECTURE.md
├── DATABASE_SCHEMA.md
├── API_SPECIFICATION.md
├── CODE_GUIDELINES.md
├── architecture/
└── design/
```

Do not create additional documentation categories unless a real requirement appears.

---

# 4. Phase 1 — Day-1 Flutter bootstrap

This is intentionally minimal.

## Target

```text
kairon/
├
├── docs/
├── mobile/
│   ├── android/
│   ├── ios/
│   ├── web/
│   ├── lib/
│   │   └── main.dart
│   ├── test/
│   ├── pubspec.yaml
│   ├── analysis_options.yaml
│   └── ...
├── README.md
├── context.md
├── repeated bugs.md
└── .gitignore
```

The Flutter-generated files are created by Flutter. Do not manually reproduce them.

## Creation command

From the repository root:

```powershell
flutter create mobile --project-name kyron
```

Verify:

```powershell
cd mobile
flutter doctor
flutter run
```

Then return to the repository root:

```powershell
cd ..
git status
```

## Do not create yet

Do NOT create:

```text
backend/
supabase/
.github/
tests/e2e/
tests/performance/
Redis
Kafka
Celery
worker services
AI provider infrastructure
Google integration infrastructure
```

unless the bootstrap phase specifically requires them.

---

# 5. Phase 2 — Flutter foundation

Once the untouched Flutter app is verified, introduce only the application-wide Flutter foundation.

Target:

```text
mobile/
├── lib/
│   ├── main.dart
│   └── core/
│       ├── config/
│       ├── constants/
│       ├── errors/
│       ├── routing/
│       ├── storage/
│       ├── theme/
│       └── utilities/
├── test/
│   └── core/
└── ...
```

Initially create only directories that are immediately needed.

### Recommended initial files

```text
mobile/lib/core/
├── config/
│   └── app_config.dart
├── constants/
│   └── app_constants.dart
├── errors/
│   └── app_exception.dart
├── routing/
│   └── app_router.dart
├── theme/
│   ├── app_theme.dart
│   ├── app_colors.dart
│   └── app_typography.dart
└── utilities/
    └── date_time_utils.dart
```

Do not create empty placeholder files simply to make the tree look complete.

### PowerShell creation example

```powershell
cd mobile

mkdir lib\core
mkdir lib\core\config
mkdir lib\core\constants
mkdir lib\core\errors
mkdir lib\core\routing
mkdir lib\core\theme
mkdir lib\core\utilities

New-Item lib\core\config\app_config.dart -ItemType File
New-Item lib\core\constants\app_constants.dart -ItemType File
New-Item lib\core\errors\app_exception.dart -ItemType File
New-Item lib\core\routing\app_router.dart -ItemType File
New-Item lib\core\theme\app_theme.dart -ItemType File
New-Item lib\core\theme\app_colors.dart -ItemType File
New-Item lib\core\theme\app_typography.dart -ItemType File
New-Item lib\core\utilities\date_time_utils.dart -ItemType File
```

### Linux/macOS equivalent

```bash
mkdir -p mobile/lib/core/{config,constants,errors,routing,theme,utilities}

touch mobile/lib/core/config/app_config.dart
touch mobile/lib/core/constants/app_constants.dart
touch mobile/lib/core/errors/app_exception.dart
touch mobile/lib/core/routing/app_router.dart
touch mobile/lib/core/theme/app_theme.dart
touch mobile/lib/core/theme/app_colors.dart
touch mobile/lib/core/theme/app_typography.dart
touch mobile/lib/core/utilities/date_time_utils.dart
```

---

# 6. Phase 3 — First UI / Stitch implementation

The UI/UX agent begins introducing feature folders only as screens are implemented.

For example, if the first screen is onboarding/auth:

```text
mobile/lib/features/
└── auth/
    └── presentation/
        ├── screens/
        └── widgets/
```

If the first screen is dashboard:

```text
mobile/lib/features/
└── dashboard/
    └── presentation/
        ├── screens/
        └── widgets/
```

Do not create every feature folder before its first implementation.

### Feature creation pattern

```powershell
mkdir mobile\lib\features\<feature>
mkdir mobile\lib\features\<feature>\presentation
mkdir mobile\lib\features\<feature>\presentation\screens
mkdir mobile\lib\features\<feature>\presentation\widgets
```

Example:

```powershell
mkdir mobile\lib\features\auth
mkdir mobile\lib\features\auth\presentation
mkdir mobile\lib\features\auth\presentation\screens
mkdir mobile\lib\features\auth\presentation\widgets
```

The Stitch-to-Flutter workflow must preserve the approved visual design rather than redesigning it during conversion.

---

# 7. Phase 4 — Authentication and backend foundation

When real authentication is introduced, the repository grows to:

```text
kyron/
├── mobile/
├── backend/
├── supabase/
└── ...
```

## Backend minimum structure

```text
backend/
├── app/
│   ├── api/
│   │   └── routes/
│   ├── core/
│   ├── domain/
│   ├── services/
│   ├── repositories/
│   └── main.py
├── tests/
├── migrations/
├── scripts/
├── requirements.txt
├── pyproject.toml
├── .env.example
├── Dockerfile
└── README.md
```

Initially, do not create every domain directory.

For authentication, create only what authentication requires.

Example:

```text
backend/app/
├── api/
│   └── routes/
│       └── auth.py
├── core/
│   ├── config.py
│   └── security.py
├── domain/
│   └── auth/
├── services/
│   └── auth_service.py
├── repositories/
│   └── auth_repository.py
└── main.py
```

Exact implementation should follow the API specification and existing backend architecture rather than inventing a parallel pattern.

---

# 8. Phase 5 — Database foundation

When the first persistent feature requires PostgreSQL/Supabase:

```text
supabase/
├── migrations/
├── seed/
└── config.toml
```

Creation:

```powershell
mkdir supabase
mkdir supabase\migrations
mkdir supabase\seed
New-Item supabase\config.toml -ItemType File
```

Linux/macOS:

```bash
mkdir -p supabase/migrations supabase/seed
touch supabase/config.toml
```

The database agent owns migrations, constraints, indexes, RLS, and schema evolution.

Never create random SQL files elsewhere.

---

# 9. Phase 6 — Data-aware Flutter features

Once a feature needs API/database persistence, its Flutter structure can grow from:

```text
feature/
└── presentation/
```

to:

```text
feature/
├── data/
│   ├── datasources/
│   ├── models/
│   └── repositories/
├── domain/
│   ├── entities/
│   └── repositories/
└── presentation/
    ├── controllers/
    ├── screens/
    └── widgets/
```

This is introduced **per feature**, not globally on Day 1.

Example:

```text
features/tasks/
├── data/
│   ├── datasources/
│   │   └── task_remote_datasource.dart
│   ├── models/
│   │   └── task_model.dart
│   └── repositories/
│       └── task_repository_impl.dart
├── domain/
│   ├── entities/
│   │   └── task.dart
│   └── repositories/
│       └── task_repository.dart
└── presentation/
    ├── controllers/
    │   └── task_controller.dart
    ├── screens/
    │   ├── tasks_screen.dart
    │   └── task_detail_screen.dart
    └── widgets/
        ├── task_card.dart
        └── task_progress.dart
```

Only create a layer when it has a real responsibility.

---

# 10. Phase 7 — Core product modules

As the product grows, the feature tree gradually becomes:

```text
mobile/lib/features/
├── auth/
├── profile/
├── dashboard/
├── goals/
├── roadmaps/
├── resources/
├── tasks/
├── schedule/
├── calendar/
├── weekly_targets/
├── progress/
├── notifications/
├── ai/
├── integrations/
└── settings/
```

Creation command when these features are actually started:

```powershell
mkdir mobile\lib\features\auth
mkdir mobile\lib\features\profile
mkdir mobile\lib\features\dashboard
mkdir mobile\lib\features\goals
mkdir mobile\lib\features\roadmaps
mkdir mobile\lib\features\resources
mkdir mobile\lib\features\tasks
mkdir mobile\lib\features\schedule
mkdir mobile\lib\features\calendar
mkdir mobile\lib\features\weekly_targets
mkdir mobile\lib\features\progress
mkdir mobile\lib\features\notifications
mkdir mobile\lib\features\ai
mkdir mobile\lib\features\integrations
mkdir mobile\lib\features\settings
```

Do this progressively as implementation reaches each module.

---

# 11. Phase 8 — Shared Flutter layer

Only when multiple features genuinely share components:

```text
mobile/lib/shared/
├── widgets/
├── models/
├── extensions/
└── utilities/
```

Example:

```text
mobile/lib/shared/widgets/
├── app_button.dart
├── app_card.dart
├── app_loading.dart
├── app_error_view.dart
└── empty_state.dart
```

### Important rule

A widget used by only one feature stays inside that feature.

Move it to `shared/` only when there is a demonstrated cross-feature reuse case.

---

# 12. Phase 9 — API and networking foundation

When real API consumption begins:

```text
mobile/lib/core/networking/
├── api_client.dart
├── api_response.dart
├── auth_interceptor.dart
└── network_info.dart
```

Creation:

```powershell
mkdir mobile\lib\core\networking

New-Item mobile\lib\core\networking\api_client.dart -ItemType File
New-Item mobile\lib\core\networking\api_response.dart -ItemType File
New-Item mobile\lib\core\networking\auth_interceptor.dart -ItemType File
New-Item mobile\lib\core\networking\network_info.dart -ItemType File
```

The API client is centralized.

Feature code must not independently implement arbitrary HTTP clients.

---

# 13. Phase 10 — Offline-first capability

Offline functionality is introduced only when the corresponding feature requires it.

Then:

```text
mobile/lib/core/storage/
├── local_storage.dart
├── secure_storage.dart
└── cache_manager.dart
```

And, where required by the synchronization architecture:

```text
feature/data/
├── datasources/
│   ├── local/
│   └── remote/
└── ...
```

Offline synchronization must follow architecture document `18-offline-first-synchronization-and-conflict-resolution-architecture.md`.

Do not invent a second synchronization mechanism inside individual features.

---

# 14. Phase 11 — Notifications

When notifications are implemented:

```text
mobile/lib/features/notifications/
├── data/
├── domain/
└── presentation/
```

The notification feature may depend on:

```text
core/
├── storage/
├── routing/
└── ...
```

and platform notification packages.

Do not create a second notification subsystem elsewhere.

The backend remains responsible for notification intent/orchestration; Flutter handles presentation, local scheduling where defined, token/device interaction, and user-facing behavior according to the notification architecture.

---

# 15. Phase 12 — AI integration

AI is introduced after the core product path exists.

Flutter:

```text
mobile/lib/features/ai/
├── data/
├── domain/
└── presentation/
```

Backend:

```text
backend/app/integrations/
└── ai/
```

AI must not directly mutate critical state.

The safe flow remains:

```text
User
 ↓
Flutter
 ↓
API
 ↓
AI service
 ↓
Structured proposal
 ↓
Validation
 ↓
User confirmation where required
 ↓
Business service
 ↓
Database
```

Never:

```text
Flutter → LLM → Database
```

---

# 16. Phase 13 — External integrations

Only create provider adapters when integration work begins:

```text
backend/app/integrations/
├── google_calendar/
├── github/
├── notion/
├── youtube/
├── fcm/
└── ai/
```

Do not create all provider folders on Day 1.

Provider-specific code stays behind adapters/interfaces.

---

# 17. Phase 14 — Testing growth

Initially:

```text
mobile/test/
backend/tests/
```

As testing expands:

```text
tests/
├── e2e/
├── integration/
├── performance/
├── security/
└── fixtures/
```

Creation:

```powershell
mkdir tests
mkdir tests\e2e
mkdir tests\integration
mkdir tests\performance
mkdir tests\security
mkdir tests\fixtures
```

Do not move ordinary unit tests into this root folder merely to make the structure look centralized.

Unit tests should remain close to their respective application area.

---

# 18. Phase 15 — CI/CD

Only when the project reaches repeatable automated validation:

```text
.github/
└── workflows/
    ├── test.yml
    ├── security.yml
    ├── flutter.yml
    ├── backend.yml
    └── release.yml
```

Creation:

```powershell
mkdir .github
mkdir .github\workflows

New-Item .github\workflows\test.yml -ItemType File
New-Item .github\workflows\security.yml -ItemType File
New-Item .github\workflows\flutter.yml -ItemType File
New-Item .github\workflows\backend.yml -ItemType File
New-Item .github\workflows\release.yml -ItemType File
```

Workflows must not contain secrets.

Secrets belong in the appropriate CI/CD secret store/environment configuration.

---

# 19. Phase 16 — Docker

Docker is introduced when local reproducibility or deployment requires it.

Possible final structure:

```text
docker-compose.yml

backend/
└── Dockerfile
```

Potential services are introduced only when justified.

Do not create:

```text
Kafka
Redis
Celery
RabbitMQ
multiple worker containers
microservices
```

unless a concrete architecture decision and measured requirement justifies them.

The current architecture is a modular monolith.

---

# 20. Phase 17 — Release structure

Initial release:

```text
GitHub
   ↓
main
   ↓
release tag
   ↓
Flutter APK
   ↓
GitHub Release
   ↓
APK artifact
```

The DevOps/release agent owns:

```text
.github/workflows/release.yml
```

and the release process.

The first release target is APK.

Google Play/AAB distribution can be added later without restructuring the entire repository.

---

# 21. Final mature Flutter architecture

Only after the relevant features exist should the Flutter project naturally reach:

```text
mobile/
├── android/
├── ios/
├── web/
├── assets/
│   ├── images/
│   ├── icons/
│   ├── illustrations/
│   └── fonts/
│
├── lib/
│   ├── main.dart
│   │
│   ├── core/
│   │   ├── config/
│   │   ├── constants/
│   │   ├── errors/
│   │   ├── networking/
│   │   ├── routing/
│   │   ├── storage/
│   │   ├── theme/
│   │   └── utilities/
│   │
│   ├── features/
│   │   ├── auth/
│   │   ├── profile/
│   │   ├── dashboard/
│   │   ├── goals/
│   │   ├── roadmaps/
│   │   ├── resources/
│   │   ├── tasks/
│   │   ├── schedule/
│   │   ├── calendar/
│   │   ├── weekly_targets/
│   │   ├── progress/
│   │   ├── notifications/
│   │   ├── ai/
│   │   ├── integrations/
│   │   └── settings/
│   │
│   └── shared/
│       ├── widgets/
│       ├── models/
│       ├── extensions/
│       └── utilities/
│
├── test/
├── integration_test/
├── pubspec.yaml
└── analysis_options.yaml
```

This is the **destination**, not the Day-1 starting point.

---

# 22. Final mature repository

Eventually, when the system genuinely requires everything:

```text
kyron/
│
├── .agents/
│
├── .github/
│   └── workflows/
│
├── docs/
│   ├── architecture/
│   ├── design/
│   ├── IDEA.md
│   ├── PLANNING.md
│   ├── ARCHITECTURE.md
│   ├── DATABASE_SCHEMA.md
│   ├── API_SPECIFICATION.md
│   ├── CODE_GUIDELINES.md
│   └── SECURITY.md
│
├── mobile/
│   ├── android/
│   ├── ios/
│   ├── web/
│   ├── assets/
│   ├── lib/
│   ├── test/
│   ├── integration_test/
│   ├── pubspec.yaml
│   └── analysis_options.yaml
│
├── backend/
│   ├── app/
│   ├── tests/
│   ├── migrations/
│   ├── scripts/
│   ├── Dockerfile
│   ├── requirements.txt
│   └── pyproject.toml
│
├── supabase/
│   ├── migrations/
│   ├── seed/
│   └── config.toml
│
├── tests/
│   ├── e2e/
│   ├── integration/
│   ├── performance/
│   ├── security/
│   └── fixtures/
│
├── scripts/
│   ├── development/
│   ├── testing/
│   └── release/
│
├── docker-compose.yml
├── AGENTS.md
├── README.md
├── CONTRIBUTING.md
├── CHANGELOG.md
├── context.md
├── repeated bugs.md
├── .env.example
└── .gitignore
```

Again: **this tree should emerge naturally. It should not be generated wholesale on Day 1.**

---

# 23. Agent folder-creation protocol

Every agent must follow this sequence:

```text
Requirement
    ↓
Check current repository
    ↓
Check PLANNING.md
    ↓
Check relevant architecture document
    ↓
Check existing folder
    ↓
Determine whether new folder/file is actually required
    ↓
Create minimum structure
    ↓
Implement
    ↓
Test
    ↓
Security/performance review
    ↓
Consistency review
    ↓
Update context.md
    ↓
Git feature branch
```

### Agent must NOT do this

```text
"I know the final architecture, therefore I'll create everything."
```

### Agent should do this

```text
"I need the Tasks feature.
Does Tasks currently exist?
What does the architecture require?
Which files are needed for this implementation?
Create only those."
```

---

# 24. Folder growth decision rule

Use this simple decision tree:

```text
Does the feature require a new responsibility?
        │
        ├── No → keep current structure
        │
        └── Yes
             ↓
Is there an existing appropriate folder?
             │
             ├── Yes → extend it
             │
             └── No
                  ↓
Does architecture explicitly define the boundary?
                  │
                  ├── Yes → create it
                  │
                  └── No
                       ↓
Does creating it represent a genuine architectural need?
                       │
                       ├── Yes → document decision first
                       │
                       └── No → do not create it
```

---

# 25. No unnecessary infrastructure rule

The following are **not part of the initial architecture**:

```text
Kafka
Redis
Celery
RabbitMQ
Kubernetes
microservices
service mesh
event bus
distributed tracing platform
separate AI microservice
separate scheduler microservice
```

They can only be introduced after a real requirement, measurement, or explicit architecture decision.

The initial system is:

```text
Flutter
   ↓
FastAPI modular monolith
   ↓
PostgreSQL / Supabase
```

with external services behind adapters.

---

# 26. Root-level file responsibility

| File | Responsibility |
|---|---|
| `AGENTS.md` | Repository-level agent instructions |
| `README.md` | Human-readable project overview and setup |
| `context.md` | Current implementation context/state for agents |
| `repeated bugs.md` | Recurring bug patterns and permanent fixes |
| `CHANGELOG.md` | Project-level change history |
| `CONTRIBUTING.md` | Contribution/development rules |
| `.env.example` | Names of required environment variables, never secrets |
| `.gitignore` | Repository exclusions |
| `docker-compose.yml` | Local container orchestration when required |

---

# 27. Final implementation principle

Kyron follows:

```text
MINIMAL START
     ↓
REAL REQUIREMENT
     ↓
CREATE MINIMUM STRUCTURE
     ↓
IMPLEMENT
     ↓
TEST
     ↓
INTEGRATE
     ↓
OBSERVE
     ↓
GROW ONLY WHEN JUSTIFIED
     ↓
MATURE ARCHITECTURE
```

Not:

```text
FINAL ARCHITECTURE
     ↓
CREATE 300 FOLDERS
     ↓
CREATE 200 EMPTY FILES
     ↓
START CODING
```

The first approach keeps the repository understandable to both humans and agents, minimizes unnecessary complexity, and preserves the architecture we have already frozen.

---

# 28. Recommended immediate execution

Your immediate sequence should therefore be:

### A. Prepare repository

```powershell
mkdir kyron
cd kyron
```

### B. Put the prepared agent package at root

```text
kyron/
└── .agents/
```

### C. Put the approved documentation at root/docs

```text
kyron/
└── docs/
```

### D. Generate Flutter

```powershell
flutter create mobile --project-name kyron
```

### E. Verify

```powershell
cd mobile
flutter doctor
flutter run
cd ..
```

### F. Commit the clean bootstrap

```powershell
git add .
git commit -m "chore: bootstrap Kyron project"
```

Then development begins through the orchestrator.

---

## 29. Source-of-truth hierarchy for folder decisions

When deciding where a new file belongs:

```text
IDEA.md
   ↓
PLANNING.md
   ↓
ARCHITECTURE.md
   ↓
Relevant A01–A19 document
   ↓
DATABASE_SCHEMA.md / API_SPECIFICATION.md
   ↓
CODE_GUIDELINES.md
   ↓
.agents/AGENT_PROTOCOL.md
   ↓
.agents/memory.md
   ↓
Existing repository structure
   ↓
New folder/file decision
```

**This document does not override the architecture documents.** It operationalizes them into a progressive repository structure.

If a future implementation exposes a genuine architectural contradiction, the agent must stop, report it to the orchestrator, and update the relevant architecture/documentation rather than silently creating a parallel architecture.

---

# 30. Definition of success

The folder architecture is successful when:

- Day 1 remains small.
- Every created folder has a real responsibility.
- Features remain isolated and discoverable.
- Shared code is genuinely shared.
- Flutter does not contain backend business rules.
- Backend does not become a collection of provider-specific hacks.
- Database ownership remains clear.
- AI remains an untrusted intelligence layer.
- Scheduler authority remains intact.
- Agents know where they may work.
- Tests have clear ownership.
- Deployment infrastructure is isolated.
- Documentation remains discoverable.
- The repository can grow without restructuring everything.
- No unnecessary infrastructure is introduced.
- The final mature architecture emerges incrementally.

**North Star:**

> Grow the repository at the same speed as the product—not faster.
