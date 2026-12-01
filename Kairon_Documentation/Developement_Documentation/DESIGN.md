# DESIGN.md — Adaptive Personal Planning System

**Status:** UI/UX Design System Baseline  
**Product:** Adaptive Personal Planning System  
**Client:** Flutter mobile application  
**Design source:** Approved product palette + provided visual reference + product architecture  
**Design workflow:** DESIGN.md → Stitch → approved screens → Flutter implementation → visual verification  
**Primary design principle:** Simple, calm, adaptive, useful.

---

# 1. Design Objective

The application must feel like a **quiet planning assistant**, not a traditional productivity dashboard.

The interface should help the user answer:

1. What matters now?
2. What should I do next?
3. Why is it scheduled?
4. How much time do I have?
5. What changed?
6. What happens if reality changes?

The visual system must therefore prioritize:

- clarity over decoration
- hierarchy over density
- action over information volume
- calmness over gamification
- consistency over novelty
- progressive disclosure over crowded screens
- readable typography over fashionable typography
- strong whitespace over excessive cards
- meaningful color over decorative color

The UI must never feel like an AI-generated template.

---

# 2. Design Direction

## 2.1 Visual Character

The product should feel:

- warm
- premium
- calm
- intelligent
- human
- minimal
- slightly editorial
- contemporary
- trustworthy
- practical

It should **not** feel:

- corporate-blue
- generic SaaS
- neon AI
- glassmorphic
- crypto-like
- excessively rounded
- gamified
- dashboard-heavy
- visually noisy

## 2.2 Core Visual Idea

Use the approved warm neutral canvas as the visual field.

Use espresso tones for hierarchy.

Use the orange accent as the **single recognizable brand signal**.

Use the green only for semantic success/completion.

Do not introduce additional decorative colors.

---

# 3. Approved Color System

The following colors are locked.

| Token | Hex | Role |
|---|---|---|
| `canvas` | `#FAF8F4` | Main application background |
| `surface` | `#FFFEFC` | Cards, sheets, list items |
| `surfaceElevated` | `#EEE9E0` | Elevated containers, modal surfaces, secondary surfaces |
| `dividerMuted` | `#C9B89D` | Borders, separators, inactive structural elements |
| `textPrimary` | `#171513` | Headings, primary text, important values |
| `textSecondary` | `#3A2E27` | Supporting text, metadata, timestamps |
| `accent` | `#C97B4A` | CTA, active states, selected controls, progress, streak emphasis |
| `success` | `#7A9E7E` | Completed state, successful actions, positive progress |
| `darkCanvas` | `#171513` | Optional Focus Mode background |
| `darkSurface` | `#1E1B19` | Dark-mode cards |
| `darkSurfaceAlt` | `#262220` | Dark-mode secondary surfaces |
| `onDarkPrimary` | `#FFFEFC` | Primary dark-mode text |

## 3.1 Color Rules

### `#FAF8F4`

Use for:

- application background
- page background
- empty space
- navigation background where appropriate

Do not use it for:

- primary text
- buttons
- active icons

### `#FFFEFC`

Use for:

- task cards
- goal cards
- resource rows
- modal/sheet content
- input surfaces
- important containers

### `#EEE9E0`

Use for:

- elevated secondary containers
- filter chips
- subtle information groups
- selected-but-not-primary backgrounds
- modal backdrop surfaces where needed

Do not use large amounts of it as a second page background.

### `#C9B89D`

Use sparingly for:

- dividers
- 1px borders
- inactive structural boundaries
- subtle separators

Do not use it for body text.

### `#171513`

Use for:

- page titles
- task titles
- high-priority information
- primary navigation labels
- large numbers
- hero copy

### `#3A2E27`

Use for:

- descriptions
- metadata
- supporting labels
- secondary navigation
- timestamps

Do not use it as a substitute for the primary text token when strong hierarchy is required.

### `#C97B4A`

This is the brand color.

Use for:

- primary CTA
- selected tab indicator
- active navigation icon
- progress bars
- focus indicators
- selected date
- important interactive controls
- streak highlights
- accent word in hero copy
- meaningful schedule-change emphasis

Do not use it:

- on every card
- for large decorative backgrounds
- for all icons
- for every heading
- as a gradient

The accent must remain visually scarce enough to remain meaningful.

### `#7A9E7E`

Use only for semantic success:

- completed task
- completed milestone
- successful save
- positive confirmation
- completed schedule block

Do not use green as a second brand color.

---

# 4. Typography

## 4.1 Primary Typeface — Schibsted Grotesk

**Primary font: Schibsted Grotesk.**

This is the final typography choice.

Reasoning:

- It is available through the Google Fonts ecosystem.
- It was designed as a digital-first type family.
- Its regular weight was explicitly optimized for digital interface text.
- It has enough personality to avoid looking like a default SaaS UI.
- It supports both headline and body usage.
- It provides multiple weights without requiring a second typeface.
- Its variable-font approach allows efficient use of multiple weights.

The typeface was created by Bakken & Bæck for Schibsted and is released under the SIL Open Font License. The official typeface documentation describes it as digital-first, functional, and suitable for both headline and copy use.

Google Fonts reference:

`https://fonts.google.com/specimen/Schibsted+Grotesk`

Official typeface information:

`https://schibsted.com/about/schibsteds-visual-design/our-typeface/`

## 4.2 No Secondary UI Font

Do **not** introduce a second sans-serif family.

One strong type family creates:

- stronger brand recognition
- fewer rendering differences
- simpler Flutter theming
- easier Stitch-to-code translation
- fewer font assets
- better visual consistency

Use typography hierarchy through:

- size
- weight
- line height
- spacing
- color

not by switching fonts.

## 4.3 Font Weight Rules

Use:

| Weight | Use |
|---|---|
| 400 | body, descriptions, normal labels |
| 500 | controls, metadata with emphasis, navigation |
| 600 | section headings, card titles, selected labels |
| 700 | primary headings, important task titles |
| 800 | hero/display emphasis only |
| 900 | avoid in normal UI |

