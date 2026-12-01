# Screen 06 — Goals & Priorities Setup

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `06` |
| **Original Screen Name** | `Screen 06 — Goals & Priorities Setup` |
| **Original Stitch Screen ID** | `1c56181457c7466e93039222530f64bb` |
| **Resource Name** | `projects/14267675965939396569/screens/1c56181457c7466e93039222530f64bb` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 1768` |
| **Canvas Coordinates (`screenInstances`)** | `x=908, y=2024, width=390, height=884` |
| **Screenshot Reference** | [`screen_06.png`](../screenshots/screen_06.png) (125,692 bytes) |
| **Source Code Reference** | [`screen_06/index.html`](../source_code/screen_06/index.html) (16,810 bytes, 241 lines) |

---

## 2. Screen Purpose

Onboarding Step 3 of 5: capture user goals with category, target date, and priority level.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas text-textPrimary flex flex-col min-h-screen pt-safe pb-safe`
- **`<main>` classes:** `flex-1 flex flex-col relative w-full bg-canvas px-margin`
- **Header present:** `True` (arrow_back | Kairon | Personal | Planning | System)
- **Nav element present:** `False` 

### Headings
- `<h1>`: What are you working toward?

### Structural HTML Comments (Sections)
- Header / Nav
- 5-segment Onboarding Progress Bar
- Editorial Section
- Goal Setup Component
- Contextual Selectors
- Category Pill
- Target Date Pill
- Priority Pill
- Add Goal Button
- Added Goals Interactive Container
- Guidance Callout
- Spacer to push actions to lower region cleanly
- Bottom Actions

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `arrow_back`
- `label Category expand_more`
- `Studies`
- `Learning`
- `Work`
- `Personal`
- `Fitness`
- `Projects`
- `calendar_today Target date`
- `flag Normal priority expand_more`
- `Low priority`
- `Normal priority`
- `High priority`
- `add Add goal`
- `Continue arrow_forward`
- `Skip for now`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- `<input type="text">` id=`goal-title` placeholder=`e.g., Complete Python roadmap, Prepare for exams...`

### Anchor Links (`<a>`)
- None

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:ital,wght@0,400;0,500;0,600;1,400&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@24,400,0,0`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-surface`, `bg-surfaceElevated`, `text-[16px]`, `text-[18px]`, `text-[20px]`, `text-[24px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-center`, `text-headline-lg-mobile`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-left`, `text-textPrimary`, `text-textSecondary`, `text-textSecondary/60`, `text-textSecondary/70`, `text-white`
- **Border Radii Observed:** `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-sm`, `shadow-xl`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `hover:opacity-95`

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (4692 characters). See [`screen_06/index.html`](../source_code/screen_06/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (8):** `add`, `arrow_back`, `arrow_forward`, `calendar_today`, `expand_more`, `flag`, `info`, `label`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** Native date picker modal is simulated via a toggle pill (`End of Month`).
