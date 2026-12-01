# Screen 21 — Full Plan / Upcoming Schedule

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `21` |
| **Original Screen Name** | `Screen 21 — Full Plan / Upcoming Schedule` |
| **Original Stitch Screen ID** | `fd4d14b402de414798931791ee2f00ed` |
| **Resource Name** | `projects/14267675965939396569/screens/fd4d14b402de414798931791ee2f00ed` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 4084` |
| **Canvas Coordinates (`screenInstances`)** | `x=5902, y=4265, width=390, height=2042` |
| **Screenshot Reference** | [`screen_21.png`](../screenshots/screen_21.png) (435,631 bytes) |
| **Source Code Reference** | [`screen_21/index.html`](../source_code/screen_21/index.html) (26,667 bytes, 336 lines) |

---

## 2. Screen Purpose

Full Plan / Upcoming Schedule (`Today` / `Week` / `Upcoming`) displaying weekly summary and actionable Tuesday–Thursday task cards (`Move`, `Adjust`, `Open detail`).

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas font-body-md text-body-md text-textPrimary flex flex-col min-h-screen`
- **`<main>` classes:** `flex flex-col relative w-full pt-16 pb-24 bg-canvas px-gutter`
- **Header present:** `True` (Kairon | | | Screen | 21 | — | Full | Plan | / | Upcoming | Schedule | notifications | person ; Plan | Updated | just | now | tune | Settings | Your | upcoming | work | and | calendar | balance | Today | Week | Upcoming)
- **Nav element present:** `True` (home | Today | calendar_today | Plan | adjust | Goals | auto_stories | Resources | settings | Settings)

### Headings
- `<h1>`: Plan
- `<h2>`: Tuesday, Sep 22
- `<h3>`: Two-child node in-order successor swap
- `<h3>`: BST edge case testing & balance factor review
- `<h3>`: API Integration: Postgres Connection Pool
- `<h2>`: Wednesday, Sep 23
- `<h3>`: Step 03: AVL Tree Rotation Logic
- `<h3>`: Database indexing benchmarks
- `<h2>`: Thursday, Sep 24
- `<h3>`: Full Stack API Testing with pytest
- `<h3>`: Tree height validation & LeetCode #110

### Structural HTML Comments (Sections)
- TOP HEADER & CONTEXT
- HORIZON SELECTOR TABS
- DATE NAVIGATION & COMPACT CALENDAR BAR
- 7-Day Strip
- Mon 21
- Tue 22 (Active)
- Wed 23
- Thu 24
- Fri 25
- Sat 26
- Sun 27
- FACTUAL WORKLOAD SUMMARY
- TARGET STATUS CARD
- DAY-BY-DAY UPCOMING SCHEDULE
- ================= DAY 1: TUESDAY, SEP 22 =================
- Fixed Commitment: University Lectures
- Planned Session 1: Two-child node
- Planned Session 2: BST edge case (Rescheduled)
- Fixed Commitment: Gym & Commute
- Planned Session 3: Postgres Connection Pool
- ================= DAY 2: WEDNESDAY, SEP 23 =================
- Fixed Commitment: Team Meeting
- Planned Session 1: AVL Tree Rotation Logic
- Planned Session 2: Database indexing benchmarks
- ================= DAY 3: THURSDAY, SEP 24 =================
- Fixed Commitment: Lectures
- Planned Session 1: Full Stack API Testing
- Planned Session 2: Tree height validation
- CALM REBALANCING NOTICE / FOOTER BANNER

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `notifications`
- `tune Settings`
- `Today`
- `Week`
- `Upcoming`
- `chevron_left`
- `chevron_right`
- `Jump to today`
- `Mon 21`
- `Tue 22`
- `Wed 23`
- `Thu 24`
- `Fri 25`
- `Sat 26`
- `Sun 27`
- `Move`
- `Open detail`
- `Adjust`
- `Open detail`
- `Adjust`
- `Open detail`
- `Move`
- `Open detail`
- `Move`
- `Open detail`
- `Move`
- `Open detail`
- `Move`
- `Open detail`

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
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-canvas/90`, `bg-on-primary`, `bg-primary`, `bg-primary-fixed/40`, `bg-secondary`, `bg-secondary-container`, `bg-success`, `bg-surface`, `bg-surface/60`, `bg-surface/95`, `bg-surfaceElevated`, `bg-transparent`, `ring-2`, `ring-canvas`, `text-[14px]`, `text-[15px]`, `text-[16px]`, `text-[18px]`, `text-[20px]`, `text-[22px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-center`, `text-dividerMuted`, `text-headline-md`, `text-headline-sm`, `text-label-lg` ...
- **Border Radii Observed:** `rounded`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-[0_-2px_12px_rgba(58,46,39,0.04)]`, `shadow-[0_1px_8px_rgba(58,46,39,0.04)]`, `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `backdrop-blur-xl`, `hover:opacity-80`, `opacity-90`

---

## 6. Available Interactions

No custom interaction `<script>` (only `<script src="https://cdn.tailwindcss.com">` and `<script id="tailwind-config">`).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (17):** `adjust`, `arrow_forward_ios`, `auto_stories`, `calendar_today`, `calendar_view_week`, `chevron_left`, `chevron_right`, `flag`, `home`, `lock`, `menu_book`, `notifications`, `person`, `schedule`, `schedule_send`, `settings`, `tune`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** No inline JS; `Move`/`Adjust` rescheduling sheet and dedicated `Settings` screen are `NOT AVAILABLE`.
