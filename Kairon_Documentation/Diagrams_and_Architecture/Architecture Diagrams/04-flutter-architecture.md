# 04 — Flutter Architecture

## Adaptive Personal Planning System

**Document type:** Architecture — Flutter Client Architecture  
**Diagram ID:** A04  
**Status:** Baseline client architecture  
**Depends on:** `01-system-context.md`, `02-high-level-system-architecture.md`, `03-low-level-backend-architecture.md`, `DESIGN.md`, `UI_FETCHING_AND_IMPLEMENTATION.md`  
**Purpose:** Define the production-grade Flutter application structure, feature boundaries, UI/state/data flow, navigation, API communication, local persistence, offline behavior, design-system enforcement, error handling, testing, security, and Stitch-to-Flutter implementation boundaries.

---

# 1. Purpose

This document defines how the Flutter application is organized internally.

It answers:

> **How does a Stitch-designed screen become a maintainable Flutter feature, how does UI state reach the backend, and where does every frontend responsibility belong?**

The Flutter client is a presentation and interaction layer.

It must not become a second backend.

The client may:

- render UI
- collect user input
- maintain transient UI state
- maintain session state
- perform safe client-side validation
- cache approved data
- support intentional offline behavior
- call the backend
- display backend results
- display scheduler results
- display AI proposals
- handle local notifications

The client must not:

- contain server secrets
- directly access PostgreSQL
- contain the authoritative scheduler
- bypass backend authorization
- embed private AI provider credentials
- implement duplicated backend business rules
- silently alter authoritative product state

---

# 2. Architectural Style

The Flutter application uses a:

> **Feature-oriented, layered Flutter architecture with shared core infrastructure and strict feature boundaries.**

Conceptually:

```text
Flutter Application
│
├── Core
│   ├── Configuration
│   ├── Networking
│   ├── Authentication
│   ├── Routing
│   ├── Error Handling
│   ├── Storage
│   ├── Notifications
│   ├── Theme / Design System
│   └── Utilities
│
├── Shared
│   ├── UI Components
│   ├── Models / Shared Types
│   └── Reusable Widgets
│
└── Features
    ├── Onboarding
    ├── Authentication
    ├── Dashboard
    ├── Goals
    ├── Roadmaps
    ├── Resources
    ├── Tasks
    ├── Calendar
    ├── Schedule
    ├── Progress
    ├── Notifications
    ├── AI
    ├── Timetable Import
    └── Settings / Profile
```

Feature-oriented organization is preferred over organizing the entire application only by technical type.

Avoid a structure such as:

```text
all_screens/
all_buttons/
all_services/
all_models/
```

because it makes feature ownership difficult to understand.

---

# 3. High-Level Flutter Architecture

```mermaid
flowchart TB

    USER["User"]

    subgraph FLUTTER["Flutter Application"]
        direction TB

        subgraph PRESENTATION["Presentation Layer"]
            direction LR

            SCREENS["Screens / Pages"]
            WIDGETS["Feature Widgets"]
            SHARED_UI["Shared Design System"]
            NAV["Navigation / Routing"]
        end

        subgraph STATE["State Layer"]
            direction LR

            SESSION_STATE["Session State"]
            FEATURE_STATE["Feature State"]
            UI_STATE["Transient UI State"]
            SYNC_STATE["Sync / Offline State"]
        end

        subgraph APPLICATION["Client Application Layer"]
            direction LR

            USE_CASES["Client Use Cases / Controllers"]
            MAPPERS["DTO ↔ UI Model Mapping"]
        end

        subgraph DATA["Client Data Layer"]
            direction LR

            REPOSITORIES["Feature Repositories"]
            API["API Client"]
            LOCAL["Local Storage / Cache"]
        end

        subgraph CORE["Core Infrastructure"]
            direction LR

            AUTH["Auth Manager"]
            CONFIG["Configuration"]
            ERRORS["Error Handling"]
            NOTIFICATIONS["Notification Manager"]
            ANALYTICS["Client Observability"]
        end
    end

    BACKEND["FastAPI Backend"]
    AUTH_PROVIDER["Supabase Auth"]
    STORAGE["Approved File Storage"]
    FCM["FCM / Notification Provider"]

    USER --> SCREENS

    SCREENS --> WIDGETS
    WIDGETS --> SHARED_UI
    SCREENS --> NAV

    SCREENS --> FEATURE_STATE
    WIDGETS --> FEATURE_STATE
    SESSION_STATE --> SCREENS
    SYNC_STATE --> SCREENS

    FEATURE_STATE --> USE_CASES
    SESSION_STATE --> USE_CASES

    USE_CASES --> REPOSITORIES
    USE_CASES --> MAPPERS

    REPOSITORIES --> API
    REPOSITORIES --> LOCAL

    AUTH --> AUTH_PROVIDER
    API --> BACKEND
    API --> ERRORS
    LOCAL --> SYNC_STATE

    NOTIFICATIONS --> FCM

    CONFIG --> API
    CONFIG --> AUTH
    ANALYTICS -.-> SCREENS
    ANALYTICS -.-> USE_CASES
```

---

# 4. Architectural Layers

The client uses these conceptual layers:

```text
1. Presentation
2. State
3. Client Application / Use Cases
4. Repository / Data
5. Core Infrastructure
6. External Backend / Providers
```

The dependency direction is:

```text
Presentation
      ↓
State
      ↓
Application
      ↓
Repository
      ↓
API / Local Data
      ↓
External Systems
```

Core infrastructure is injected into the appropriate layers rather than imported everywhere indiscriminately.

---

# 5. Presentation Layer

The presentation layer contains:

```text
Screens
Pages
Feature Widgets
Shared Components
Navigation
Design System
```

Presentation code is responsible for rendering state.

It should not directly perform:

```text
HTTP requests
SQL operations
scheduler calculations
OAuth token manipulation
provider SDK orchestration
```

---

# 6. Screens

A screen represents a user-facing application surface.

Examples:

```text
Splash / Session Resolution
Onboarding
Authentication
Dashboard
Goals
Goal Details
Roadmaps
Roadmap Details
Resources
Tasks
Calendar
Daily Schedule
Weekly Schedule
Progress
Notifications
AI Assistant
Timetable Import
Profile
Settings
```

