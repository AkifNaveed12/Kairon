# COMPONENTS.md — Kairon Extracted UI Component Catalog

> Cataloged directly from the 21 HTML/Tailwind screen files (`screen_01/index.html`–`screen_21/index.html`) and the Stitch `Calm Adaptive Planning` design system.

---

## 1. Navigation & Chrome Components

### 1.1 Onboarding Top Header & 5-Segment Progress Bar
- **Observed In:** Screens 04, 05, 06, 07, 08, 09
- **Structure:**
  - Row 1: Left `arrow_back` icon button (`40px`–`44px` tap target), centered `Kairon.` + `Personal Planning System` lockup, right spacer (`w-10`) for symmetry.
  - Row 2: 5 equal-width horizontal pill bars (`h-1` / `h-1.5 rounded-full`), filled with `bg-accent` (`#C97B4A`) for completed/active steps and `bg-surfaceElevated` (`#EEE9E0`) or `bg-dividerMuted/40` for remaining steps.
- **Progression Observed:**
  - Screen 04: 1/5 active
  - Screen 05: 2/5 active
  - Screen 06: 3/5 active
  - Screen 07: 4/5 active
  - Screen 08 & 09: 5/5 active

### 1.2 Workspace Top App Bar
- **Observed In:** Screens 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21
- **Variants:**
  - *Root Workspace Bar (Screens 12, 13, 14, 21):* `Kairon` wordmark + context title (`Today`, `Plan`, `Screen 14 — Goals & Roadmaps`, `Screen 21 — Full Plan / Upcoming Schedule`), right `notifications` icon button + `person` avatar/profile link.
  - *Detail / Sub-screen Bar (Screens 11, 15, 16, 17, 18, 19):* Left `arrow_back` / `chevron_left` / `close` navigation link + breadcrumb label (`Roadmaps`, `Python & ML`, `Step Detail`, `Exit`), right `more_horiz` / `more_vert` overflow menu button and `person` icon.
  - *Minimal Header (Screen 20):* `Today` title + `person` avatar button.
- **Styling:** `fixed` or `sticky top-0`, translucent `bg-canvas/90` or `bg-surface/90` with `backdrop-blur-xl`, `pt-safe`.

### 1.3 Bottom Navigation Bar (5-Destination Workspace Dock)
- **Observed In:** Screens 12, 13, 14, 15, 16, 17, 20, 21
- **Destinations:**
  1. `Today` (`home` icon; `calendar_today` in Screen 20)
  2. `Plan` (`calendar_today` icon; `calendar_month` in S17; `event_note` in S20)
  3. `Goals` (`adjust` icon; `flag` in S20)
  4. `Resources` (`auto_stories` on S12, S13, S21; `menu_book` on S14–S17; `folder_open` on S20)
  5. `Settings` (`settings` icon)
- **Styling:** Fixed bottom bar, `bg-surface/95 backdrop-blur-xl`, top border `border-dividerMuted/30`, `shadow-[0_-2px_12px_rgba(58,46,39,0.04)]`, active item in `text-accent` (`#C97B4A`) with indicator dot/pill (`after:rounded-full`), inactive items in `text-textSecondary`.

---

## 2. Buttons & Interactive Triggers

### 2.1 Primary Action Button
- **Observed In:** Screens 02–12, 16, 17, 19, 20
- **Examples:** `Get started`, `Continue`, `Import timetable`, `Add roadmap`, `Continue to my plan`, `Create my plan`, `Use this plan`, `Start session`, `Mark Step Complete`, `Back to Today`.
- **Styling:** `bg-accent` (`#C97B4A`), `text-surface` / `text-white`, `rounded-[10px]` or `rounded-xl`, `min-h-[48px]` / `h-12`, font `label-lg` (`14px`, medium/semibold), `shadow-sm` (or `shadow-[0_4px_16px_rgba(201,123,74,0.22)]` on Screen 11).

### 2.2 Secondary / Outlined Action Button
- **Observed In:** Screens 03, 05, 07, 09, 11, 17, 19, 21
- **Examples:** `Continue with Google`, `Continue with email`, `Add manually`, `Save as draft`, `Adjust plan`, `Reschedule window`, `Move`, `Adjust`, `Open detail`, `View updated schedule`.
- **Styling:** `bg-surface` (`#FFFEFC`) with `border border-dividerMuted` (`#C9B89D`), or `bg-surfaceElevated` (`#EEE9E0`), `text-textPrimary`.

### 2.3 Tertiary / Text / Skip Button
- **Observed In:** Screens 03, 05, 06, 07, 08, 10, 12, 13, 18
- **Examples:** `Skip for now`, `Create an account`, `Terms`, `Privacy Policy`, `Cancel setup`, `Something changed?`, `Details`, `View details`.

### 2.4 Dark Focus Mode Action Controls (Screen 18)
- `Pause session` / `Resume` toggle (`#C97B4A` when active, transitions to `#7A9E7E` when paused via JS).
- `Finish session` (`#262220` surface with subtle border and `flag` icon).

---

## 3. Inputs, Selectors & Form Controls

### 3.1 Text Input & Textarea
- **Goal Title Input (Screen 06):** `#goal-title`, `bg-surface`, `border-dividerMuted`, `rounded-xl`.
- **Resource Input (Screen 08):** `#resourceInput`, `bg-surface`, `border-dividerMuted`, `rounded-xl`.
- **Roadmap Natural-Language Textarea (Screen 07):** `#roadmap-description`, `0 / 400` live character counter, embedded `Voice draft` (`#voice-toggle` simulating `Listening...` state) and `AI arranges into stages` hint.