Do not make entire screens bold.

## 4.4 Typography Scale

### Mobile

| Style | Size | Weight | Line Height |
|---|---:|---:|---:|
| Display | 40 | 700 | 44 |
| Hero | 34 | 700 | 38 |
| H1 | 28 | 700 | 34 |
| H2 | 22 | 700 | 28 |
| H3 | 18 | 600 | 24 |
| Body Large | 17 | 400 | 25 |
| Body | 15 | 400 | 22 |
| Body Medium | 15 | 500 | 22 |
| Label | 13 | 500 | 18 |
| Caption | 12 | 400 | 17 |
| Micro | 11 | 500 | 15 |

### Tablet/Desktop

Increase display and heading sizes modestly, not proportionally across every component.

Maximum readable text width:

- body: approximately 60–70 characters per line
- long-form content: approximately 65–75 characters per line

Avoid full-width paragraphs.

## 4.5 Letter Spacing

Use natural/default tracking for body text.

Slightly tighten large headings when needed.

Do not use large positive tracking on UI labels.

Uppercase labels should be rare.

## 4.6 Hero Typography Pattern

The marketing/welcome hero may use an accent word or phrase:

> Plan around your **real life.**

Where:

- `Plan around your` = `#171513`
- `real life.` = `#C97B4A`

The accent should be a semantic phrase, not random decoration.

Do not highlight more than approximately 20–30% of the hero heading.

---

# 5. Layout System

## 5.1 Spacing Base

Use an 4px base grid.

Preferred values:

```text
4
8
12
16
20
24
32
40
48
64
80
96
```

Avoid arbitrary values unless a visual alignment problem genuinely requires one.

## 5.2 Mobile Horizontal Padding

Default:

```text
16px
```

Comfortable content sections:

```text
20px
```

High-impact hero sections:

```text
24px
```

Do not use 32px page padding on small phones.

## 5.3 Section Spacing

Small:

```text
16–20px
```

Normal:

```text
24–32px
```

Major sections:

```text
40–56px
```

Hero separation:

```text
56–80px
```

## 5.4 Grid

Mobile:

- one primary content column
- occasional horizontal scrolling only for intentionally compact collections

Tablet:

- 2 columns where useful

Large screens:

- 2–3 columns depending on content density

Do not turn every list into a card grid.

---

# 6. Border Radius

The visual system should be softly rounded, not excessively rounded.

| Component | Radius |
|---|---:|
| Small control | 8px |
| Input | 10px |
| Button | 10px |
| Card | 16px |
| Large card | 20px |
| Bottom sheet | 24px top corners |
| Dialog | 20px |
| Avatar | 50% |
| Chip | 999px |

Avoid using 999px/pill shapes for every component.

---

# 7. Elevation and Shadows

The product should look mostly flat.

Use borders before shadows.

### Level 0

No border/shadow.

Used for:

- page background
- ordinary text sections

### Level 1

1px `#C9B89D` border at low visual prominence.

Used for:

- cards
- inputs
- list rows where needed

### Level 2

Very subtle shadow for:

- floating action controls
- dialogs
- bottom sheets
- menus

Never use large dark shadows.

No glassmorphism.

No glowing shadows.

No colored shadows.

---

# 8. Buttons

## 8.1 Primary Button

Purpose:

- create
- save
- generate
- continue
- confirm
- schedule
- complete where appropriate

Style:

- background: `#C97B4A`
- text: `#FFFEFC`
- radius: 10px
- height: 48px minimum
- horizontal padding: 18–20px
- label weight: 600
- icon optional
- icon-to-label gap: 8px

Example:

```text
[  Generate My Plan  ]
```

Do not place multiple primary buttons beside each other.

## 8.2 Secondary Button

Background:

- `#FFFEFC`

Border:

- `#C9B89D`

Text:

- `#171513`

Use for:

- cancel
- secondary action
- view details
- edit

## 8.3 Tertiary/Text Button

No filled background.

Text:

- `#3A2E27`

On interaction:

- text becomes `#171513`
- optional 1px underline only when semantically useful

## 8.4 Destructive Button

Do not introduce a new red brand color.

For destructive actions:

- neutral outlined button
- explicit confirmation dialog
- use text and iconography to communicate danger
- semantic error color may be introduced locally only when required by accessibility/system semantics

The product palette remains unchanged.

## 8.5 Button States

Every button must define:

```text
Default
Hover — desktop/web only
Pressed
Focused
Disabled
Loading
Success — only where useful
```

### Hover

For primary:

- background shifts slightly darker through a controlled tonal variant
- no gradient
- no scaling animation

### Pressed

- slightly darker surface
- no bounce
- no large scale-down

### Focused

- visible 2px focus ring using the accent family
- must not rely only on color

### Disabled

- reduce contrast
- remove strong accent emphasis
- maintain readable text

### Loading

Replace or supplement label with progress indicator.

Do not allow double submission.

---

# 9. Cards

Cards are important but must not dominate the application.

## 9.1 Card Anatomy

Preferred:

```text
┌──────────────────────────────┐
│ Eyebrow / status              │
│                              │
│ Task title                    │
│ Supporting information        │
│                              │
│ metadata     action           │
└──────────────────────────────┘
```

## 9.2 Task Card

Use:

- `#FFFEFC` background
- 16px radius
- optional 1px muted border
- 16px internal padding

Hierarchy:

1. task title
2. scheduled time
3. duration
4. goal/roadmap context
5. status

Do not put every available task attribute on the card.

## 9.3 Goal Card

Show:

- goal name
- concise outcome
- progress
- next milestone

Use progress visually but do not show five metrics simultaneously.

## 9.4 Resource Card

Show:

- resource type icon
- title
- source
- estimated time if available
- progress if started

Avoid huge thumbnails unless the resource itself is visual.

## 9.5 Card Interaction

Whole-card tap is acceptable when the entire card has one destination.

If multiple actions exist:

- keep the primary navigation target clear
- place secondary actions in a menu
- avoid three or four visible buttons inside a card

---

