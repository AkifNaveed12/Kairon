# Screen 03 — Authentication

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `03` |
| **Original Screen Name** | `Screen 03 — Authentication` |
| **Original Stitch Screen ID** | `9f307a7bc59948ed8d1c75a1f3434ff6` |
| **Resource Name** | `projects/14267675965939396569/screens/9f307a7bc59948ed8d1c75a1f3434ff6` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 1768` |
| **Canvas Coordinates (`screenInstances`)** | `x=2776, y=0, width=390, height=884` |
| **Screenshot Reference** | [`screen_03.png`](../screenshots/screen_03.png) (94,935 bytes) |
| **Source Code Reference** | [`screen_03/index.html`](../source_code/screen_03/index.html) (10,573 bytes, 118 lines) |

---

## 2. Screen Purpose

Low-friction sign-in/sign-up choice screen offering Google OAuth and Email authentication.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-canvas font-body-md text-body-md text-textPrimary min-h-screen flex flex-col pt-safe pb-safe selection:bg-accent/20`
- **`<main>` classes:** `flex-1 flex flex-col relative w-full bg-canvas`
- **Header present:** `False` 
- **Nav element present:** `False` 

### Headings
- `<h1>`: Welcome to Kairon

### Structural HTML Comments (Sections)
- Top Navigation Affordance
- Central Brand & Authentication Card Area
- Brand Lockup
- Icon Badge
- Wordmark
- Editorial Welcome Narrative
- Action Module
- Continue with Google Button
- Minimal Divider
- Continue with Email Button
- Mode Switch Prompt
- Bottom Legal & Privacy Affordance

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `arrow_back`
- `Continue with Google`
- `mail Continue with email`
- `Create an account`
- `Terms`
- `Privacy Policy`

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
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-accent`, `bg-canvas`, `bg-success`, `bg-surface`, `bg-surfaceElevated`, `bg-textPrimary`, `text-[19px]`, `text-[24px]`, `text-accent`, `text-body-md`, `text-body-sm`, `text-center`, `text-headline-lg-mobile`, `text-headline-md`, `text-label-lg`, `text-label-md`, `text-label-sm`, `text-surface`, `text-textPrimary`, `text-textSecondary`
- **Border Radii Observed:** `rounded-[10px]`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `active:opacity-75`, `hover:opacity-95`

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (547 characters). See [`screen_03/index.html`](../source_code/screen_03/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** [`google_g_logo_screen_03.svg`](../assets/logos/google_g_logo_screen_03.svg)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (2):** `arrow_back`, `mail`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** Actual email/password input form and forgot-password screens are `NOT AVAILABLE` as separate Stitch screens.
