# Screen 12 — Main Workspace / Today

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `12` |
| **Original Screen Name** | `Screen 12 — Main Workspace / Today` |
| **Original Stitch Screen ID** | `d99d7f60c4644f929cc3876dadebfbbd` |
| **Resource Name** | `projects/14267675965939396569/screens/d99d7f60c4644f929cc3876dadebfbbd` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 2344` |
| **Canvas Coordinates (`screenInstances`)** | `x=1816, y=4265, width=390, height=1173` |
| **Screenshot Reference** | [`screen_12.png`](../screenshots/screen_12.png) (242,075 bytes) |
| **Source Code Reference** | [`screen_12/index.html`](../source_code/screen_12/index.html) (16,560 bytes, 162 lines) |

---

## 2. Screen Purpose

Primary daily execution home screen (`Today`) showing greeting, daily summary, adaptive update banner, `Now` focus card, timeline, and tomorrow teaser.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas font-body-md text-body-md text-textPrimary flex flex-col min-h-screen`
- **`<main>` classes:** `flex flex-col relative w-full pt-16 pb-24 bg-canvas px-gutter`
- **Header present:** `True` (Kairon | | | Today | notifications | person)
- **Nav element present:** `True` (home | Today | calendar_today | Plan | adjust | Goals | auto_stories | Resources | settings | Settings)

### Headings
- `<h1>`: Today
- `<h2>`: Python: Data Structures & OOP
- `<h3>`: Today's Schedule

### Structural HTML Comments (Sections)
- Top Section: Date, Greeting & Daily Summary
- Daily Summary Stat Pill
- Adaptive Notification Banner (Intelligent Adaptation)
- "Now" / Current Session Focus Card
- Left Accent Strip Indicator
- Today's Chronological Schedule / Vertical Timeline
- Timeline List
- Session Item 1 (Past / University)
- Session Item 2 (Buffer)
- Session Item 3 (Current / Active Python)
- Session Item 4 (Fixed Gym)
- Session Item 5 (Rescheduled ML)
- Tomorrow Preview Card

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `notifications`
- `add`
- `Details`
- `close`
- `play_arrow Start session`
- `edit_calendar Something changed?`
- `more_horiz`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- None

### Anchor Links (`<a>`)
- `person`
- `menu_book Python Official Docs`
- `View schedule arrow_forward`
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
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-canvas/90`, `bg-primary`, `bg-surface`, `bg-surface/95`, `bg-surfaceElevated`, `bg-surfaceElevated/70`, `text-[10px]`, `text-[14px]`, `text-[16px]`, `text-[18px]`, `text-[20px]`, `text-[22px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-headline-lg-mobile`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-on-primary`, `text-success`, `text-surface`, `text-textPrimary`, `text-textSecondary`, `text-textSecondary/80`
- **Border Radii Observed:** `after:rounded-full`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-[0_-2px_12px_rgba(58,46,39,0.04)]`, `shadow-[0_1px_8px_rgba(58,46,39,0.04)]`, `shadow-md`, `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `backdrop-blur-xl`, `hover:opacity-95`, `opacity-75`

---

## 6. Available Interactions

No custom interaction `<script>` (only `<script src="https://cdn.tailwindcss.com">` and `<script id="tailwind-config">`).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (19):** `add`, `adjust`, `arrow_forward`, `auto_stories`, `calendar_today`, `check_circle`, `close`, `directions_walk`, `edit_calendar`, `home`, `lock`, `menu_book`, `more_horiz`, `notifications`, `person`, `play_arrow`, `schedule`, `settings`, `tune`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** No inline JS; `href="#"` placeholder links; `Resources` and `Settings` tab screens are `NOT AVAILABLE`.
