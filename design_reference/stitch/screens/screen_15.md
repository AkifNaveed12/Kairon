# Screen 15 — Goal Detail / Roadmap

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `15` |
| **Original Screen Name** | `Screen 15 — Goal Detail / Roadmap` |
| **Original Stitch Screen ID** | `259cb2f3c744496ca64f001f628f2e28` |
| **Resource Name** | `projects/14267675965939396569/screens/259cb2f3c744496ca64f001f628f2e28` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 3930` |
| **Canvas Coordinates (`screenInstances`)** | `x=3178, y=4265, width=390, height=1965` |
| **Screenshot Reference** | [`screen_15.png`](../screenshots/screen_15.png) (477,326 bytes) |
| **Source Code Reference** | [`screen_15/index.html`](../source_code/screen_15/index.html) (25,326 bytes, 339 lines) |

---

## 2. Screen Purpose

Goal Detail / Roadmap screen showing overall progress, adaptive adjustment banner, vertical step sequence, linked resources, and upcoming planned sessions.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas font-body-md text-body-md text-textPrimary flex flex-col min-h-screen`
- **`<main>` classes:** `flex flex-col relative w-full pt-16 pb-24 bg-canvas px-gutter`
- **Header present:** `True` (Kairon | | | Screen | 14 | — | Goals | & | Roadmaps | notifications | person)
- **Nav element present:** `True` (home | Today | calendar_today | Plan | adjust | Goals | menu_book | Resources | settings | Settings)

### Headings
- `<h1>`: Python & Machine Learning
- `<h2>`: Roadmap Steps
- `<h3>`: Python Syntax & Foundations
- `<h3>`: Binary Search Trees Implementation
- `<h3>`: Linear Algebra & Vector Operations
- `<h3>`: NumPy & Pandas Data Pipeline
- `<h3>`: Neural Network Architectures
- `<h2>`: Resources (3)
- `<h2>`: Upcoming Work in Your Plan

### Structural HTML Comments (Sections)
- Interactive Top Action Bar
- Dropdown Context Menu (Hidden by default)
- Goal Header Card
- Target & Meta Tags
- Adaptive Planning State Banner
- Overall Roadmap Progress
- Clean Minimal Progress Track
- Roadmap Section (Core Visual Center)
- Timeline Sequence
- Step 01: Completed
- Step 02: Featured Current Step
- Subtle Left Accent Ribbon
- Workload Metadata
- Completion Toggle Trigger
- Step 03: Upcoming
- Step 04: Upcoming
- Step 05: Milestone
- Linked Resources Section
- Resource 1
- Resource 2
- Resource 3
- Upcoming Scheduled Work for this Goal
- Plan item 1
- Plan item 2
- Plan item 3
- Direct Navigation to Plan
- Interactive JavaScript for micro-interactions

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `notifications`
- `more_horiz`
- `edit Edit goal`
- `pause_circle Pause goal`
- `archive Archive goal`
- `add Add step`
- `Add link`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- `<input type="checkbox">` id=`step2-complete` placeholder=`N/A`

### Anchor Links (`<a>`)
- `person`
- `arrow_back Roadmaps`
- `Details arrow_forward`
- `menu_book Python Official Docs & OOP Spec Documentation · Active · 60% reviewed open_in_new`
- `terminal LeetCode Trees & Graphs Problem Set Problem set · Active · 8 of 15 solved open_in_new`
- `auto_stories FastAPI Backend Architecture Guide Reference book · Not started open_in_new`
- `See all scheduled work in Plan arrow_forward`
- `homeToday`
- `calendar_todayPlan`
- `adjustGoals`
- `menu_bookResources`
- `settingsSettings`

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:wght@400;500;600&amp;family=Schibsted+Grotesk:wght@400;500;600;700&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `accent-accent`, `bg-accent`, `bg-canvas`, `bg-canvas/90`, `bg-primary`, `bg-secondary-container`, `bg-secondary-container/50`, `bg-success`, `bg-surface`, `bg-surface/95`, `bg-surfaceElevated`, `text-[15px]`, `text-[16px]`, `text-[18px]`, `text-[20px]`, `text-[22px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-error`, `text-headline-lg-mobile`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-left`, `text-on-primary`, `text-on-secondary-container`, `text-success`, `text-textPrimary` ...
- **Border Radii Observed:** `after:rounded-full`, `rounded`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-[0_-2px_12px_rgba(58,46,39,0.04)]`, `shadow-[0_1px_8px_rgba(58,46,39,0.04)]`, `shadow-md`, `shadow-sm`, `shadow-xl`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `backdrop-blur-xl`, `opacity-60`, `opacity-75`, `opacity-80`, `opacity-90`

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (1174 characters). See [`screen_15/index.html`](../source_code/screen_15/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (23):** `add`, `adjust`, `archive`, `arrow_back`, `arrow_forward`, `auto_stories`, `calendar_today`, `check`, `edit`, `event`, `event_repeat`, `flag`, `home`, `menu_book`, `more_horiz`, `notifications`, `open_in_new`, `pause_circle`, `person`, `schedule`, `settings`, `terminal`, `tune`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** Edit/Pause/Archive goal sheets are `NOT AVAILABLE`.