# 10. Inputs and Forms

## 10.1 Input

Default:

- surface: `#FFFEFC`
- border: `#C9B89D`
- radius: 10px
- height: 48–52px
- label above input
- helper text below when necessary

Focused:

- border: `#C97B4A`
- visible focus treatment

Error:

- use semantic error treatment
- do not rely only on red border
- provide text explanation

## 10.2 Form Principles

- one decision per step where possible
- progressive disclosure
- no giant forms
- use sensible defaults
- preserve user input
- never erase entered data because validation failed

---

# 11. Navigation

## 11.1 Primary Mobile Navigation

Use a four-destination bottom navigation model:

```text
Today
Plan
Goals
More
```

### Today

Home/dashboard.

### Plan

Daily schedule + weekly calendar.

### Goals

Goals + roadmaps.

### More

Tasks, resources, notifications, integrations, settings.

This avoids putting seven or eight destinations into the bottom bar.

## 11.2 Navigation Icon Rules

Use one consistent icon family.

Recommended:

**Lucide icon family** or an equivalent outline icon set with consistent stroke geometry.

Preferred visual characteristics:

- 1.75–2px stroke
- rounded joins
- no filled icons except semantic/status icons where necessary
- 24px touch target minimum
- 20–24px visible icon size

Avoid mixing:

- Material filled
- Font Awesome solid
- random SVG icons
- emoji
- custom AI-generated icons

## 11.3 Recommended Icon Mapping

| Meaning | Icon |
|---|---|
| Today | House |
| Plan | CalendarDays |
| Goals | Target |
| Tasks | CheckSquare / ListChecks |
| Roadmap | Route |
| Resources | BookOpen |
| Voice | Mic |
| Add | Plus |
| Search | Search |
| Notifications | Bell |
| Settings | Settings |
| Profile | User |
| Edit | Pencil |
| Delete | Trash2 |
| More | MoreHorizontal |
| Back | ArrowLeft |
| Forward | ArrowRight |
| Time | Clock3 |
| Deadline | CalendarClock |
| Success | CircleCheck |
| Warning | TriangleAlert |
| Information | Info |
| Lock | Lock |
| External link | ExternalLink |
| Sync | RefreshCw |
| Integration | Plug |
| AI assistant | Sparkles |

Do not use Sparkles as decoration everywhere.

The AI icon must indicate actual AI functionality.

---

# 12. Tabs

Use tabs only when switching between closely related views.

Examples:

```text
Today | Week
```

or:

```text
Overview | Progress | Activity
```

Do not use tabs for unrelated modules.

Selected tab:

- text: `#171513`
- active indicator: `#C97B4A`
- weight: 600

Unselected:

- `#3A2E27`

Avoid giant pill tabs.

---

# 13. Menus

Use menus for secondary actions.

Menu surface:

- `#FFFEFC`
- 16px radius
- subtle border
- small shadow
- 8px vertical padding

Menu item:

- 44–48px minimum height
- 12–16px horizontal padding
- icon + label where useful

Do not hide critical actions inside overflow menus.

---

# 14. Bottom Sheets and Dialogs

Use bottom sheets for:

- quick edits
- filters
- schedule changes
- action lists
- confirmation flows on mobile

Use dialogs for:

- destructive confirmations
- concise decisions
- short system-level interruptions

Do not use dialogs for long forms.

---

# 15. Progress Indicators

Progress should answer a question.

Good:

```text
Roadmap
████████░░ 80%
```

Bad:

```text
17 random percentages
```

Use:

- accent for active progress
- success for completed progress
- muted surface for remaining track

Avoid circular progress unless the user needs a compact percentage.

---

# 16. Calendar and Schedule Components

## 16.1 Daily Schedule

The daily schedule is the core product surface.

Each block should communicate:

```text
time
task
duration
goal context
status
```

Use a vertical timeline rather than a dense calendar grid for the primary daily view.

Example:

```text
8:30
│
├── Backend practice
│   60 min
│   Career → Backend
│
10:00
│
├── Assignment
│   45 min
│   University
```

## 16.2 Fixed Commitment

Fixed events must visually differ from generated work blocks.

Fixed:

- neutral/elevated treatment
- lock or calendar icon

Generated:

- accent marker
- task information

## 16.3 Rescheduled Block

Show:

- subtle accent indicator
- "Rescheduled" label
- reason available on tap

Never make rescheduling visually alarming.

---

# 17. Empty States

Empty states should be calm and actionable.

Structure:

```text
Small icon/illustration

Short title

One sentence explanation

Primary action
```

Example:

> No goals yet  
> Add something you want to achieve and we'll help turn it into a realistic plan.

Avoid giant illustrations.

---

# 18. Loading States

Prefer skeletons for content-heavy screens.

Do not animate every component independently.

Use subtle shimmer only where useful.

For AI/schedule generation:

```text
Analyzing your commitments
Finding available time
Balancing your priorities
Building your plan
```

Do not imply that an AI model is doing work that it is not actually doing.

---

# 19. Error States

Every network-dependent screen needs:

```text
Error title
Short explanation
Retry
Optional secondary action
```

Example:

> Couldn't load today's plan  
> Your data is safe. Try again.

Never show raw API errors, stack traces, SQL errors, provider errors, or internal IDs.

---

# 20. Offline States

Because the product is mobile-first:

- previously loaded data should remain readable when appropriate
- clearly show when data is stale
- queue supported offline actions only where explicitly designed
- never pretend synchronization succeeded

Use a small non-blocking status indicator:

```text
Offline · Last synced 8 min ago
```

---

# 21. Accessibility

Minimum design requirements:

- touch target ≥ 44×44px
- readable text
- meaningful focus state
- do not communicate status only through color
- labels for icon-only controls
- sufficient contrast
- logical screen-reader order
- semantic buttons rather than clickable decorative containers
- reduced-motion support
- text scaling support

The accent color must not be the only way to understand state.

---

# 22. Motion

Motion should communicate state, not entertain.

Use:

- 150–220ms for small interactions
- 220–300ms for navigation/sheets
- natural easing
- subtle fade/slide