The exact screen inventory is governed by the product/UI documentation.

---

# 7. Screen Responsibility

A screen should primarily:

```text
compose widgets
observe state
trigger user actions
handle navigation
display loading/error/empty/success states
```

A screen should not become a large business-logic container.

Bad:

```text
Screen
 ↓
HTTP request
 ↓
JSON parsing
 ↓
Database logic
 ↓
Scheduler logic
 ↓
UI rendering
```

Preferred:

```text
Screen
 ↓
Feature Controller / State
 ↓
Use Case
 ↓
Repository
 ↓
API
```

---

# 8. Feature Widgets

Feature widgets are components specific to a feature.

Examples:

```text
GoalCard
TaskCard
ScheduleBlock
RoadmapProgress
WeeklyTargetCard
ResourceCard
ProgressSummary
```

A feature widget should remain focused.

If a widget contains unrelated business behavior, extract that behavior into the appropriate application/state layer.

---

# 9. Shared Design System

All screens must consume the centralized design system.

The design system is the source for:

```text
Colors
Typography
Spacing
Radius
Elevation
Buttons
Inputs
Cards
Tabs
Navigation
Icons
Animations
States
```

No screen should invent its own colors or typography without an explicit design-system change.

---

# 10. Final Product Palette

The application palette defined by the product design must remain centralized.

```text
Canvas / App Background
#FAF8F4

Surface
#FFFEFC

Elevated Surface
#EEE9E0

Divider / Muted
#C9B89D

Primary Text
#171513

Secondary Text
#3A2E27

Primary Accent
#C97B4A

Success / Completed
#7A9E7E

Dark Mode Canvas
#171513

Dark Mode Surface
#1E1B19
#262220
```

These values must not be redefined independently inside individual screens.

Create semantic theme tokens instead.

Example concept:

```text
AppColors.background
AppColors.surface
AppColors.elevatedSurface
AppColors.divider
AppColors.primaryText
AppColors.secondaryText
AppColors.primaryAccent
AppColors.success
```

---

# 11. Typography

Typography must be centralized in the Flutter theme.

The exact selected Google Fonts family is defined by the approved `DESIGN.md`.

Screens must use semantic text styles rather than arbitrary font declarations.

Example:

```text
display
headline
title
body
label
caption
```

Avoid:

```dart
TextStyle(
  fontSize: 17,
  fontWeight: FontWeight.w600,
)
```

repeated throughout the application.

Prefer:

```dart
Theme.of(context).textTheme.titleMedium
```

or an approved design-system token.

This prevents typography drift between Stitch-derived screens.

---

# 12. Stitch → Flutter Principle

Stitch is the visual source for generated UI screens.

The implementation process is:

```text
Google Stitch
      ↓
Stitch MCP
      ↓
Antigravity
      ↓
HTML / CSS Reference
      ↓
UI Analysis
      ↓
Flutter Widget Tree
      ↓
Flutter Theme / Design Tokens
      ↓
Flutter Implementation
      ↓
Visual Comparison
      ↓
Validation
```

The HTML/CSS output is a **reference implementation**, not production Flutter code.

Do not attempt to embed the HTML page into Flutter merely to preserve appearance.

The target is native Flutter UI that visually reproduces the approved design.

---

# 13. Stitch Conversion Rule

When converting a Stitch screen:

```text
Do not redesign.
Do not simplify visually.
Do not introduce personal styling.
Do not substitute colors casually.
Do not change spacing casually.
Do not remove visual states.
Do not replace animations without reason.
```

The agent should first identify:

```text
Layout hierarchy
Spacing
Typography
Colors
Component states
Responsive behavior
Icons
Assets
Interactions
Animations
```

Then reproduce those characteristics with Flutter.

---

# 14. UI Fidelity Requirement

The goal is:

> **Functional equivalence + visual equivalence.**

The Flutter screen must preserve:

```text
same visual hierarchy
same color roles
same spacing relationships
same typography hierarchy
same component proportions
same alignment
same interaction states
same animation intent
same navigation behavior
```

Pixel-level differences caused by rendering engines are acceptable only where technically unavoidable and should be minimized.

A developer must not intentionally change the design simply because Flutter's defaults are different.

---

# 15. State Architecture

There are four major categories of client state:

```text
Session State
Feature State
UI State
Sync / Offline State
```

---

# 16. Session State

Session state includes:

```text
authenticated user
session status
authentication state
token/session lifecycle
```

It should be centrally accessible.

Individual screens should not independently implement authentication state.

---

# 17. Feature State

Feature state represents data required by a feature.

Examples:

```text
Goals list
Selected goal
Tasks list
Schedule
Roadmap
Progress
Notifications
```

Feature state should have explicit:

```text
initial
loading
success
empty
error
refreshing
offline/stale
```

states where applicable.

---

# 18. UI State

Transient UI state includes:

```text
selected tab
expanded card
dialog visibility
input focus
text field state
animation state
temporary filters
```

Do not persist transient UI state unless there is a deliberate UX reason.

---

# 19. Sync / Offline State

The client must explicitly represent synchronization status when offline support is implemented.

Conceptually:

```text
Online
Offline
Syncing
Synced
Stale
Conflict
Sync Failed
```

Do not pretend locally cached data is current when synchronization has not completed.

---

# 20. Feature State Flow

```mermaid
flowchart LR

    USER["User Action"]
    SCREEN["Screen"]
    STATE["Feature State"]
    USECASE["Use Case / Controller"]
    REPO["Repository"]
    LOCAL["Local Cache"]
    API["API Client"]
    SERVER["FastAPI"]

    USER --> SCREEN
    SCREEN --> STATE
    STATE --> USECASE
    USECASE --> REPO

    REPO --> LOCAL
    REPO --> API

    API --> SERVER
    SERVER --> API
    API --> REPO
    REPO --> LOCAL
    REPO --> STATE
    STATE --> SCREEN
```

The UI observes state rather than directly owning remote-data lifecycle.

---

# 21. Repository Pattern

Repositories provide the feature-facing data boundary.

Example:

```text
GoalRepository
TaskRepository
RoadmapRepository
ResourceRepository
ScheduleRepository
ProgressRepository
NotificationRepository
```

A repository may coordinate:

```text
remote API
local cache
sync state
mapping
```

but should not contain large domain algorithms.

---

# 22. API Client

The API client is centralized.

Responsibilities include:

```text
HTTP methods
base URL
authentication headers
serialization
deserialization
timeouts
request IDs where applicable
common error mapping
response handling
```

Feature code should not repeatedly create HTTP clients.

Bad:

```dart
http.get(...)
```

from many unrelated widgets.

Preferred:

```text
Feature Repository
      ↓
Central API Client
      ↓
FastAPI
```

---

# 23. API Contract

The Flutter implementation must follow `API_SPECIFICATION.md`.

The client should not guess backend behavior.

Before implementing an API call, verify:

```text
HTTP method
path
request schema
response schema
authentication requirement
authorization assumptions
pagination
error codes
idempotency requirements
```

If the backend contract changes, update the contract/documentation before silently changing client behavior.

---

# 24. DTOs and UI Models

Do not automatically use API DTOs as UI state everywhere.

Conceptually:

```text
API JSON
   ↓
DTO
   ↓
Mapper
   ↓
Feature/UI Model
   ↓
Widget
```

This prevents backend representation from tightly coupling the UI.

However, do not create unnecessary duplicate models.

Create a separate UI model only when it provides a meaningful boundary.

---

# 25. Navigation Architecture

Navigation should be centralized.

Conceptually:

```text
AppRouter
    ↓
Route definitions
    ↓
Authenticated / unauthenticated branches
    ↓
Feature screens
```

The application should not scatter raw navigation paths throughout widgets.

Avoid:

```dart
Navigator.push(... hard-coded route ...)
```

repeated throughout the project.

Prefer named/typed routes or the selected routing architecture.

---

# 26. Authentication Navigation

Conceptually:

```text
App Start
   ↓
Session Resolution
   ↓
┌───────────────┬────────────────┐
│ Authenticated │ Unauthenticated│
▼               ▼
Main App       Auth / Onboarding
```

Authentication state changes should update navigation centrally.

A screen should not manually reconstruct the entire authentication flow.

---

# 27. Route Protection

Protected routes should verify application session state.

Conceptually:

```text
Route Request
    ↓
Session Check
    ↓
Authenticated?
  ↙       ↘
Yes       No
 ↓         ↓
Screen    Auth
```

Backend authorization remains authoritative.

Client route guards are UX/security defense-in-depth, not the only security boundary.

---

# 28. Loading States

Every data-driven screen must define loading behavior.

Preferred:

```text
Initial load
    ↓
Skeleton / intentional loading state
    ↓
Content
```

Avoid unnecessary full-screen spinners when the design provides a better loading state.

Loading states must follow the design system.

---

# 29. Empty States

Empty state is not an error.

Examples:

```text
No goals yet
No tasks today
No resources
No schedule
No notifications
```

Each empty state should provide:

```text
clear explanation
appropriate visual hierarchy
primary next action
```

Do not overwhelm users with multiple CTAs.

---

# 30. Error States

Error states should communicate:

```text
What happened
What the user can do
Whether retry is possible
```

Example:

```text
Unable to load your schedule.
[Try Again]
```

Do not expose raw exceptions.

Avoid technical messages such as:

```text
SocketException: Connection reset...
```

---

# 31. Offline States

If cached data exists:

```text
Offline
 ↓
Display cached state
 ↓
Clearly indicate stale/offline status where needed
 ↓
Queue only operations explicitly designed for offline use
```

If no cached data exists:

```text
Offline
 ↓
Useful offline empty/error state
```

Do not silently show fake current information.

---

# 32. Offline Mutation Rule

Not every mutation should automatically be queued offline.

Only operations with explicitly designed synchronization semantics may be queued.

Before adding offline mutation:

```text
Define operation semantics
Define idempotency
Define conflict behavior
Define retry
Define user feedback
```

---

# 33. Notifications

Flutter handles:

```text
permission UX
local notification presentation
push reception
notification navigation
```

The backend remains responsible for notification intent and scheduling where applicable.

A notification tap should route through the centralized navigation system.

---

# 34. Local Storage

Local storage may contain:

```text
session-safe client data
preferences
cached API responses
offline state
drafts where explicitly required
```

Do not store sensitive secrets casually.

Never store:

```text
backend service-role key
AI provider secret
OAuth client secret
database password
```

---

# 35. Secret Management

The Flutter application is an untrusted client environment.

Anything shipped inside the application can potentially be inspected.

Therefore:

```text
No private API keys
No server secrets
No database credentials
No provider secrets
No privileged Supabase key
```

Public configuration is acceptable only when it is genuinely public/client-safe.

---

# 36. API Error Mapping

The API client should map backend errors into application-safe error types.

Conceptually:

```text
HTTP 401
 ↓
UnauthenticatedError

HTTP 403
 ↓
AuthorizationError

HTTP 404
 ↓
NotFoundError

HTTP 409
 ↓
ConflictError

HTTP 422
 ↓
ValidationError

HTTP 429
 ↓
RateLimitError

5xx
 ↓
ServerError

Network failure
 ↓
NetworkError
```

Widgets should not inspect raw HTTP responses repeatedly.

---

# 37. Retry Behavior

Retries should be controlled.

Appropriate candidates:

```text
temporary network failure
safe idempotent GET
known transient provider-related backend response
```

Do not automatically retry:

```text
all POST operations
all mutations
authorization failures
validation errors
```

unless the operation has explicit idempotency semantics.

---

# 38. API Timeouts

The API client must use bounded timeouts.

Never allow a user-facing request to hang indefinitely.

Timeout behavior should produce a user-friendly error state.

---

# 39. Pagination

Large collections should use pagination.

Examples:

```text
Tasks
Resources
Notifications
Activity
Roadmaps
```

Do not load an unlimited dataset into Flutter.

Use:

```text
page
cursor
limit
```

according to the API contract.

---

# 40. Lists

Flutter lists should be optimized.

Use:

```text
ListView.builder
SliverList
lazy loading
pagination
image optimization
```

where appropriate.

Avoid building thousands of widgets simultaneously.

---

# 41. Images and Assets

Use optimized assets.

For remote images:

```text
bounded size
caching
placeholder
error state
```

For local assets:

```text
centralized asset registry
```

Do not duplicate the same image under multiple feature directories.

---

# 42. Icons

Icons must follow the approved design system.

Do not randomly mix:

```text
Material icons
Cupertino icons
third-party icon packs
custom SVGs
```

without a deliberate design decision.

The selected icon family and usage rules are defined in `DESIGN.md`.

---

# 43. Buttons

Buttons must use centralized variants.

Conceptually:

```text
Primary
Secondary
Tertiary / Text
Destructive
Icon Button
```

States must include where applicable:

```text
Default
Pressed
Focused
Disabled
Loading
Hover
```

Mobile-first Flutter does not require hover as a primary interaction state, but desktop/web targets may expose it if those platforms are supported.

Never implement one-off button styling inside a screen.

---

# 44. Cards

Cards should be standardized.

A card may define:

```text
surface
radius
padding
border
elevation
selected state
pressed state
```

Do not create arbitrary card shapes across screens.

The exact values come from the design system.

---

# 45. Tabs

Tabs must use one consistent interaction model.

Define:

```text
selected
unselected
pressed
disabled
```

and preserve:

```text
indicator behavior
spacing
typography
accent usage
```

across all features.

---

# 46. Forms

Forms should provide:

```text
label
input
helper text
validation
error
disabled
focus
submission/loading
```

Validation should be performed:

```text
Client-side
+
Server-side
```

Client validation improves UX.

Server validation protects the system.

---

# 47. Dialogs and Bottom Sheets

Dialogs/sheets should use centralized components.

Use them for:

```text
confirmation
small focused actions
selection
critical destructive confirmation
AI proposal review
```

Do not create custom modal implementations repeatedly.

---

# 48. Animation

Animations should be:

```text
purposeful
short
consistent
interruptible where appropriate
accessible
```

Animations must not delay critical interactions.

Respect reduced-motion/accessibility settings where supported.

---

# 49. UI Accessibility

The Flutter implementation should consider:

```text
semantic labels
touch target size
text scaling
contrast
focus order
screen readers
reduced motion
keyboard navigation where applicable
```

Do not sacrifice accessibility merely to match a visual mockup.

If a Stitch design conflicts with accessibility, document the discrepancy and resolve it deliberately rather than silently creating an inaccessible implementation.

---

# 50. Responsive Behavior

The initial product is mobile-first.

However, the architecture should avoid hardcoding one physical screen size.

Use:

```text
LayoutBuilder
MediaQuery
responsive constraints
flexible layouts
```

where required.

Do not redesign the product for arbitrary desktop layouts unless desktop support is explicitly part of scope.

---

# 51. Theme Architecture

The theme should be centralized:

```text
AppTheme
├── Colors
├── Typography
├── Button Themes
├── Input Themes
├── Card Themes
├── Dialog Themes
├── Navigation Themes
├── Tab Themes
└── Component States
```

Light mode is the default.

Dark/focus mode derives from the approved palette rather than becoming an unrelated second visual identity.

---

# 52. Design Token Rule

Prefer semantic tokens:

```text
background
surface
elevatedSurface
primaryText
secondaryText
accent
success
divider
```

instead of:

```dart
Color(0xFFC97B4A)
```

scattered across source files.

This makes global design changes safe and controlled.

---

# 53. Feature Folder Structure

Recommended conceptual structure:

```text
lib/
├── app/
│   ├── app.dart
│   ├── router/
│   └── bootstrap/
│
├── core/
│   ├── config/
│   ├── network/
│   ├── auth/
│   ├── errors/
│   ├── storage/
│   ├── notifications/
│   ├── theme/
│   ├── accessibility/
│   └── observability/
│
├── shared/
│   ├── widgets/
│   ├── components/
│   ├── models/
│   └── extensions/
│
└── features/
    ├── onboarding/
    ├── auth/
    ├── dashboard/
    ├── goals/
    ├── roadmaps/
    ├── resources/
    ├── tasks/
    ├── calendar/
    ├── schedule/
    ├── progress/
    ├── notifications/
    ├── ai/
    ├── timetable_import/
    └── profile/
```

The exact state-management package can be selected separately.

---

# 54. Feature Internal Structure

A feature should normally follow a small, understandable structure.

Example:

```text
features/tasks/
├── data/
│   ├── task_dto.dart
│   ├── task_repository_impl.dart
│   └── task_remote_source.dart
│
├── domain/
│   ├── task.dart
│   └── task_repository.dart
│
└── presentation/
    ├── task_list_screen.dart
    ├── task_detail_screen.dart
    ├── task_controller.dart
    └── widgets/
        ├── task_card.dart
        └── task_status.dart
```

Do not create folders/files that have no meaningful responsibility.

---

# 55. State Management Selection

The project should use one primary state-management strategy.

Do not mix multiple major state-management frameworks casually.

The chosen solution must support:

```text
reactive state
async states
dependency injection where appropriate
testability
feature isolation
clear lifecycle
```

The final package choice should be recorded before large-scale feature implementation.

---

# 56. Dependency Injection

Services/repositories should be provided through a consistent dependency mechanism.

Avoid creating global mutable service instances throughout widgets.

Conceptually:

```text
App Bootstrap
    ↓
Dependencies
    ↓
Repositories / Services
    ↓
Feature State
    ↓
Screens
```

This improves testing and lifecycle control.

---

# 57. App Bootstrap

Application startup should have an intentional sequence.

Conceptually:

```text
main()
 ↓
Flutter binding
 ↓
configuration
 ↓
logging / observability
 ↓
local storage initialization
 ↓
authentication/session initialization
 ↓
dependency graph
 ↓
notification initialization
 ↓
router
 ↓
App
```

Only perform startup work that is actually required.

Avoid making app startup wait unnecessarily for optional providers.

---

# 58. Startup Failure

If a non-critical startup service fails:

```text
App should continue where safe
```

Example:

```text
Analytics unavailable
    ↓
App still launches
```

If authentication/session resolution is required:

```text
Session unavailable
    ↓
Controlled authentication/recovery state
```

Do not show a blank screen indefinitely.

---

# 59. Authentication Flow

