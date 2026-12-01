# Screen 18 — Focus Mode / Active Work Session

## 1. Screen Identity & Stitch Metadata

| Field | Value |
|---|---|
| **Screen Number** | `18` |
| **Original Screen Name** | `Screen 18 — Focus Mode / Active Work Session` |
| **Original Stitch Screen ID** | `0e5585e18cc44bb6a22509d07a1aeb14` |
| **Resource Name** | `projects/14267675965939396569/screens/0e5585e18cc44bb6a22509d07a1aeb14` |
| **Screen Type / Device** | `DESIGN` / `MOBILE` |
| **Export Dimensions (`list_screens`)** | `780 x 2334` |
| **Canvas Coordinates (`screenInstances`)** | `x=4540, y=4265, width=390, height=1167` |
| **Screenshot Reference** | [`screen_18.png`](../screenshots/screen_18.png) (211,865 bytes) |
| **Source Code Reference** | [`screen_18/index.html`](../source_code/screen_18/index.html) (17,308 bytes, 245 lines) |

---

## 2. Screen Purpose

Distraction-free Dark Focus Mode (`#171513` canvas) with `28:45` countdown timer, pause/resume toggle, live-counted task checklist, and session resources.

---

## 3. Layout & Structural Hierarchy

- **`<body>` classes:** `bg-[#171513] text-[#FAF8F4] font-body-md text-body-md flex flex-col antialiased`
- **`<main>` classes:** `flex-1 flex flex-col relative w-full pt-16 pb-safe bg-[#171513]`
- **Header present:** `True` (close | Exit | Focus | Mode | more_horiz | person)
- **Nav element present:** `False` 

### Headings
- `<h1>`: Delete node operation & edge cases
- `<h2>`: Task Checklist
- `<h2>`: Session Resources

### Structural HTML Comments (Sections)
- Goal & Breadcrumb Context
- Central Focus Timer Area
- Progress Track
- Primary Session Action Controls
- Pause CTA
- Finish CTA
- Quick Micro Actions
- Interactive Task Checklist Section
- Item 1: Completed
- Item 2: Active / In Progress
- Item 3: Pending
- Item 4: Pending
- Relevant Resources Section
- Adaptive Planning Reassurance Footer Card

---

## 4. UI Elements & Component Hierarchy

### Interactive Buttons (`<button>`)
- `more_horiz`
- `pause Pause session`
- `flag Finish session`
- `edit_note + Add session note`

### Form Inputs (`<input>`, `<textarea>`, `<select>`)
- `<input type="checkbox">` id=`N/A` placeholder=`N/A`
- `<input type="checkbox">` id=`N/A` placeholder=`N/A`
- `<input type="checkbox">` id=`N/A` placeholder=`N/A`
- `<input type="checkbox">` id=`N/A` placeholder=`N/A`

### Anchor Links (`<a>`)
- `closeExit`
- `menu_book Python Official Docs: Data Structures Documentation · Section 5.1 open_in_new`
- `code LeetCode: Delete Node in a BST #450 Interactive Problem Set · 4 of 8 solved open_in_new`

---

## 5. Design Specifications

- **Font Links Loaded:**
  - `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:wght@400;500;600&amp;display=swap`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@20..48,100..700,0..1,-50..200`
  - `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&amp;display=swap`
- **Color Utility Classes Observed:** `bg-[#171513]`, `bg-[#171513]/85`, `bg-[#1E1B19]`, `bg-[#262220]`, `bg-[#7A9E7E]`, `bg-[#C97B4A]`, `bg-accent`, `bg-primary`, `text-[#171513]`, `text-[#7A9E7E]`, `text-[#C97B4A]`, `text-[#C9B89D]`, `text-[#C9B89D]/60`, `text-[#C9B89D]/70`, `text-[#FAF8F4]`, `text-[#FAF8F4]/80`, `text-[#FAF8F4]/90`, `text-[16px]`, `text-[18px]`, `text-[20px]`, `text-[22px]`, `text-[56px]`, `text-body-md`, `text-body-sm`, `text-center`, `text-headline-lg-mobile`, `text-headline-sm`, `text-label-lg`, `text-label-md`, `text-label-sm` ...
- **Border Radii Observed:** `rounded`, `rounded-full`, `rounded-lg`, `rounded-xl`
- **Shadows Observed:** `shadow-[0_1px_8px_rgba(0,0,0,0.12)]`, `shadow-sm`
- **Borders Observed:** None
- **Opacity / Blur Effects:** `backdrop-blur-xl`

---

## 6. Available Interactions

Yes — 1 inline `<script>` block (2080 characters). See [`screen_18/index.html`](../source_code/screen_18/index.html).

---

## 7. Asset Dependencies

- **Extracted SVG Assets:** None (uses `Material Symbols Outlined` font icons only)
- **Raster `<img>` Elements:** None (`0`)
- **Material Symbols Outlined Icons (11):** `check`, `close`, `code`, `edit_note`, `flag`, `menu_book`, `more_horiz`, `open_in_new`, `pause`, `person`, `sync_alt`

---

## 8. Missing or Unavailable Information

- **Original Stitch Prompt:** `NOT AVAILABLE` via Stitch MCP.
- **Explicit Prototype Routing Graph:** `NOT AVAILABLE` via Stitch MCP (`<a>` links use `#` placeholders).
- **Screen-Specific Gaps:** Countdown timer `setInterval` tick is not wired in HTML JS (displays static `28:45`).