Avoid:

- bounce
- elastic UI
- constant floating animations
- rotating decorative icons
- excessive parallax

Schedule changes may use a short transition to show what moved.

---

# 23. Illustration and Image Direction

The provided visual reference establishes a strong preference for:

- clean white/warm canvas
- editorial composition
- restrained imagery
- geometric visual language
- large whitespace
- organized grids
- simple controls

Adapt that philosophy rather than copying the reference.

For the planner:

- prefer one strong illustration over several small illustrations
- use warm neutrals + espresso + orange
- use abstract geometric shapes sparingly
- use human-centered illustrations only where they clarify onboarding
- do not use generic AI-generated "3D blob" artwork
- do not use neon gradients
- do not use stock-photo-heavy screens

---

# 24. Hero / Welcome Screen

The hero should be extremely simple.

Recommended composition:

```text
Small eyebrow

Plan around
your real life.

[accent phrase]

Short supporting sentence.

[Primary CTA]

[Secondary text action]

Small, calm illustration / abstract planning visual
```

The image should support the message rather than compete with the heading.

Use no more than one major illustration.

---

# 25. Dashboard Design

The dashboard must not become a conventional analytics dashboard.

Priority order:

```text
1. Greeting / current context
2. Next important action
3. Today's schedule
4. Progress toward meaningful goals
5. Upcoming deadlines
6. What changed
```

Do not show:

- ten KPI cards
- large analytics charts
- excessive percentages
- productivity scores
- fake "AI insights"

The user should understand the screen in approximately 3–5 seconds.

---

# 26. Dashboard Information Architecture

Recommended:

```text
Header
  Greeting
  Date
  Notifications

Hero action
  Next best action

Today
  Timeline/list

Progress
  1–3 meaningful goal indicators

Upcoming
  Deadlines

Adaptive insight
  Only when something materially changed
```

---

# 27. Goal Design

A goal should answer:

```text
What am I trying to achieve?
Why?
By when?
Where am I?
What is next?
```

Avoid turning goal details into project-management spreadsheets.

Goal detail should expose deeper information progressively.

---

# 28. Roadmap Design

Roadmaps are hierarchical.

Visual structure:

```text
Goal
 │
 ├── Phase 1
 │    ├── Item
 │    ├── Item
 │    └── Item
 │
 ├── Phase 2
 │    ├── Item
 │    └── Item
```

Use a vertical progression pattern.

Do not create a huge horizontally scrolling roadmap.

---

# 29. Task Design

Task cards should show only the information needed to act.

Primary:

- title
- time/duration
- status

Secondary:

- goal
- deadline
- dependency indicator

Tertiary:

- original estimate
- remaining estimate
- source

Tertiary data belongs in task details, not the main dashboard.

---

# 30. Resource Design

Resources should support execution rather than become a bookmarking application.

Show:

- title
- type
- source
- duration
- linked goal/roadmap
- progress

Types:

- course
- video
- book
- article
- document
- website
- project

---

# 31. Voice Interaction Design

Voice is an input method, not a separate chatbot universe.

Primary flow:

```text
Tap microphone
      ↓
Listening
      ↓
Speech captured
      ↓
Structured interpretation
      ↓
Preview
      ↓
Confirm
      ↓
Create/update
```

Never allow voice input to silently create critical records.

Show exactly what the system understood.

Example:

> "Create a goal to finish my backend course by November."

Preview:

```text
Goal
Backend Course

Deadline
30 Nov

[Confirm] [Edit]
```

---

# 32. AI Interaction Design

AI should appear only where it provides meaningful assistance.

Use:

- subtle accent icon
- concise explanations
- proposed changes
- explicit confirmation

Do not create a persistent giant chatbot button on every screen.

AI is an assistant.

The deterministic scheduler remains the scheduling authority.

---

# 33. Rescheduling Explanation

When the schedule changes:

```text
Your plan changed

Because:
• You missed yesterday's 60-minute session.
• Your assignment deadline is now closer.

What changed:
Backend practice moved to Tuesday.
Assignment received an additional 30-minute block.

[Review plan]
```

The user must understand the change without reading a long explanation.

---

# 34. Notifications

Notifications must be:

- actionable
- limited
- contextual
- user-controlled

Categories:

- upcoming session
- deadline
- schedule change
- missed work
- weekly review
- integration status

Do not notify users for every minor system event.

---

# 35. Settings

Settings should be organized into sections.

```text
Account
Planning
Notifications
Appearance
Integrations
Privacy & Security
Data
About
```

Avoid a giant ungrouped settings list.

---

# 36. Dark / Focus Mode

Dark mode is optional.

Default remains light.

Dark palette:

```text
Canvas:  #171513
Surface: #1E1B19
Alt:     #262220
Text:    #FFFEFC
Accent:  #C97B4A
Success: #7A9E7E
```

The orange accent remains unchanged.

Dark mode should not introduce blue-gray surfaces.

Focus Mode may be even simpler than normal dark mode:

- current task
- timer
- minimal controls
- no dashboard clutter

---

# 37. Responsive Strategy

Although the primary client is Flutter mobile, the design system should remain conceptually adaptable.

Mobile:

- bottom navigation
- single column
- bottom sheets
- compact timeline

Tablet:

- wider content
- optional two-pane detail layouts

Desktop/web where relevant:

- side navigation may replace bottom navigation
- hover states become active
- larger content max-width
- more persistent secondary controls

Do not create a separate visual language for each platform.

---

# 38. Design Tokens for Flutter

Centralize tokens.

Conceptually:

```text
AppColors
AppTypography
AppSpacing
AppRadii
AppElevation
AppMotion
AppIcons
```

No screen should hard-code palette values.

Example:

```text
color: AppColors.accent
```

not:

```text
color: Color(0xFFC97B4A)
```

outside the theme/token definition.

---

# 39. Component Ownership

Reusable components should exist only when reuse is real.

Recommended shared components:

```text
AppButton
AppTextField
AppCard
AppChip
AppIconButton
AppBottomSheet
AppDialog
AppProgressBar
AppEmptyState
AppErrorState
AppLoadingState
AppSectionHeader
AppAvatar
AppBadge
ScheduleBlock
TaskCard
GoalCard
ResourceCard
```

Do not create:

```text
UniversalSuperCard
GenericWidgetFactory
DynamicComponentEngine
```

without a real architectural need.

---

# 40. Stitch Design-to-Code Contract

Stitch is the visual design generation tool.

`DESIGN.md` is the design-system source of truth.

Flutter is the implementation source of truth after approval.

The workflow:

```text
DESIGN.md
   ↓
Stitch prompt
   ↓
Generated screen
   ↓
Human review
   ↓
Approved screen
   ↓
Stitch MCP
   ↓
Flutter implementation
   ↓
Run application
   ↓
Visual verification
   ↓
Correction
```

Never blindly implement an unreviewed Stitch output.

---

# 41. Stitch Generation Rules

Every Stitch prompt must explicitly say:

- use the attached `DESIGN.md`
- use only approved colors
- use Schibsted Grotesk
- follow spacing tokens
- follow component rules
- do not invent new colors
- do not add gradients
- do not add glassmorphism
- do not add unnecessary cards
- do not introduce new navigation patterns
- keep information density low
- prioritize mobile-first layout
- preserve existing visual language

---

# 42. Global Stitch Prompt Prefix

Use this prefix before every screen-specific prompt:

```text
You are designing a production-grade mobile-first interface for the
Adaptive Personal Planning System.

The attached DESIGN.md is the authoritative visual design system.

Follow it strictly.

DO NOT:
- introduce new brand colors
- introduce gradients
- use glassmorphism
- use generic blue/purple SaaS styling
- overuse rounded pills
- add unnecessary cards
- add decorative statistics
- create dense dashboards
- invent features
- change navigation structure
- use random icon families
- use generic AI visual motifs

TYPOGRAPHY:
Use Schibsted Grotesk only.

COLORS:
Canvas #FAF8F4
Surface #FFFEFC
Elevated #EEE9E0
Divider #C9B89D
Primary text #171513
Secondary text #3A2E27
Accent #C97B4A
Success #7A9E7E

STYLE:
Warm, calm, minimal, editorial, premium, human, highly readable.

The interface must look like one coherent product, not a collection of
independently generated screens.
```

---

# 43. Initial Screen Inventory

The initial Stitch/UI phase contains **21 primary screens**.

```text
01 Splash
02 Welcome
03 Authentication
04 Onboarding
05 Timetable Import
06 Goal Setup
07 Roadmap Setup
08 Resource Setup
09 Schedule Generation
10 Dashboard / Today
11 Daily Schedule
12 Weekly Calendar
13 Task Details
14 Goal Details
15 Roadmap Progress
16 Resource Details
17 Voice Input
18 Rescheduling Explanation
19 Notifications
20 Integrations
21 Profile / Settings
```

These are primary screen states. Supporting states such as loading, empty, error, confirmation, and success should be designed as component/state variants rather than treated as unrelated pages.

---

# 44. Screen 01 — Splash

## Purpose

Fast brand introduction while the application initializes.

## Composition

```text
Centered logo/wordmark

Short brand statement

Very subtle loading indicator
```

## Rules

- background `#FAF8F4`
- logo/text `#171513`
- tiny accent detail may use `#C97B4A`
- no illustration
- no marketing copy
- no progress percentage

## Stitch Prompt

```text
Design the Splash screen for the Adaptive Personal Planning System.

Use the global DESIGN.md rules.

Create an extremely minimal mobile splash screen:
- warm canvas background #FAF8F4
- centered product wordmark
- wordmark in #171513 using Schibsted Grotesk
- one very subtle orange #C97B4A detail
- small understated loading indicator near the lower portion
- generous whitespace
- no cards
- no gradients
- no illustrations
- no unnecessary text

The screen should feel premium, calm, fast and trustworthy.
```

---

# 45. Screen 02 — Welcome

## Purpose

Explain the product in one visual statement.

## Hero

Use:

> Plan around your **real life.**

Supporting text:

> Your time changes. Your priorities change. Your plan should too.

Primary:

`Create my plan`

Secondary:

`I already have an account`

Illustration:

One abstract warm planning composition.

## Stitch Prompt

```text
Design the Welcome screen.

Use a minimal editorial hero composition.

Headline:
"Plan around your real life."

Color:
- "Plan around your" #171513
- "real life." #C97B4A

Supporting copy:
"Your time changes. Your priorities change. Your plan should too."

Primary CTA:
"Create my plan"

Secondary action:
"I already have an account"

Add exactly one restrained abstract illustration suggesting a calendar,
tasks and changing time. Use only the approved warm palette.

The hero must feel calm and spacious, not like a startup landing page.
No gradients, no glassmorphism, no floating UI collage, no excessive
decorative shapes.
```

---

# 46. Screen 03 — Authentication

## Purpose

Login/register with minimal friction.

## Layout

Top:

- back button where appropriate
- title

Body:

- email
- password
- primary CTA
- alternative authentication if approved later
- forgot password
- switch login/register

## Rules

Do not create a marketing-heavy auth screen.

## Stitch Prompt

```text
Design the Authentication screen.

Create a clean mobile-first authentication form.

Include:
- concise title
- short supporting sentence
- email field
- password field
- primary orange CTA
- forgot password action
- clear login/register switch

Use:
- #FAF8F4 page background
- #FFFEFC input surfaces
- #C9B89D borders
- #171513 primary text
- #3A2E27 secondary text
- #C97B4A focus and primary action

Use Schibsted Grotesk only.

Keep the screen compact and reassuring.
Do not add social-login clutter unless explicitly provided.
```

---

# 47. Screen 04 — Onboarding

## Purpose

Capture the minimum information needed to personalize planning.

## Principle

One concept per step.

Possible sequence:

```text
What are you working toward?
When do you have time?
What commitments cannot move?
How do you prefer to work?
```

## Stitch Prompt

