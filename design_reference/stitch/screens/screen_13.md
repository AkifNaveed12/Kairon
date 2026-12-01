# Screen 13 — Full Plan / Schedule

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `13` |
| **Original Screen Name** | `Screen 13 — Full Plan / Schedule` |
| **Original Stitch Screen ID** | `1e747ff419fc4963b79031b944399470` |
| **Resource Name** | `projects/14267675965939396569/screens/1e747ff419fc4963b79031b944399470` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 3706` |
| **Canvas Coordinates (`screenInstances`)** | `x=2270, y=4265, width=390, height=1853` |
| **Screenshot Reference** | [`screen_13.png`](../screenshots/screen_13.png) (403,936 bytes) |
| **Source Code Reference** | [`screen_13/index.html`](../source_code/screen_13/index.html) (25,987 bytes, 335 lines) |

---

## 2. Screen Purpose

Full Plan / Schedule horizon view (`Week` / `Day`) showing week workload summary, 7-day carousel, adaptive notice, and multi-day timelines.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas font-body-md text-body-md text-textPrimary flex flex-col min-h-screen`
- **`<main>` classes:** `flex flex-col relative w-full pt-16 pb-24 bg-canvas px-gutter`
- **Header present:** `True` (Kairon | | | Plan | notifications | person)
- **Nav element present:** `True` (home | Today | calendar_today | Plan | adjust | Goals | auto_stories | Resources | settings | Settings)

### Headings
- `<h1>`: Plan
- `<h3>`: Python: Data Structures & OOP
- `<h3>`: ML Basics: Linear Algebra Refresh
- `<h3>`: Python: Binary Search Trees Implementation
- `<h3>`: CS50 Problem Set 3 Review
- `<h3>`: NumPy Array Operations Practice
- `<h3>`: Weekly Knowledge Retention Quiz

### Structural HTML Comments (Sections)
- 1. Top Header & Workspace Title
- 2. Horizon Toggle & Week Control
- View Switcher & Quick Jump
- Segmented Control
- Jump to Today Button
- Week Selector Bar & Factual Workload
- 3. Compact Horizontal Week Days Carousel
- Mon 24 (Today / Active)
- Tue 25
- Wed 26
- Thu 27
- Fri 28
- Sat 29
- Sun 30
- 4. Adaptive Schedule Notice
- 5. Vertical Chronological Agenda
- SECTION A: MONDAY · SEP 24
- Section Header
- Item A.1: Fixed Commitment (Completed)
- Item A.2: Personal Activity / Buffer
- Item A.3: Planned Session (ACTIVE / CURRENT)
- Item A.4: Personal Commitment
- Item A.5: Planned Session (Later Today)
- SECTION B: TUESDAY · SEP 25
- Section Header
- Item B.1: Fixed Lecture
- Item B.2: Planned Session
- Item B.3: Personal Activity
- Item B.4: Planned Review Session
- SECTION C: WEDNESDAY · SEP 26
- Section Header & Milestone Banner
- Milestone Note
- Item C.1: Fixed Lab
- Item C.2: Planned Session
- Item C.3: Planned Knowledge Quiz
- 6. Interaction Footnote & Reassurance

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `notifications`
- `add Add`
- `Week`
- `Day`
- `Today`
- `chevron_left`
- `chevron_right`
- `Mon 24`
- `Tue 25`
- `Wed 26`
- `Thu 27`
- `Fri 28`
- `Sat 29`
- `Sun 30`
- `View details`
- `close`
- `more_horiz`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- None

### Anchor Links (`<a>`)
- `person`
- `homeToday`
- `calendar_todayPlan`
- `adjustGoals`
- `auto_storiesResources`
- `settingsSettings`

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:wght@400;500;600&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@24,400,0,0`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-accent/15`, `bg-accent/40`, `bg-canvas`, `bg-canvas/90`, `bg-primary`, `bg-surface`, `bg-surface/95`, `bg-surfaceElevated`, `bg-surfaceElevated/40`, `bg-surfaceElevated/50`, `bg-surfaceElevated/60`, `bg-surfaceElevated/70`, `bg-textSecondary/20`, `bg-textSecondary/40`, `text-[14px]`, `text-[15px]`, `text-[16px]`, `text-[17px]`, `text-[18px]`, `text-[20px]`, `text-[22px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-center`, `text-headline-lg-mobile`, `text-headline-sm`, `text-label-md`, `text-label-sm` ...
- **Border Radii Observed:** `after:rounded-full`, `rounded-full`, `rounded-lg`, `rounded-md`, `rounded-xl`
- **Shadows Observed:** `shadow-[0_-2px_12px_rgba(58,46,39,0.04)]`, `shadow-[0_1px_8px_rgba(58,46,39,0.04)]`, `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `backdrop-blur-xl`, `opacity-75`

---

## 6. Available Interactions

No custom interaction `<script>` (only `<script src="https://cdn.tailwindcss.com">` and `<script id="tailwind-config">`).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (23):** `add`, `adjust`, `auto_stories`, `calendar_today`, `check`, `chevron_left`, `chevron_right`, `close`, `directions_walk`, `fitness_center`, `flag`, `home`, `info`, `location_on`, `lock`, `menu_book`, `more_horiz`, `notifications`, `person`, `schedule`, `settings`, `shopping_bag`, `tune`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** No inline JS for switching between `Week` and `Day` views.