```mermaid
sequenceDiagram

    actor User
    participant UI as Flutter UI
    participant Auth as Auth Manager
    participant Supabase as Supabase Auth
    participant API as FastAPI

    User->>UI: Enter credentials / choose auth method
    UI->>Auth: Authenticate
    Auth->>Supabase: Authentication request
    Supabase-->>Auth: Session / identity
    Auth->>API: Authenticated request
    API-->>Auth: Authorized application response
    Auth-->>UI: Authenticated state
    UI-->>User: Main application
```

The backend remains responsible for validating authenticated identity and authorization.

---

# 60. Feature Request Flow

```mermaid
sequenceDiagram

    actor User
    participant Screen as Flutter Screen
    participant State as Feature State
    participant UseCase as Use Case / Controller
    participant Repo as Repository
    participant API as API Client
    participant Backend as FastAPI

    User->>Screen: Trigger action
    Screen->>State: Dispatch action
    State->>UseCase: Execute use case
    UseCase->>Repo: Request data
    Repo->>API: HTTP request
    API->>Backend: HTTPS
    Backend-->>API: Response
    API-->>Repo: Parsed DTO
    Repo-->>UseCase: Domain/UI model
    UseCase-->>State: New state
    State-->>Screen: Render
    Screen-->>User: Updated UI
```

---

# 61. Offline Read Flow

```text
Screen
 ↓
Feature State
 ↓
Repository
 ↓
Local Cache
 ↓
Cached Data
 ↓
UI
```

If online synchronization is appropriate:

```text
Repository
 ├── Local Cache
 └── Remote API
```

The repository determines how the two sources are reconciled.

---

# 62. Offline Write Flow

Only explicitly supported operations may follow:

```text
User
 ↓
Feature State
 ↓
Repository
 ↓
Local Pending Operation
 ↓
Sync Queue
 ↓
API
 ↓
Server
 ↓
Confirmed
 ↓
Local State Reconciled
```

Conflict handling must be defined before enabling this pattern.

---

# 63. Schedule Screen Flow

```text
Schedule Screen
      ↓
Schedule State
      ↓
Schedule Repository
      ↓
GET Schedule API
      ↓
FastAPI
      ↓
Schedule Service
      ↓
PostgreSQL
      ↓
Schedule Response
      ↓
Flutter
      ↓
Schedule UI
```

If the user requests recalculation:

```text
User
 ↓
Schedule Action
 ↓
Backend Scheduler
 ↓
Validated Schedule
 ↓
Flutter
```

The Flutter client does not independently calculate the authoritative schedule.

---

# 64. AI Screen Flow

```text
AI Screen
 ↓
AI Feature State
 ↓
AI Use Case
 ↓
AI Repository
 ↓
FastAPI AI Endpoint
 ↓
AIService
 ↓
AI Provider
 ↓
Validated AI Result
 ↓
Flutter
 ↓
Proposal UI
 ↓
User Confirmation
 ↓
Application API
```

The AI screen must distinguish:

```text
AI suggestion
```

from:

```text
confirmed application state
```

---

# 65. Stitch Screen Implementation Workflow

For every Stitch-generated screen:

```text
1. Fetch from Stitch MCP
2. Preserve original reference
3. Inspect HTML
4. Inspect CSS
5. Inspect assets
6. Identify design tokens
7. Identify layout hierarchy
8. Identify interactions
9. Identify animations
10. Map elements to Flutter
11. Reuse existing design-system components
12. Implement screen
13. Run Flutter
14. Compare with Stitch
15. Correct visual discrepancies
16. Test interactions
17. Test states
18. Test responsive behavior
19. Remove temporary artifacts
20. Document any unavoidable deviation
```

Do not begin backend integration until the screen is structurally valid and connected to the application's navigation.

---

# 66. Stitch Temporary Assets

Temporary Stitch HTML/CSS/reference assets should not automatically become permanent production assets.

After conversion:

```text
Reference required?
 ├── Yes → Keep in designated design/reference directory
 └── No  → Remove
```

Do not commit:

```text
temporary exports
duplicate screenshots
unused HTML
unused CSS
generated test files
temporary PNGs
debug assets
```

unless they serve a documented purpose.

If a reference asset is required for visual QA, keep it in an intentional location and document it.

---

# 67. Dependency Discipline

When converting Stitch UI:

> **Do not add a Flutter package simply because it makes one visual effect easier.**

Before adding a dependency:

```text
Is it necessary?
Does Flutter already provide the capability?
Is an existing project dependency sufficient?
Does it create maintenance/security risk?
Does it increase build size?
Does it conflict with existing packages?
Is it actively maintained?
```

Prefer native Flutter capabilities where practical.

---

# 68. No Dependency Duplication

Do not install multiple packages for the same responsibility.

Examples:

```text
two routing packages
two state-management frameworks
three icon packages
multiple HTTP clients without reason
multiple animation frameworks
```

Choose one intentional solution per major responsibility.

---

# 69. Build Stability

Every UI change must preserve:

```text
flutter analyze
flutter test
flutter build
```

as appropriate to the project stage.

Dependency changes must be tested for:

```text
version compatibility
Android build
iOS build where applicable
web build if supported
```

Do not leave dependency conflicts for the end of development.

---

# 70. UI Regression Testing

Important screens should have:

```text
widget tests
interaction tests
golden/visual tests where valuable
integration tests
```

Visual comparison is particularly important for Stitch-derived screens.

---

# 71. Visual QA

For a Stitch-derived screen compare:

```text
Canvas/background
Typography
Font family
Font weight
Font size
Line height
Spacing
Margins
Padding
Alignment
Button dimensions
Card dimensions
Borders
Radius
Icons
Icon size
Icon alignment
Accent color
Success color
State colors
Animations
Navigation
```

The comparison must be systematic rather than based only on "looks okay."

---

# 72. Visual Fidelity Gate

A screen is not complete merely because:

```text
flutter run
```

works.

Completion requires:

```text
Build
+
Functional validation
+
Visual validation
+
State validation
+
Navigation validation
+
Accessibility review
```

---

# 73. Screen State Matrix

Each major screen should define:

```text
Initial
Loading
Success
Empty
Error
Refreshing
Offline
Stale
Submitting
Success after mutation
Mutation error
```

Not every state is required for every screen, but every applicable state must be intentionally designed.

---

# 74. Example Task Screen States

