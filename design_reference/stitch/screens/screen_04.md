# Screen 04 — Onboarding / Personalization

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `04` |
| **Original Screen Name** | `Screen 04 — Onboarding / Personalization` |
| **Original Stitch Screen ID** | `c097fdefe4ed40889cb5010b99454367` |
| **Resource Name** | `projects/14267675965939396569/screens/c097fdefe4ed40889cb5010b99454367` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 1768` |
| **Canvas Coordinates (`screenInstances`)** | `x=0, y=2024, width=390, height=884` |
| **Screenshot Reference** | [`screen_04.png`](../screenshots/screen_04.png) (139,009 bytes) |
| **Source Code Reference** | [`screen_04/index.html`](../source_code/screen_04/index.html) (16,782 bytes, 228 lines) |

---

## 2. Screen Purpose

Onboarding Step 1 of 5: multi-select life domains (`University / Studies`, `Learning`, `Work`, `Personal`, `Fitness`, `Projects`) to personalize planning.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas text-textPrimary font-body-md text-body-md antialiased min-h-screen flex flex-col`
- **`<main>` classes:** `flex-1 flex flex-col relative w-full bg-canvas pt-safe pb-safe px-margin`
- **Header present:** `True` (arrow_back | Kairon | Personal | Planning | System)
- **Nav element present:** `True` ()

### Headings
- `<h1>`: Let’s make Kairon yours.
- `<h2>`: What do you want to manage with Kairon?

### Structural HTML Comments (Sections)
- Top Navigation & Branding
- Balance spacer for symmetric header centering
- 5-Step Progress Bar
- Headline & Editorial Intro Copy
- Category Section Header
- Category Selection 2-Column Grid
- Card 1: University / Studies (Selected)
- Card 2: Learning (Selected)
- Card 3: Work (Unselected)
- Card 4: Personal (Selected)
- Card 5: Fitness (Unselected)
- Card 6: Projects (Unselected)
- Bottom Primary Action & Reassurance

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `arrow_back`
- `school check University / Studies Active focus`
- `menu_book check Learning Active focus`
- `work_outline check Work Career & roles`
- `person_outline check Personal Active focus`
- `favorite_border check Fitness Health & vitality`
- `folder_open check Projects Side quests`
- `Continue arrow_forward`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- None

### Anchor Links (`<a>`)
- None

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:ital,wght@0,300..900;1,300..900&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@20..48,100..700,0..1,-50..200`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-dividerMuted/60`, `bg-surface`, `bg-surface-bright`, `border-none`, `text-[11px]`, `text-[12px]`, `text-[13px]`, `text-[14px]`, `text-[15px]`, `text-[16px]`, `text-[17px]`, `text-[19px]`, `text-[20px]`, `text-[24px]`, `text-[26px]`, `text-[28px]`, `text-[9px]`, `text-accent`, `text-body-md`, `text-center`, `text-left`, `text-surface`, `text-textPrimary`, `text-textSecondary`, `text-textSecondary/60`
- **Border Radii Observed:** `rounded-2xl`, `rounded-[10px]`, `rounded-full`, `rounded-lg`
- **Shadows Observed:** `shadow-[0_0_0_1.5px_#C97B4A]`, `shadow-[0_0_0_1px_rgba(201,184,157,0.55)]`, `shadow-[0_4px_16px_-2px_rgba(201,123,74,0.32)]`
- **Borders Observed:** `border-none`
- **Opacity / Blur Effects:** `hover:opacity-95`, `opacity-85`

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (2433 characters). See [`screen_04/index.html`](../source_code/screen_04/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (9):** `arrow_back`, `arrow_forward`, `check`, `favorite_border`, `folder_open`, `menu_book`, `person_outline`, `school`, `work_outline`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** Target route for `Continue` button is `NOT AVAILABLE`.
