# Screen 14 — Goals & Roadmaps

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `14` |
| **Original Screen Name** | `Screen 14 — Goals & Roadmaps` |
| **Original Stitch Screen ID** | `7c4671d7b7c440c7b0f0b9aebf543d6f` |
| **Resource Name** | `projects/14267675965939396569/screens/7c4671d7b7c440c7b0f0b9aebf543d6f` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 2966` |
| **Canvas Coordinates (`screenInstances`)** | `x=2724, y=4265, width=390, height=1483` |
| **Screenshot Reference** | [`screen_14.png`](../screenshots/screen_14.png) (318,373 bytes) |
| **Source Code Reference** | [`screen_14/index.html`](../source_code/screen_14/index.html) (19,966 bytes, 208 lines) |

---

## 2. Screen Purpose

Goals & Roadmaps hub displaying `Active`, `Planned`, and `Completed` goals with progress bars, next steps, and weekly scheduled effort.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas font-body-md text-body-md text-textPrimary flex flex-col min-h-screen`
- **`<main>` classes:** `flex flex-col relative w-full pt-16 pb-24 bg-canvas px-gutter`
- **Header present:** `True` (Kairon | | | Screen | 14 | — | Goals | & | Roadmaps | notifications | person ; Active | Horizons | & | Roadmaps | Goals | add | + | New | goal | What | you're | working | toward.)
- **Nav element present:** `True` (home | Today | calendar_today | Plan | adjust | Goals | menu_book | Resources | settings | Settings)

### Headings
- `<h1>`: Goals
- `<h2>`: Python & Machine Learning
- `<h2>`: Semester Exam Preparation
- `<h3>`: Planned
- `<h4>`: Build Personal Portfolio
- `<h3>`: Completed

### Structural HTML Comments (Sections)
- Top Section: Header & Action
- Filter / State Segment
- Summary Banner (Adaptive Planning Connection)
- Primary Content: Active Goals List
- Goal 1: Python & Machine Learning
- Eyebrow Row
- Title & Concise Outcome
- Roadmap Progress Track
- Next Step Indicator Container
- Schedule Connection Footer
- Goal 2: Semester Exam Prep
- Eyebrow Row
- Title & Concise Outcome
- Roadmap Progress Track
- Next Step Indicator Container
- Schedule Connection Footer
- Goal 3 / Planned Section
- Completed Section
- Reassurance / Contextual Microcopy

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `notifications`
- `add + New goal`
- `Active 2`
- `Planned 1`
- `Completed 1`
- `more_horiz`
- `more_horiz`
- `more_horiz`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- None

### Anchor Links (`<a>`)
- `person`
- `View archive`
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
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-canvas/90`, `bg-primary`, `bg-secondary-container`, `bg-surface`, `bg-surface/95`, `bg-surfaceElevated`, `bg-surfaceElevated/60`, `text-[10px]`, `text-[11px]`, `text-[12px]`, `text-[13px]`, `text-[14px]`, `text-[15px]`, `text-[17px]`, `text-[18px]`, `text-[20px]`, `text-[22px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-center`, `text-dividerMuted`, `text-headline-lg-mobile`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-on-primary` ...
- **Border Radii Observed:** `after:rounded-full`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-[0_-2px_12px_rgba(58,46,39,0.04)]`, `shadow-[0_1px_8px_rgba(58,46,39,0.04)]`, `shadow-inner`, `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `backdrop-blur-xl`

---

## 6. Available Interactions

No custom interaction `<script>` (only `<script src="https://cdn.tailwindcss.com">` and `<script id="tailwind-config">`).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (17):** `add`, `adjust`, `arrow_right_alt`, `calendar_today`, `check_circle`, `chevron_right`, `event`, `event_available`, `flag`, `home`, `menu_book`, `more_horiz`, `notifications`, `person`, `schedule`, `settings`, `tune`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** No inline JS; `+ New goal` modal and archived goals screen are `NOT AVAILABLE`.