```text
Design the first-time onboarding flow.

Create a calm, progressive mobile onboarding experience.

Show:
- small progress indicator
- one clear question at a time
- concise supporting explanation
- input/control appropriate to the question
- primary Continue action
- optional Skip where safe

The visual hierarchy must be extremely clear.

Do not show a giant multi-field form.

Use the approved palette and Schibsted Grotesk.
Use orange only for active progress and primary actions.
Keep illustrations optional and extremely subtle.
```

---

# 48. Screen 05 — Timetable Import

## Purpose

Import fixed commitments through image/PDF/manual entry.

## Composition

```text
Title
Explanation
Import area
OR
Add manually
Preview after extraction
Confirm
```

## Stitch Prompt

```text
Design the Timetable Import screen.

The user should understand that they can:
1. upload a timetable image/PDF,
2. let the system extract recurring commitments,
3. review the extracted events,
4. confirm them before saving.

Create:
- concise title
- short explanation
- large but restrained upload/import area
- "Upload timetable" primary action
- "Add manually" secondary action
- optional sample preview
- privacy reassurance that uploaded data is processed securely

Do not create a technical OCR interface.
Do not show backend terminology.
Keep the screen calm and understandable.
```

---

# 49. Screen 06 — Goal Setup

## Purpose

Create a meaningful goal.

## Fields

- goal title
- desired outcome
- target date
- optional importance/context

## Stitch Prompt

```text
Design the Goal Setup screen.

The screen should feel like the user is defining an outcome, not filling
out a project-management database.

Include:
- goal title
- short desired outcome
- target date
- optional context
- small progress/step indicator if this is part of onboarding
- primary "Continue" or "Create goal" action

Use progressive disclosure.
Do not show priority sliders, tags, dependencies and advanced settings
on the first screen.

Use the approved palette and Schibsted Grotesk.
```

---

# 50. Screen 07 — Roadmap Setup

## Purpose

Turn a goal into a structured path.

## Composition

```text
Goal context
      ↓
Roadmap phases
      ↓
Items
```

## Stitch Prompt

```text
Design the Roadmap Setup screen.

Show the selected goal at the top as context.

Below it, create a simple vertical roadmap builder:
- phase title
- a few roadmap items
- add phase
- add item
- reorder affordance
- optional "Generate with AI" secondary action

The AI action must be secondary to user control.

Use a vertical structure rather than a complex horizontal timeline.

Keep the screen visually quiet.
Use orange only for active/additive actions.
```

---

# 51. Screen 08 — Resource Setup

## Purpose

Attach useful learning/work resources to a goal or roadmap.

## Resource types

```text
Video
Course
Book
Article
Document
Website
Project
```

## Stitch Prompt

```text
Design the Resource Setup screen.

Create a simple resource attachment experience.

Include:
- resource title/URL input
- resource type selector
- optional duration
- linked goal/roadmap context
- primary Save/Add action

Show resource types as compact selectable controls.

Do not create a marketplace.
Do not add thumbnails unless the resource naturally provides one.
Do not overload the screen with metadata.

Use the approved warm palette.
```

---

# 52. Screen 09 — Schedule Generation

## Purpose

Explain that the system is building a realistic schedule.

## Important

This is a process screen, not an AI theater screen.

## States

```text
Preparing
Analyzing availability
Balancing workload
Building schedule
Ready
```

## Stitch Prompt

```text
Design the Schedule Generation screen.

Create a calm progress experience.

Headline:
"Building your plan"

Supporting copy should explain that the system is considering:
- available time
- fixed commitments
- goals
- deadlines
- task effort

Show a simple vertical progress sequence with subtle state transitions.

Do not use futuristic AI graphics.
Do not use spinning neural networks.
Do not use glowing gradients.

The experience should feel like a thoughtful planning engine working in
the background.

End state:
"Your plan is ready"

Primary action:
"View my plan"
```

---

# 53. Screen 10 — Dashboard / Today

## Purpose

The most important screen.

It must answer:

```text
What matters now?
What should I do next?
How much time do I have?
What changed?
```

## Layout

```text
Greeting
Date / context

Next action

Today timeline

Goal progress

Upcoming deadline

Adaptive insight only if needed
```

## Stitch Prompt

```text
Design the primary Dashboard / Today screen.

This is NOT a traditional analytics dashboard.

The screen must prioritize execution.

Top:
- personalized greeting
- current date
- notification icon

Hero section:
- "Next up"
- one prominent task
- time
- duration
- goal context
- primary action

Then:
- Today's schedule as a clean vertical timeline
- one compact progress section for the most important goals
- upcoming deadline section
- adaptive insight only if something materially changed

Use generous whitespace.

Do not add:
- KPI grids
- charts
- productivity scores
- excessive percentages
- multiple large cards
- generic AI insight cards

The visual hierarchy should be immediately understandable.
```

---

# 54. Screen 11 — Daily Schedule

## Purpose

Detailed execution view.

## Components

- date selector
- timeline
- fixed commitments
- generated task blocks
- current-time marker
- add task
- reschedule action

## Stitch Prompt

```text
Design the Daily Schedule screen.

Use a vertical timeline as the primary visual structure.

Show:
- selected date
- current time marker
- fixed commitments in neutral treatment
- generated work blocks with subtle orange accents
- task title
- duration
- goal context
- completion state

Allow the user to tap a block for details.

Keep the timeline readable even when the day contains many events.

Do not turn the screen into a dense Google Calendar clone.
The product's core value is the adaptive plan, so task blocks should be
more visually prominent than secondary calendar metadata.
```

---

# 55. Screen 12 — Weekly Calendar

## Purpose

Understand the week without excessive detail.

## Structure

```text
Week selector

7-day overview

Workload / schedule distribution

Selected-day details
```

## Stitch Prompt

```text
Design the Weekly Calendar screen.

Create a calm weekly overview.

Show:
- week navigation
- seven-day compact header
- visually clear workload distribution
- important fixed commitments
- scheduled work blocks
- selected day highlighted with #C97B4A

Do not use tiny unreadable text inside every calendar cell.

Prefer a compact overview plus selected-day detail.

The weekly screen should answer:
"When am I busy?"
"When do I have usable time?"
"Where is my workload concentrated?"
```