```text
Task list loading
Task list populated
No tasks
Task load failure
Task completion pending
Task completed
Task update failure
Offline task list
Refreshing task list
```

Do not implement only the happy path.

---

# 75. Client-Side Validation

Client validation exists for UX.

Examples:

```text
required fields
length
format
obvious ranges
empty input
```

But:

> **Client validation never replaces backend validation.**

A malicious or modified client can bypass Flutter validation.

---

# 76. Security Testing

Flutter security validation should include:

```text
No secrets in source
No secrets in assets
No sensitive logs
Secure token lifecycle
Unauthorized navigation handling
Safe deep links
Safe external URLs
Input handling
Local storage review
Screenshot/privacy behavior where required
```

---

# 77. Logging

Never log sensitive information.

Avoid:

```text
access tokens
refresh tokens
passwords
OAuth credentials
private AI content
private uploaded file contents
```

Debug logging must be disabled or controlled in production.

---

# 78. Client Observability

Production client observability may include:

```text
crash reporting
screen performance
API failures
network failures
important user-safe events
```

Telemetry must respect privacy requirements.

Do not collect unnecessary personal data.

---

# 79. Performance Principles

Avoid:

```text
unnecessary rebuilds
large synchronous JSON transformations on UI thread
huge widget trees
unbounded lists
large images
repeated API calls
duplicate requests
unnecessary animations
blocking startup
```

Prefer:

```text
lazy rendering
pagination
memoization where justified
efficient state updates
image caching
debouncing
background computation when actually needed
```

Measure before optimizing aggressively.

---

# 80. API Request Deduplication

Avoid accidentally triggering the same request multiple times because of:

```text
widget rebuild
navigation rebuild
provider recreation
multiple listeners
```

Network requests should have explicit ownership.

---

# 81. Form Submission

For mutations:

```text
Idle
 ↓
Submitting
 ↓
Success / Error
```

Disable duplicate submissions where appropriate.

Use idempotency when the backend contract requires it.

Do not allow users to accidentally create duplicate records by tapping repeatedly.

---

# 82. Destructive Actions

Destructive operations should use explicit confirmation where appropriate.

Examples:

```text
Delete goal
Delete roadmap
Disconnect integration
Delete resource
Clear schedule
```

The confirmation UI must use the approved design system.

---

# 83. AI Confirmation UX

When AI proposes changes:

```text
AI Proposal
    ↓
Preview
    ↓
User Review
    ↓
Confirm
    ↓
Backend Mutation
```

Avoid:

```text
AI Proposal
    ↓
Automatic destructive mutation
```

for critical state.

---

# 84. Calendar UI Principle

The calendar UI displays authoritative backend schedule state.

User interactions may request:

```text
move
lock
complete
skip
reschedule
```

but the backend remains responsible for validating the resulting schedule.

---

# 85. Task Completion Principle

The Flutter app may send:

```text
complete task
partial completion
skip
update remaining effort
```

The backend decides the authoritative state.

The Flutter UI updates optimistically only when the mutation semantics are safe and rollback behavior is defined.

---

# 86. Optimistic UI

Optimistic updates are allowed when:

```text
operation is low-risk
rollback is clear
backend remains authoritative
```

Examples may include:

```text
toggle local preference
mark simple UI state
```

Use more caution for:

```text
schedule mutations
deadline changes
deletion
integration changes
critical planning state
```

---

# 87. Client/Backend Contract Ownership

The following division must remain clear:

```text
Flutter
= interaction + presentation

FastAPI
= application authority

PostgreSQL
= persistent source of truth

Scheduler
= schedule authority

AI
= assistance / extraction

External providers
= external capabilities
```

---

# 88. Flutter Architecture Dependency Rules

Allowed:

```text
Screen → State
State → Use Case
Use Case → Repository
Repository → API
```

Allowed:

```text
Repository → Local Cache
```

Allowed:

```text
Core Infrastructure → Features
```

through controlled dependency injection.

Avoid:

```text
Widget → PostgreSQL
Widget → AI provider
Widget → Google API
Widget → Scheduler
```

---

# 89. Cross-Feature Communication

Features should communicate through:

```text
shared application state
navigation
domain/application interfaces
repositories
events where justified
```

Avoid direct widget-to-widget coupling.

Bad:

```text
TaskWidget directly mutates GoalWidget
```

Preferred:

```text
Task mutation
 ↓
Backend state
 ↓
Relevant feature refresh/state update
```

---

# 90. Shared Component Rule

Create a shared component when:

```text
same visual behavior appears repeatedly
+
the abstraction has stable semantics
```

Do not create a generic component merely because two widgets have similar code once.

Avoid:

```text
UniversalCardBuilder
UniversalWidget
GenericContainerX
```

with dozens of configuration parameters.

---

# 91. Component Ownership

A component should have one clear owner.

Example:

```text
TaskCard
```

belongs to tasks if its behavior is task-specific.

A component such as:

```text
PrimaryButton
```

belongs to the shared design system.

---

# 92. UI Code Size Rule

The smallest correct implementation is preferred.

Never turn a simple Stitch screen into:

```text
1,000 lines
15 abstraction files
8 helper classes
6 dependencies
```

when a clean:

```text
screen
+
small feature widgets
+
existing design tokens
```

is sufficient.

Code volume is not architectural quality.

---

# 93. Generated Code Review

Stitch-generated or AI-generated Flutter code must be reviewed.

The agent must check:

```text
unused imports
duplicate widgets
duplicate styles
unnecessary dependencies
hard-coded values
bad state ownership
accessibility
performance
security
navigation
responsive behavior
```

Do not blindly commit generated code.

---

# 94. Testing Pyramid

Use an appropriate test mix:

```text
              E2E
             /   \
        Integration
          /       \
      Widget / Feature
        /           \
       Unit Tests
```

Do not attempt to test everything exclusively through E2E tests.

---

# 95. Unit Tests

Useful for:

```text
mappers
validators
formatters
client business helpers
state reducers/notifiers
pure utility logic
```

---

# 96. Widget Tests

Useful for:

```text
button behavior
loading states
error states
empty states
forms
component rendering
navigation triggers
accessibility semantics
```

---

# 97. Integration Tests

Useful for:

