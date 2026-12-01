# Screen 05 — Timetable Setup / Import

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `05` |
| **Original Screen Name** | `Screen 05 — Timetable Setup / Import` |
| **Original Stitch Screen ID** | `5aeea88e66144ec2b2d70e50a58363dd` |
| **Resource Name** | `projects/14267675965939396569/screens/5aeea88e66144ec2b2d70e50a58363dd` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 1768` |
| **Canvas Coordinates (`screenInstances`)** | `x=454, y=2024, width=390, height=884` |
| **Screenshot Reference** | [`screen_05.png`](../screenshots/screen_05.png) (105,037 bytes) |
| **Source Code Reference** | [`screen_05/index.html`](../source_code/screen_05/index.html) (11,440 bytes, 153 lines) |

---

## 2. Screen Purpose

Onboarding Step 2 of 5: import fixed weekly commitments via timetable image/PDF upload or choose manual entry.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas min-h-screen text-textPrimary flex flex-col`
- **`<main>` classes:** `flex-1 flex flex-col relative w-full bg-canvas pt-safe pb-safe`
- **Header present:** `False` 
- **Nav element present:** `False` 

### Headings
- `<h1>`: Let’s start with your schedule.
- `<h2>`: Upload your timetable

### Structural HTML Comments (Sections)
- Top Navigation & Header
- Balance spacer for centered brandmark
- 5-Segment Progress Indicator (Screen 05 = Step 2 of 5 Active)
- Editorial Headline & Context
- Primary Upload / Timetable Box
- Tactile Visual Anchor / Icon Container
- Hidden native file input
- Primary CTA Button inside upload container
- Secondary Path: Add Manually
- Contextual Guidance Strip
- Lower Spacer & Auxiliary Actions
- Tertiary Dismissive / Skip
- Reassurance / Privacy Pillar

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `arrow_back`
- `file_upload Import timetable`
- `edit_calendar Add manually`
- `Skip for now`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- `<input type="file">` id=`fileInput` placeholder=`N/A`

### Anchor Links (`<a>`)
- None

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:ital,wght@0,300..900;1,300..900&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@20..48,100..700,0..1,-50..200`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-dividerMuted`, `bg-surface`, `bg-surfaceElevated`, `text-[11px]`, `text-[12px]`, `text-[13px]`, `text-[14px]`, `text-[15px]`, `text-[17px]`, `text-[18px]`, `text-[20px]`, `text-[22px]`, `text-[24px]`, `text-[30px]`, `text-[9px]`, `text-accent`, `text-center`, `text-success`, `text-surface`, `text-textPrimary`, `text-textSecondary`, `text-textSecondary/80`
- **Border Radii Observed:** `rounded-2xl`, `rounded-[10px]`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `hover:opacity-95`

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (2081 characters). See [`screen_05/index.html`](../source_code/screen_05/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (6):** `arrow_back`, `calendar_month`, `edit_calendar`, `file_upload`, `info`, `lock`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** Extracted timetable review and manual entry sub-views are `NOT AVAILABLE` as separate Stitch screens.