---

# 56. Screen 13 — Task Details

## Purpose

Give the user enough information to execute or modify a task.

## Layout

```text
Task title
Status
Scheduled time
Duration
Goal / roadmap
Deadline
Remaining effort
Dependencies
Notes
Actions
```

## Stitch Prompt

```text
Design the Task Details screen.

Use a clear hierarchy.

Top:
- back
- task title
- status

Primary information:
- scheduled date/time
- estimated duration
- deadline
- linked goal

Secondary information:
- roadmap item
- remaining effort
- dependencies
- notes

Actions:
- Mark complete
- Edit
- Reschedule
- Delete through a secondary/destructive flow

Do not show every field at equal visual weight.
Keep the execution action dominant.
```

---

# 57. Screen 14 — Goal Details

## Purpose

Understand the goal and its current trajectory.

## Components

```text
Goal title
Outcome
Deadline
Progress
Next milestone
Roadmap preview
Recent activity
```

## Stitch Prompt

```text
Design the Goal Details screen.

Create a focused goal overview.

Top:
- goal title
- concise desired outcome
- target date

Then:
- meaningful progress indicator
- next milestone
- roadmap preview
- upcoming tasks related to the goal

Optional:
- recent progress activity

Do not create a data-heavy analytics dashboard.

The user should leave this screen knowing:
where the goal stands,
what comes next,
and whether the current plan is realistic.
```

---

# 58. Screen 15 — Roadmap Progress

## Purpose

Visualize progression through a roadmap.

## Structure

```text
Goal context

Overall progress

Phase 1
  ✓ item
  ✓ item
  → current item

Phase 2
  ○ item
  ○ item
```

## Stitch Prompt

```text
Design the Roadmap Progress screen.

Use a vertical progression system.

Show:
- linked goal
- overall progress
- current phase
- completed items
- active item
- upcoming items

Use:
- #7A9E7E for completed state
- #C97B4A for current active state
- #C9B89D for future/inactive structure
- #171513 for primary text

Do not use a complex horizontal roadmap.
Keep it easy to scan vertically.
```

---

# 59. Screen 16 — Resource Details

## Purpose

Turn a saved resource into an actionable part of the plan.

## Components

```text
Resource title
Type
Source
Duration
Linked goal
Linked roadmap item
Progress
Open resource
Mark progress
```

## Stitch Prompt

```text
Design the Resource Details screen.

Make the resource useful rather than decorative.

Show:
- title
- resource type
- source
- estimated duration
- linked goal
- linked roadmap item
- progress if applicable

Primary action:
"Open resource"

Secondary:
"Update progress"

Use a restrained preview area if the resource has an image.

Do not create a content-heavy reading interface unless the resource is
actually stored inside the application.
```

---

# 60. Screen 17 — Voice Input

## Purpose

Natural-language planning input.

## States

```text
Idle
Listening
Processing
Preview
Confirmation
```

## Stitch Prompt

```text
Design the Voice Input experience.

The screen should be intentionally simple.

Idle:
- microphone button
- short instruction
- example phrase

Listening:
- large but restrained microphone control
- clear "Listening..." state
- subtle animation

Processing:
- concise processing state

Preview:
Show exactly what was understood.

Example:
"Create a goal to finish my backend course by November 30."

Then show structured interpretation:
Goal
Backend Course
Deadline
November 30

Actions:
"Confirm"
"Edit"

Do not make this look like a chatbot.
Do not use glowing voice waves or futuristic AI visuals.
```

---

# 61. Screen 18 — Rescheduling Explanation

## Purpose

Build trust when the system changes the user's plan.

## Composition

```text
Your plan changed

Reason

Before
After

Why

Review plan
```

## Stitch Prompt

```text
Design the Rescheduling Explanation screen.

The user should immediately understand:
- that the plan changed
- why it changed
- what moved
- what the new plan is

Example content:

"Your plan changed"

"Because you missed yesterday's 60-minute session and your assignment
deadline is approaching."

Then show a compact Before → After comparison.

Use #C97B4A for the meaningful changed elements.

Keep the tone factual and calm.
Do not imply that the system is judging the user.

Primary action:
"Review new plan"

Secondary:
"Keep my current plan"
```

---

# 62. Screen 19 — Notifications

## Purpose

Provide useful notification history and controls.

## Structure

```text
Notifications

Today
Upcoming session
Schedule changed

Earlier
Deadline reminder

Settings
Notification preferences
```

## Stitch Prompt

```text
Design the Notifications screen.

Create a clean grouped notification list.

Categories:
- upcoming session
- deadline
- schedule change
- missed work
- weekly review
- integration status

Use concise notification cards/rows.

Unread state should be subtle and not visually loud.

Include a clear entry to notification preferences.

Do not create notification overload.
```

---

# 63. Screen 20 — Integrations

## Purpose

Connect optional external services without making them feel mandatory.

## Integrations

```text
Google Calendar
GitHub
Notion
YouTube
n8n
```

## Structure

Each integration:

```text
Icon
Name
One-line purpose
Connected / Not connected
Action
```

## Stitch Prompt

```text
Design the Integrations screen.

The page should make external connections feel optional and controlled.

Show integrations as clean rows:
- Google Calendar
- GitHub
- Notion
- YouTube
- n8n

Each row:
- recognizable icon
- service name
- one-line explanation
- connection status
- connect/manage action

Use the approved palette.

Do not create colorful brand-logo backgrounds everywhere.
Do not imply an integration is required to use the core application.

Add a small privacy/security explanation at the bottom.
```

---

# 64. Screen 21 — Profile / Settings

## Purpose

Central control for account and preferences.

## Structure

```text
Profile header

Account
Planning preferences
Notifications
Appearance
Integrations
Privacy & Security
Data
About
```

## Stitch Prompt