```text
authentication flow
feature API flow
schedule flow
task completion
AI proposal confirmation
offline synchronization
```

---

# 98. Visual Tests

For critical Stitch-derived components/screens, golden or equivalent visual regression testing should be considered.

Visual tests should catch unintended changes to:

```text
spacing
colors
typography
component size
alignment
```

---

# 99. Flutter Production Readiness Gate

Before a feature is considered complete:

```text
✓ Stitch/reference inspected
✓ Design tokens reused
✓ No unauthorized visual changes
✓ Screen states implemented
✓ Navigation connected
✓ API contract verified
✓ State ownership clear
✓ Loading/empty/error states handled
✓ Offline behavior considered
✓ Accessibility reviewed
✓ No secrets
✓ Dependencies reviewed
✓ Performance reviewed
✓ Widget tests
✓ Unit tests where applicable
✓ Integration test where applicable
✓ Visual validation
✓ flutter analyze
✓ flutter test
✓ Build validation
✓ Final diff reviewed
✓ context.md updated
✓ Git workflow followed
```

---

# 100. Agent Workflow

An AI agent implementing a Flutter feature must follow:

```text
1. Read IDEA.md
2. Read PLANNING.md
3. Read ARCHITECTURE documents
4. Read DESIGN.md
5. Read UI/Stitch implementation rules
6. Inspect existing Flutter structure
7. Search for reusable components
8. Inspect API contract
9. Identify required state
10. Fetch/inspect Stitch screen if applicable
11. Build the smallest correct Flutter implementation
12. Reuse design-system components
13. Connect navigation
14. Connect backend contract
15. Implement all required UI states
16. Test interactions
17. Run visual comparison
18. Run analyzer/tests/build
19. Review dependencies
20. Review security
21. Review performance
22. Inspect final diff
23. Update context.md
24. Commit feature branch
25. Merge through feature/* → test → dev → main
```

---

# 101. Flutter Anti-Patterns

Avoid:

```text
God Screen
God Provider
God Controller
```

Avoid:

```text
API calls directly from widgets
```

Avoid:

```text
business logic inside build()
```

Avoid:

```text
hard-coded colors everywhere
```

Avoid:

```text
hard-coded API URLs throughout features
```

Avoid:

```text
duplicate components
```

Avoid:

```text
multiple state-management frameworks
```

Avoid:

```text
unnecessary packages
```

Avoid:

```text
unbounded lists
```

Avoid:

```text
silent offline assumptions
```

Avoid:

```text
client-side-only authorization
```

Avoid:

```text
blind optimistic updates
```

---

# 102. Example Feature Architecture — Tasks

```mermaid
flowchart TB

    SCREEN["Task List Screen"]
    DETAIL["Task Detail Screen"]
    WIDGETS["Task Widgets"]

    STATE["Task State"]
    CONTROLLER["Task Controller / Use Cases"]

    REPO["Task Repository"]
    LOCAL["Local Cache"]
    API["API Client"]

    BACKEND["FastAPI Task API"]

    SCREEN --> WIDGETS
    DETAIL --> WIDGETS

    SCREEN --> STATE
    DETAIL --> STATE

    STATE --> CONTROLLER
    CONTROLLER --> REPO

    REPO --> LOCAL
    REPO --> API

    API --> BACKEND

    BACKEND --> API
    API --> REPO
    REPO --> STATE
    STATE --> SCREEN
```

---

# 103. Example Feature Architecture — Schedule

```mermaid
flowchart TB

    UI["Schedule UI"]

    STATE["Schedule State"]

    USECASE["Schedule Use Cases"]

    REPO["Schedule Repository"]

    API["API Client"]

    BACKEND["FastAPI"]

    SCHED["Backend Scheduler"]

    DB[("PostgreSQL")]

    UI --> STATE
    STATE --> USECASE
    USECASE --> REPO
    REPO --> API
    API --> BACKEND
    BACKEND --> SCHED
    SCHED --> DB
    DB --> SCHED
    SCHED --> BACKEND
    BACKEND --> API
    API --> REPO
    REPO --> STATE
    STATE --> UI
```

---

# 104. Example Feature Architecture — AI

```mermaid
flowchart TB

    USER["User"]

    SCREEN["AI Screen"]

    STATE["AI State"]

    USECASE["AI Use Case"]

    REPO["AI Repository"]

    API["API Client"]

    BACKEND["FastAPI AI Endpoint"]

    AISVC["AI Service"]

    PROVIDER["AI Provider"]

    VALIDATOR["Output Validation"]

    CONFIRM["User Confirmation"]

    DOMAIN["Domain Service"]

    DB[("PostgreSQL")]

    USER --> SCREEN
    SCREEN --> STATE
    STATE --> USECASE
    USECASE --> REPO
    REPO --> API
    API --> BACKEND
    BACKEND --> AISVC
    AISVC --> PROVIDER
    PROVIDER --> AISVC
    AISVC --> VALIDATOR
    VALIDATOR --> BACKEND
    BACKEND --> API
    API --> REPO
    REPO --> STATE
    STATE --> SCREEN
    SCREEN --> CONFIRM
    CONFIRM --> DOMAIN
    DOMAIN --> DB
```

---

# 105. App Lifecycle

```mermaid
stateDiagram-v2

    [*] --> Bootstrapping

    Bootstrapping --> ResolvingSession
    ResolvingSession --> Authenticated
    ResolvingSession --> Unauthenticated
    ResolvingSession --> Recovery

    Unauthenticated --> Authenticating
    Authenticating --> Authenticated
    Authenticating --> Unauthenticated

    Authenticated --> AppRunning

    AppRunning --> Offline
    Offline --> Syncing
    Syncing --> AppRunning
    Syncing --> Offline

    AppRunning --> SessionExpired
    SessionExpired --> Authenticating

    AppRunning --> Recovery
    Recovery --> AppRunning

    AppRunning --> [*]
```

---

# 106. Offline State Model

```mermaid
stateDiagram-v2

    [*] --> Unknown

    Unknown --> Online
    Unknown --> Offline

    Online --> Syncing
    Syncing --> Synced
    Syncing --> SyncFailed

    SyncFailed --> Syncing
    SyncFailed --> Offline

    Synced --> Online
    Online --> Offline

    Offline --> Online
    Online --> Stale

    Stale --> Syncing
    Stale --> Offline
```

