# Screen 07 — Roadmap / Learning Path Setup

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `07` |
| **Original Screen Name** | `Screen 07 — Roadmap / Learning Path Setup` |
| **Original Stitch Screen ID** | `b5594a8cfb1d4359a66df94a787dcbcb` |
| **Resource Name** | `projects/14267675965939396569/screens/b5594a8cfb1d4359a66df94a787dcbcb` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 1822` |
| **Canvas Coordinates (`screenInstances`)** | `x=0, y=3098, width=390, height=910` |
| **Screenshot Reference** | [`screen_07.png`](../screenshots/screen_07.png) (159,478 bytes) |
| **Source Code Reference** | [`screen_07/index.html`](../source_code/screen_07/index.html) (18,868 bytes, 276 lines) |

---

## 2. Screen Purpose

Onboarding Step 4 of 5: define a learning/execution roadmap via natural language, simulated voice draft, file import, or step-by-step manual template.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas text-textPrimary font-body-md text-body-md min-h-screen flex flex-col pt-safe pb-safe`
- **`<main>` classes:** `flex-1 flex flex-col relative w-full bg-canvas`
- **Header present:** `True` (arrow_back | Kairon | Personal | Planning | System)
- **Nav element present:** `False` 

### Headings
- `<h1>`: How do you want to get there?

### Structural HTML Comments (Sections)
- Top Navigation & Brand Header
- Balance spacer for symmetric centering
- 5-Segment Onboarding Progress Bar
- Editorial Headline & Supporting Copy
- Goal Association Context Pill
- Goal Picker Dropdown (Hidden initially)
- Main Roadmap Intake Options
- Option 1: Natural Language & Voice Container
- Textarea Utility Bottom Bar
- OR Divider with Minimal Lines
- Option 2: Import Existing Roadmap Card
- Hidden File Input for Import Trigger
- Secondary Manual Flow Affordance
- Context Reassurance Callout Card
- Bottom Actions

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `arrow_back`
- `center_focus_strong Python & Machine Learning expand_more`
- `Python & Machine Learning check`
- `Quarterly Product Strategy check`
- `Endurance & Half-Marathon check`
- `mic Voice draft`
- `upload_file Import existing roadmap PDF, curriculum link, or syllabus image chevron_right`
- `add_circle Create manually step by step`
- `Add roadmap arrow_forward`
- `Skip for now`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- `<textarea type="textarea">` id=`roadmap-description` placeholder=`Tell Kairon how you want to reach your goal... e.g., Start with foundational concepts, then practical exercises, followed by a capstone project.`
- `<input type="file">` id=`roadmap-file-input` placeholder=`N/A`

### Anchor Links (`<a>`)
- None

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:wght@400;500;600;700&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@24,400,0,0`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-canvas/40`, `bg-primary-fixed/30`, `bg-surface`, `bg-surfaceElevated`, `text-[10px]`, `text-[11px]`, `text-[12px]`, `text-[15px]`, `text-[16px]`, `text-[17px]`, `text-[18px]`, `text-[20px]`, `text-[22px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-center`, `text-headline-lg-mobile`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-left`, `text-surface`, `text-textPrimary`, `text-textSecondary`, `text-textSecondary/80`
- **Border Radii Observed:** `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `opacity-0`

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (5441 characters). See [`screen_07/index.html`](../source_code/screen_07/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (10):** `add_circle`, `arrow_back`, `arrow_forward`, `center_focus_strong`, `check`, `chevron_right`, `expand_more`, `info`, `mic`, `upload_file`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** Standalone voice-input screen from DESIGN (1).md is `NOT AVAILABLE` (voice draft is embedded inline here).
