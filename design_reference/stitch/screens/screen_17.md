# Screen 17 — Task Detail / Focus Session

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `17` |
| **Original Screen Name** | `Screen 17 — Task Detail / Focus Session` |
| **Original Stitch Screen ID** | `2527f9bbb2da41e6a5229a41ef8edc63` |
| **Resource Name** | `projects/14267675965939396569/screens/2527f9bbb2da41e6a5229a41ef8edc63` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 3338` |
| **Canvas Coordinates (`screenInstances`)** | `x=4086, y=4265, width=390, height=1669` |
| **Screenshot Reference** | [`screen_17.png`](../screenshots/screen_17.png) (335,977 bytes) |
| **Source Code Reference** | [`screen_17/index.html`](../source_code/screen_17/index.html) (20,344 bytes, 240 lines) |

---

## 2. Screen Purpose

Task Detail / Focus Session pre-execution view with time window, acceptance scope, checklist, linked resources, notes, and dependencies.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas text-textPrimary font-body-md text-body-md antialiased flex flex-col min-h-screen`
- **`<main>` classes:** `flex flex-col flex-1 relative w-full pt-16 pb-24 bg-canvas`
- **Header present:** `True` (chevron_left | Step | Detail | Goals | more_horiz | person)
- **Nav element present:** `True` (home | Today | calendar_month | Plan | adjust | Goals | menu_book | Resources | settings | Settings)

### Headings
- `<h1>`: Goals
- `<h1>`: Delete node operation & edge cases
- `<h2>`: Python Official Docs: Data Structures
- `<h2>`: LeetCode: Delete Node in a BST #450

### Structural HTML Comments (Sections)
- Hierarchy Eyebrow & Status
- Session Metadata Card
- CTAs
- Adaptive Scheduling Banner
- Task Scope / Narrative
- Checklist Component
- Checked Item
- Active / Next Item
- Item 3
- Item 4
- Connected Visual & Reference Resources
- Resource 1
- Resource 2
- Editorial Note / Observation
- Dependencies & Continuity

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `chevron_leftStep Detail`
- `more_horiz`
- `play_arrow Start session`
- `center_focus_strong Start focus mode Timer & calm mode`
- `Reschedule window`
- `add Add item`
- `add Add note`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- `<input type="checkbox">` id=`N/A` placeholder=`N/A`
- `<input type="checkbox">` id=`N/A` placeholder=`N/A`
- `<input type="checkbox">` id=`N/A` placeholder=`N/A`
- `<input type="checkbox">` id=`N/A` placeholder=`N/A`

### Anchor Links (`<a>`)
- `menu_book Python Official Docs: Data Structures Documentation · Section 5.1 Trees & Lists open_in_new`
- `code LeetCode: Delete Node in a BST #450 Interactive Problem Set · 4 of 8 solved open_in_new`
- `homeToday`
- `calendar_monthPlan`
- `adjustGoals`
- `menu_bookResources`
- `settingsSettings`

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:wght@400;500;600;700&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@20..48,100..700,0..1,-50..200`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-canvas/85`, `bg-canvas/95`, `bg-primary`, `bg-primary-fixed`, `bg-success`, `bg-surface`, `bg-surfaceElevated`, `text-[14px]`, `text-[16px]`, `text-[18px]`, `text-[20px]`, `text-[22px]`, `text-[24px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-center`, `text-headline-md`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-on-primary`, `text-on-primary-fixed`, `text-primary`, `text-success`, `text-surface`, `text-textPrimary` ...
- **Border Radii Observed:** `rounded`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-[0_-2px_12px_rgba(58,46,39,0.05)]`, `shadow-[0_1px_8px_rgba(58,46,39,0.04)]`, `shadow-[0_2px_6px_rgba(58,46,39,0.12)]`, `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `active:opacity-70`, `backdrop-blur-xl`, `hover:opacity-80`

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (1325 characters). See [`screen_17/index.html`](../source_code/screen_17/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (20):** `add`, `adjust`, `arrow_forward`, `calendar_month`, `center_focus_strong`, `check`, `check_circle`, `chevron_left`, `code`, `home`, `menu_book`, `more_horiz`, `open_in_new`, `person`, `play_arrow`, `schedule`, `settings`, `sticky_note_2`, `timelapse`, `tune`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** Reschedule window sheet and Add note modal are `NOT AVAILABLE`.