### 3.2 File Upload Drop Zone
- **Observed In:** Screen 05 (`#dropZone` + hidden `#fileInput`), Screen 07 (`#import-card` + hidden `#roadmap-file-input`), Screen 08 (`Import links or bookmarks` card).
- **Styling:** `border-dashed border-dividerMuted`, `bg-surface`, icon badge (`calendar_month` / `upload_file`), drag-over scale/opacity feedback in Screen 05.

### 3.3 Dropdown & Pill Selectors
- **Screen 04 Domain Selection Cards:** 2-column grid of `data-domain-card` toggle buttons (`University / Studies`, `Learning`, `Work`, `Personal`, `Fitness`, `Projects`). Selected state switches to `bg-surface-bright` + `shadow-[0_0_0_1.5px_#C97B4A]` + accent checkmark pill.
- **Screen 06 Goal Attribute Pills + Dropdown Menus:** `Category` (`Studies`, `Learning`, `Work`, `Personal`, `Fitness`, `Projects`), `Target date` toggle, `Normal priority` (`Low`, `Normal`, `High`).
- **Screen 07 Goal Context Selector:** `#goal-selector` + `#goal-dropdown`.
- **Screen 08 Resource Type Chips:** `Course`, `Book`, `Docs`, `Video`, `Website`, `Article` (`type-pill` toggle group).

### 3.4 Interactive Checklists & Checkboxes
- **Observed In:** Screens 15, 16, 17, 18
- **Behavior:** Tapping toggles `success` (`#7A9E7E`) checkmark fill and `line-through` on task label; Screen 18 also updates live `#checklist-counter` (`X of 4 completed`).

---

## 4. Cards, Banners & Schedule Blocks

### 4.1 Adaptive Planning Banner
- **Observed In:** Screens 11, 12, 13, 14, 15, 16, 17, 18, 19, 20
- **Purpose:** Explains *why* and *what* changed in the schedule (`Plan updated · ML study moved to 8:30 PM...`, `Schedule balanced`, `Plan adjusted automatically`, `Plan updated after your last session`).
- **Styling:** `bg-surfaceElevated` or `bg-surface` with `tune` / `auto_mode` / `alt_route` accent icon, concise 1–2 line summary, optional `Details` / `What changed? (3 adjustments)` accordion or dismiss `close` button.

### 4.2 "Now" / Up Next Focus Hero Card
- **Observed In:** Screens 12, 20
- **Anatomy:** `NOW` / `UP NEXT` time range + duration pill, status badge (`Focused` / `Autonomous`), prominent task title (`h2` / `h3`), goal/roadmap breadcrumb, linked resource chip, primary `Start session` CTA.

### 4.3 Timeline Schedule Blocks
- **Observed In:** Screens 02 (preview), 11, 12, 13, 20, 21
- **Variants:**
  - *Fixed Commitment Block:* `lock` or `fitness_center` icon, muted `bg-surfaceElevated/60` or neutral `bg-surface` treatment, non-negotiable label (`University Lectures & Labs`, `Gym & Recovery`).
  - *Buffer Window:* Dashed or minimal inline row (`directions_walk` / `swap_calls`, `Commute & Personal Buffer`).
  - *Planned / Autonomous Work Block:* `bg-surface` card with `3px`–`4px` left `#C97B4A` accent indicator bar, time + duration, goal/roadmap subtitle, resource tag, optional `Rescheduled` pill or `Move` / `Open detail` buttons (Screen 21).
  - *Completed Block:* `#7A9E7E` (`success`) check icon and subdued contrast.

### 4.4 Goal & Roadmap Cards
- **Goal Summary Card (Screen 14):** Priority + target date eyebrow, title, concise description, linear progress bar (`bg-surfaceElevated` track + `bg-accent` fill), next step highlight row, weekly scheduled session count.
- **Vertical Roadmap Step Timeline (Screen 15):** Connected vertical node sequence (`Completed` `#7A9E7E` check, `Current Step` highlighted card with left accent bar + inline `Mark step complete` checkbox, upcoming numbered nodes `03`–`05`).
- **Resource Row Card (Screens 08, 09, 15, 16, 17, 18):** Resource type icon (`menu_book`, `terminal`, `auto_stories`, `code`, `laptop_chromebook`), title, type/progress metadata, `open_in_new` external link affordance.

---

## 5. Date Pickers, Progress & Modal Components

- **7-Day Horizontal Strip Selector:** Observed in Screens 11 (`Mon 24`–`Sun 30`), 13 (`Mon 24`–`Sun 30`), and 21 (`Mon 21`–`Sun 27`). Active day uses `bg-accent text-surface`.
- **Segmented Horizon Tabs:** `Week | Day` (Screen 13), `Today | Week | Upcoming` (Screen 21), `Active 2 | Planned 1 | Completed 1` (Screen 14).
- **Linear Progress Track:** Used across Screens 01 (`48px` loading bar), 14, 15, 16, 18 (`64% remaining`), 21.
- **Context / Overflow Dropdown Menu:** Observed in Screens 15 (`Edit goal`, `Pause goal`, `Archive goal`) and 16 (`Edit step`, `Reschedule all`, `Skip step`, `Delete step`).
- **Confirmation Dialog (Screen 10):** `#cancel-dialog` modal (`Pause plan creation?`) with `Keep Building` and `Exit to Setup` buttons.
- **Bottom Sheets:** Documented in `DESIGN (1).md` Section 14 (`24px` top corners); **NOT AVAILABLE** as HTML markup in Screens 01–21.
