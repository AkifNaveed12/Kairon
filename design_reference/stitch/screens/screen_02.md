# Screen 02 — Welcome / First Introduction

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `02` |
| **Original Screen Name** | `Screen 02 — Welcome / First Introduction` |
| **Original Stitch Screen ID** | `ccf0a61b296e42bdada3eb01d57aa24c` |
| **Resource Name** | `projects/14267675965939396569/screens/ccf0a61b296e42bdada3eb01d57aa24c` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 1768` |
| **Canvas Coordinates (`screenInstances`)** | `x=2322, y=0, width=390, height=884` |
| **Screenshot Reference** | [`screen_02.png`](../screenshots/screen_02.png) (122,456 bytes) |
| **Source Code Reference** | [`screen_02/index.html`](../source_code/screen_02/index.html) (10,825 bytes, 121 lines) |

---

## 2. Screen Purpose

Introduce Kairon's core value proposition alongside a miniature daily schedule preview card.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas font-body-md text-body-md text-textPrimary min-h-screen flex flex-col pt-safe pb-safe selection:bg-accent/20`
- **`<main>` classes:** `flex-1 flex flex-col relative w-full bg-canvas`
- **Header present:** `True` (Kairon | . | Personal | Planning | System)
- **Nav element present:** `False` 

### Headings
- `<h1>`: Your time. Planned intelligently.

### Structural HTML Comments (Sections)
- None

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `Get started`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- None

### Anchor Links (`<a>`)
- None

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:wght@400;500;600;700&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@24,400,0,0`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-dividerMuted`, `bg-dividerMuted/60`, `bg-primary-fixed`, `bg-surface`, `bg-surfaceElevated`, `bg-surfaceElevated/40`, `bg-surfaceElevated/50`, `ring-4`, `ring-surface`, `text-[18px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-center`, `text-headline-lg-mobile`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-left`, `text-on-primary`, `text-primary`, `text-textPrimary`, `text-textSecondary`, `text-textSecondary/60`, `text-textSecondary/70`, `text-textSecondary/80`
- **Border Radii Observed:** `rounded`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-md`, `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** None

---

## 6. Available Interactions

No custom interaction `<script>` (only `<script src="https://cdn.tailwindcss.com">` and `<script id="tailwind-config">`).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** [`dashed_connector_screen_02.svg`](../assets/icons/dashed_connector_screen_02.svg)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (1):** `auto_awesome`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** No inline JS; secondary "I already have an account" link from DESIGN (1).md is absent here (appears on Screen 03).
