# Screen 20 — Updated Daily Plan / Adaptive Schedule Review

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `20` |
| **Original Screen Name** | `Screen 20 — Updated Daily Plan / Adaptive Schedule Review` |
| **Original Stitch Screen ID** | `34d83dd3be6f41238768a6305cf4c21d` |
| **Resource Name** | `projects/14267675965939396569/screens/34d83dd3be6f41238768a6305cf4c21d` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 4082` |
| **Canvas Coordinates (`screenInstances`)** | `x=5448, y=4265, width=390, height=2041` |
| **Screenshot Reference** | [`screen_20.png`](../screenshots/screen_20.png) (391,740 bytes) |
| **Source Code Reference** | [`screen_20/index.html`](../source_code/screen_20/index.html) (22,466 bytes, 338 lines) |

---

## 2. Screen Purpose

Post-session Updated Daily Plan (`Today`) highlighting `Plan updated after your last session`, 3-item `What changed?` breakdown, `Up Next` card, and updated timeline.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas font-body-md text-textPrimary antialiased`
- **`<main>` classes:** `relative w-full pt-16 pb-20 bg-canvas min-h-screen`
- **Header present:** `True` (Today | person)
- **Nav element present:** `True` (calendar_today | Today | event_note | Plan | flag | Goals | folder_open | Resources | settings | Settings)

### Headings
- `<h1>`: Today
- `<h2>`: Today's Schedule
- `<h3>`: Plan updated after your last session
- `<h3>`: Single-child node splice & pointer rewire
- `<h3>`: Today's Timeline
- `<h3>`: Adapted Today
- `<h3>`: Continuing Tomorrow

### Structural HTML Comments (Sections)
- Screen Header & Context
- Adaptive Plan Update Banner
- Up Next Hero Action Card
- Today's Chronological Timeline
- Timeline Root Container
- Continuous Background Track Line
- Item 1: Fixed University Lecture
- Item 2: Fixed Lunch
- Item 3: Completed Session
- Item 4: Fixed Lab Session
- Item 5: Buffer
- Item 6: Up Next (Active Session)
- Item 7: Fixed Dinner
- Item 8: Rescheduled Study Slot
- Item 9: Rest
- Updated for You / Movement Summary
- Continuing Tomorrow Preview

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `What changed? (3 adjustments) expand_more`
- `play_arrow Start session`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- None

### Anchor Links (`<a>`)
- `View full schedule in Plan arrow_forward`
- `calendar_todayToday`
- `event_notePlan`
- `flagGoals`
- `folder_openResources`
- `settingsSettings`

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:wght@400;500;600&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@20..48,100..700,0..1,-50..200`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-accent/10`, `bg-canvas`, `bg-outline`, `bg-primary`, `bg-success`, `bg-surface`, `bg-surface/80`, `bg-surfaceElevated`, `text-[10px]`, `text-[12px]`, `text-[13px]`, `text-[15px]`, `text-[16px]`, `text-[18px]`, `text-[20px]`, `text-[24px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-headline-lg-mobile`, `text-headline-md`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-left`, `text-on-primary`, `text-outline`, `text-success` ...
- **Border Radii Observed:** `rounded`, `rounded-2xl`, `rounded-[10px]`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-[0_-1px_8px_rgba(0,0,0,0.04)]`, `shadow-[0_1px_8px_rgba(0,0,0,0.04)]`, `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `active:opacity-80`, `active:opacity-95`, `backdrop-blur-xl`

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (448 characters). See [`screen_20/index.html`](../source_code/screen_20/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (16):** `arrow_forward`, `auto_mode`, `calendar_today`, `check`, `check_circle`, `description`, `event_note`, `expand_more`, `flag`, `folder_open`, `lock`, `person`, `play_arrow`, `schedule`, `settings`, `update`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** `What changed?` accordion toggle JS is `NOT AVAILABLE` (rendered expanded).
