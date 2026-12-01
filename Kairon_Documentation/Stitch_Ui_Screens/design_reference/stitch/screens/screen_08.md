# Screen 08 — Resources Setup

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `08` |
| **Original Screen Name** | `Screen 08 — Resources Setup` |
| **Original Stitch Screen ID** | `467ba21c6c4b4ac9b207726127bd954b` |
| **Resource Name** | `projects/14267675965939396569/screens/467ba21c6c4b4ac9b207726127bd954b` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 1850` |
| **Canvas Coordinates (`screenInstances`)** | `x=0, y=4265, width=390, height=925` |
| **Screenshot Reference** | [`screen_08.png`](../screenshots/screen_08.png) (154,937 bytes) |
| **Source Code Reference** | [`screen_08/index.html`](../source_code/screen_08/index.html) (15,266 bytes, 194 lines) |

---

## 2. Screen Purpose

Onboarding Step 5 of 5: attach learning or reference resources (`Course`, `Book`, `Docs`, `Video`, `Website`, `Article`) to a roadmap.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas font-body-md text-body-md text-textPrimary flex flex-col min-h-screen`
- **`<main>` classes:** `flex-1 flex flex-col relative w-full bg-canvas pt-safe pb-safe pl-safe pr-safe`
- **Header present:** `True` (arrow_back | Kairon | Personal | Planning | System)
- **Nav element present:** `False` 

### Headings
- `<h1>`: What will you use to get there?

### Structural HTML Comments (Sections)
- Top Navigation & Global Header
- Back Action
- Brand Lockup
- Balanced spacer
- 5-Segment Onboarding Progress Bar (All 5 Active)
- Main Flow Content Area
- Roadmap Scope Context Pill
- Primary Screen Heading
- Staged Resource Cards Stack
- Staged Resource Item (Dynamic Anchor)
- Primary Add Resource Container
- Resource Input Form
- Compact Type Selector Pills
- Add Button Micro-Action
- Subtle Editorial Separator
- Secondary Import Action Card
- Context Guidance Notice
- Action Section
- Primary Final CTA
- Skip Button
- Assurance Footnote

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `arrow_back`
- `close`
- `Course`
- `Book`
- `Docs`
- `Video`
- `Website`
- `Article`
- `add Add resource`
- `upload_file Import links or bookmarks Paste reading list, syllabus links, or PDF chevron_right`
- `Continue to my plan arrow_forward`
- `Skip for now`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- `<input type="text">` id=`resourceInput` placeholder=`e.g., Python Official Docs, Coursera ML, or textbook`

### Anchor Links (`<a>`)
- None

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:ital,wght@0,400;0,500;0,600;1,400&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@20..48,100..700,0..1,-50..200`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-accent/60`, `bg-canvas`, `bg-surface`, `bg-surfaceElevated`, `text-[10px]`, `text-[12px]`, `text-[13px]`, `text-[15px]`, `text-[16px]`, `text-[18px]`, `text-[19px]`, `text-[20px]`, `text-[22px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-center`, `text-headline-lg-mobile`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-left`, `text-on-primary`, `text-surface`, `text-textPrimary`, `text-textSecondary`
- **Border Radii Observed:** `rounded-2xl`, `rounded-full`, `rounded-lg`, `rounded-md`, `rounded-xl`
- **Shadows Observed:** `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** None

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (1494 characters). See [`screen_08/index.html`](../source_code/screen_08/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (9):** `add`, `alt_route`, `arrow_back`, `arrow_forward`, `chevron_right`, `close`, `info`, `menu_book`, `upload_file`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** Standalone `Resources` tab screen is `NOT AVAILABLE` in the 21 Stitch screens.