The exact synchronization state machine may become more detailed when offline persistence is implemented.

---

# 107. Design System Architecture

```mermaid
flowchart TB

    DESIGN["DESIGN.md"]

    TOKENS["Design Tokens"]

    COLORS["Colors"]
    TYPE["Typography"]
    SPACE["Spacing"]
    RADIUS["Radius"]
    ELEVATION["Elevation"]
    MOTION["Motion"]
    ICONS["Icons"]

    COMPONENTS["Shared Components"]

    BUTTONS["Buttons"]
    CARDS["Cards"]
    INPUTS["Inputs"]
    TABS["Tabs"]
    DIALOGS["Dialogs"]
    NAVIGATION["Navigation"]

    SCREENS["Feature Screens"]

    DESIGN --> TOKENS

    TOKENS --> COLORS
    TOKENS --> TYPE
    TOKENS --> SPACE
    TOKENS --> RADIUS
    TOKENS --> ELEVATION
    TOKENS --> MOTION
    TOKENS --> ICONS

    TOKENS --> COMPONENTS

    COMPONENTS --> BUTTONS
    COMPONENTS --> CARDS
    COMPONENTS --> INPUTS
    COMPONENTS --> TABS
    COMPONENTS --> DIALOGS
    COMPONENTS --> NAVIGATION

    COMPONENTS --> SCREENS
```

---

# 108. Stitch Design Authority

For UI implementation, the authority hierarchy is:

```text
Approved Product Design
        ↓
DESIGN.md
        ↓
Stitch Screen
        ↓
Flutter Design Tokens
        ↓
Flutter Components
        ↓
Feature Screen
```

If the same color appears differently in an agent-generated screen, the agent must not invent a new color.

It should identify whether:

```text
Stitch export is wrong
design token is wrong
implementation is wrong
```

and resolve the discrepancy intentionally.

---

# 109. Design Drift Prevention

Common drift sources include:

```text
hard-coded colors
one-off text styles
custom padding
duplicate buttons
duplicate cards
different icon sizes
different corner radii
different shadows
different animation durations
```

The solution is:

```text
Central tokens
+
Shared components
+
Visual regression
+
Design review
```

---

# 110. Accessibility vs Fidelity

Visual fidelity is a primary requirement, but accessibility remains a production requirement.

When a visual implementation creates a serious accessibility problem:

```text
Do not silently ignore it.
Do not silently redesign it.
Document the issue.
Choose the smallest accessible adjustment.
Keep the visual system consistent.
```

---

# 111. Performance vs Fidelity

Do not sacrifice UI fidelity merely because an implementation is unfamiliar.

Instead:

```text
Understand design
 ↓
Find efficient Flutter representation
 ↓
Reuse components
 ↓
Optimize only where measured/necessary
```

Do not replace an animation or component simply because a simpler implementation is more convenient.

---

# 112. Dependency Review Gate

Before adding any Flutter dependency:

```text
Requirement
 ↓
Can Flutter do it natively?
 ↓
Can an existing dependency do it?
 ↓
Is the package maintained?
 ↓
Security review
 ↓
License review where applicable
 ↓
Build compatibility
 ↓
Bundle-size impact
 ↓
Decision
```

The agent must explain why a new dependency is necessary if it introduces meaningful complexity.

---

# 113. Final Flutter Dependency Direction

```text
Screen
  ↓
Feature State
  ↓
Use Case
  ↓
Repository
  ↓
API Client
  ↓
FastAPI
```

Shared:

```text
Design System
Authentication
Routing
Error Handling
Storage
Notifications
Observability
Configuration
```

must be centrally managed.

---

# 114. What This Architecture Prevents

This architecture is specifically designed to prevent:

```text
UI spaghetti
API calls inside widgets
duplicated state logic
design drift
backend logic duplicated in Flutter
uncontrolled dependencies
unbounded network requests
inconsistent error handling
inconsistent navigation
secret leakage
uncontrolled offline behavior
Stitch HTML being shipped as production UI
AI-generated frontend bloat
```

---

# 115. Final Flutter Model

```text
                        USER
                          │
                          ▼
                 ┌────────────────┐
                 │ FLUTTER SCREEN │
                 └───────┬────────┘
                         │
                         ▼
                 ┌────────────────┐
                 │ FEATURE STATE  │
                 └───────┬────────┘
                         │
                         ▼
                 ┌────────────────┐
                 │   USE CASE     │
                 └───────┬────────┘
                         │
                         ▼
                 ┌────────────────┐
                 │  REPOSITORY    │
                 └───────┬────────┘
                         │
                  ┌──────┴──────┐
                  ▼             ▼
             LOCAL CACHE      API
                                │
                                ▼
                         ┌────────────┐
                         │  FASTAPI   │
                         └────────────┘
```

---

# 116. Engineering North Star

> **Flutter should be a clean, responsive, design-faithful client that presents application state, captures user intent, and communicates through explicit contracts—without becoming a second backend or a second source of truth.**

The target implementation is:

```text
Visually faithful
Functionally complete
Accessible
Testable
Performant
Secure
Maintainable
Dependency-conscious
Offline-aware
Backend-contract aligned
```

---

# 117. Definition of Done

The Flutter architecture is correctly implemented when an AI agent can answer:

```text
Where does this screen belong?
Which feature owns this widget?
Where does this state live?
Which use case handles the action?
Which repository communicates with the backend?
Where is the API contract defined?
Where is local cache handled?
How is authentication represented?
How are errors mapped?
What happens offline?
How does navigation work?
Which design token controls this color?
Which component controls this button?
How is the Stitch design validated?
What tests are required?
Where must secrets never appear?
```

If those answers are unclear, the frontend implementation should not proceed blindly.

---

# 118. Final Rule

> **Build the Flutter application as a disciplined client: one design system, one navigation strategy, one state architecture, one API boundary, explicit feature ownership, minimal dependencies, intentional offline behavior, and zero duplication of backend authority.**

The objective is not to produce the largest Flutter codebase.

The objective is to produce the **smallest clean Flutter implementation that reproduces the approved product experience faithfully and remains secure, testable, scalable, and maintainable as the application grows.**