```text
Design the Profile / Settings screen.

Keep it structured and calm.

Top:
- avatar
- user name
- email
- edit profile

Sections:

Account
Planning preferences
Notifications
Appearance
Integrations
Privacy & Security
Data
About

Use grouped list sections with strong typography hierarchy.

Do not create a giant settings form.
Do not expose technical backend configuration.

Destructive actions such as account deletion should be visually separated
and require confirmation.
```

---

# 65. Global Component State Matrix

Every interactive component must support appropriate states.

## Buttons

```text
Default
Hover
Pressed
Focused
Disabled
Loading
```

## Inputs

```text
Empty
Filled
Focused
Invalid
Valid
Disabled
Read-only
```

## Cards

```text
Default
Pressed
Selected
Completed
Disabled
```

## Schedule Blocks

```text
Upcoming
Current
Completed
Missed
Rescheduled
Locked/Fixed
```

## Navigation

```text
Selected
Unselected
Pressed
Focused
Disabled
```

## Network

```text
Loading
Success
Empty
Error
Offline
Refreshing
```

---

# 66. Content Design Rules

UI copy must be:

- short
- direct
- human
- neutral
- useful

Prefer:

> "Your plan changed"

over:

> "AI has intelligently optimized your schedule!"

Prefer:

> "You have 45 minutes available"

over:

> "Amazing! Let's maximize your productivity!"

Never use fake motivational language unless explicitly part of the product voice.

---

# 67. Data Density Rules

The user should not see every internal model attribute.

### Dashboard

Show approximately:

- 1 next action
- 3–6 schedule items
- 1–3 progress signals
- 1–3 upcoming deadlines

### Detail screens

Reveal additional information progressively.

### Settings

Use grouped sections.

### Analytics

Only add charts when they answer a meaningful planning question.

---

# 68. Brand Consistency Rules

Every screen must share:

```text
Same font
Same color tokens
Same icon family
Same radius system
Same spacing system
Same button system
Same input system
Same motion language
Same navigation logic
Same empty/error/loading patterns
```

A new screen must never invent its own design language.

---

# 69. Anti-Patterns — Strictly Prohibited

Do not introduce:

- purple AI gradients
- blue SaaS templates
- glass cards
- excessive blur
- neon accents
- excessive pills
- giant dashboard charts
- decorative KPI cards
- random illustrations
- emoji as UI icons
- mixed icon families
- excessive shadows
- excessive animation
- huge text on ordinary screens
- tiny text to fit more information
- five different card styles
- multiple competing accent colors
- fake AI explanations
- fake productivity scores
- unnecessary badges
- unnecessary tooltips
- unnecessary modals

---

# 70. Quality Gate Before Any Stitch Screen Is Approved

For each screen verify:

## Visual

- [ ] correct palette
- [ ] correct font
- [ ] correct hierarchy
- [ ] correct spacing
- [ ] correct radii
- [ ] no visual clutter
- [ ] no accidental new colors
- [ ] icon family consistent

## UX

- [ ] primary action obvious
- [ ] no unnecessary decisions
- [ ] information density appropriate
- [ ] empty state considered
- [ ] error state considered
- [ ] loading state considered
- [ ] offline behavior considered where relevant

## Accessibility

- [ ] touch targets
- [ ] contrast
- [ ] focus states
- [ ] semantic meaning
- [ ] text scaling

## Product

- [ ] screen serves one primary purpose
- [ ] aligns with IDEA.md
- [ ] aligns with architecture
- [ ] does not introduce unapproved functionality

---

# 71. Stitch → Flutter Acceptance Gate

A Stitch screen is not implementation-ready merely because it looks good.

Before Flutter implementation:

```text
Stitch output
      ↓
DESIGN.md consistency check
      ↓
Product requirement check
      ↓
Information hierarchy check
      ↓
Mobile usability check
      ↓
Human approval
      ↓
Implementation
```

After implementation:

```text
Flutter screen
      ↓
Run actual application
      ↓
Compare with approved Stitch screen
      ↓
Check all states
      ↓
Check real data lengths
      ↓
Check small screens
      ↓
Check accessibility
      ↓
Approve
```

---

# 72. Design-to-Engineering Handoff

Each approved Stitch screen should eventually produce:

```text
screen-spec
component inventory
states
navigation behavior
API dependencies
empty/error/loading behavior
accessibility requirements
responsive behavior
```

The visual screen alone is not the complete specification.

---

# 73. Final Design North Star

The product should feel like:

> **A calm assistant that helps me decide what to do next.**

Not:

> A dashboard that shows me everything about my life.

The interface should consistently move the user from:

```text
UNDERSTAND
    ↓
DECIDE
    ↓
ACT
    ↓
OBSERVE
    ↓
ADAPT
```

The most important visual principle is:

> **Less interface. More clarity.**

---

# 74. Final Locked Design System

```text
FONT
Schibsted Grotesk

BACKGROUND
#FAF8F4

SURFACE
#FFFEFC

ELEVATED
#EEE9E0

DIVIDER
#C9B89D

PRIMARY TEXT
#171513

SECONDARY TEXT
#3A2E27

BRAND ACCENT
#C97B4A

SUCCESS
#7A9E7E

DARK CANVAS
#171513

DARK SURFACE
#1E1B19

DARK ALT
#262220

NAVIGATION
Today / Plan / Goals / More

ICON FAMILY
Lucide-style outline icons

DESIGN LANGUAGE
Warm + minimal + editorial + calm + functional

PRIMARY PRINCIPLE
Clarity over decoration.

PRODUCT PRINCIPLE
The schedule adapts to the user, and the interface should feel equally
adaptive without becoming unpredictable.
```

---

# 75. Implementation Rule

Any future visual change must preserve the design system unless there is an explicit design decision to revise it.

If a developer or Stitch introduces:

- a new color,
- a new font,
- a new radius,
- a new button style,
- a new navigation pattern,
- a new icon family,
- a new card pattern,

the change must be treated as a **design-system change**, not an isolated screen decision.

The goal is one coherent product.

---

## End of DESIGN.md
