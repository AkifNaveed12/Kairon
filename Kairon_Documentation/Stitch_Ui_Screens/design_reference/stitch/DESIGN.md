# DESIGN.md — Kairon Extracted Design System

> Grounded strictly in the retrieved Stitch `get_project` metadata (`designTheme`), `list_design_systems` (`Calm Adaptive Planning`), the project document `DESIGN (1).md`, and the 21 exported HTML/Tailwind screen files (`screen_01`–`screen_21`). Unavailable specifications are explicitly marked `NOT AVAILABLE`.

---

## 1. Project Overview

- **Project Name:** Kairon
- **Stitch Project ID:** `14267675965939396569`
- **Design System Name:** `Calm Adaptive Planning` (`assets/ea548146c11c43d9a05e691f06a01414`, version `1`)
- **Design Purpose:** Mobile-first UI system for an Adaptive Personal Planning System designed to act as a quiet planning assistant (helping users answer what matters now, what to do next, why it is scheduled, how much time remains, and what changed).
- **Overall Visual Direction:** **Warm Editorial Minimalism** — tactile, paper-like surfaces, generous whitespace, warm neutral canvas, espresso text hierarchy, a single muted terracotta-orange brand accent, semantic sage green for completion, and flat/border-first elevation.
- **Design Language:** Light-first (`colorMode: LIGHT`) with `ROUND_EIGHT` (`8px` base roundness), `spacingScale: 2`, `colorVariant: FIDELITY`, and a dedicated dark Focus Mode surface (`#171513` / `#1E1B19` / `#262220`) used in Screen 18.

---

## 2. Color System

### 2.1 Primary Product Tokens (Tailwind `tailwind-config` & `Calm Adaptive Planning`)

| Token | HEX | Role (Observed in `DESIGN (1).md`, `design_systems.json`, and HTML screens) |
|---|---|---|
| `canvas` | `#FAF8F4` | Main application & page background (`bg-canvas`) across Screens 01–17, 19–21 |
| `surface` | `#FFFEFC` | Cards, sheets, input fields, list rows, navigation bars (`bg-surface`) |
| `surfaceElevated` | `#EEE9E0` | Elevated containers, filter chips, pills, progress tracks, secondary buttons (`bg-surfaceElevated`) |
| `dividerMuted` | `#C9B89D` | 1px borders, separators, structural rules, inactive markers (`border-dividerMuted`) |
| `textPrimary` | `#171513` | Primary headings, titles, active tab labels, key metrics (`text-textPrimary`) |
| `textSecondary` | `#3A2E27` | Supporting text, descriptions, metadata, timestamps (`text-textSecondary`) |
| `accent` | `#C97B4A` | Primary CTAs, active nav/tab states, progress fill, active borders, streak/focus dots (`bg-accent`, `text-accent`, `border-accent`) |
| `success` | `#7A9E7E` | Completed tasks/milestones, checked checkboxes, confirmation states (`bg-success`, `text-success`) |

### 2.2 Material-Style Extended Theme Tokens (Present in `tailwind-config` & `designTheme.namedColors`)

| Token | HEX | Token | HEX |
|---|---|---|---|
| `primary` | `#8c4a1e` | `on-primary` | `#ffffff` |
| `primary-container` | `#aa6233` | `on-primary-container` | `#fffbff` |
| `primary-fixed` | `#ffdbc9` | `primary-fixed-dim` | `#ffb68c` |
| `on-primary-fixed` | `#321200` | `on-primary-fixed-variant` | `#723609` |
| `inverse-primary` | `#ffb68c` | `surface-tint` | `#8f4d20` |
| `secondary` | `#44664a` | `on-secondary` | `#ffffff` |
| `secondary-container` | `#c3e9c5` | `on-secondary-container` | `#486a4e` |
| `secondary-fixed` | `#c6ecc8` | `secondary-fixed-dim` | `#aad0ad` |
| `on-secondary-fixed` | `#00210b` | `on-secondary-fixed-variant` | `#2d4e33` |
| `tertiary` | `#00666d` | `on-tertiary` | `#ffffff` |
| `tertiary-container` | `#008189` | `on-tertiary-container` | `#f5feff` |
| `tertiary-fixed` | `#90f2fa` | `tertiary-fixed-dim` | `#73d5de` |
| `on-tertiary-fixed` | `#002022` | `on-tertiary-fixed-variant` | `#004f54` |
| `background` | `#fff8f4` | `on-background` | `#1d1b19` |
| `surface-dim` | `#dfd9d5` | `surface-bright` | `#fff8f4` |
| `surface-variant` | `#e8e1dd` | `on-surface` | `#1d1b19` |
| `on-surface-variant` | `#53433b` | `surface-container-lowest` | `#ffffff` |
| `surface-container-low` | `#f9f2ee` | `surface-container` | `#f3ede9` |
| `surface-container-high` | `#ede7e3` | `surface-container-highest` | `#e8e1dd` |
| `inverse-surface` | `#33302e` | `inverse-on-surface` | `#f6efec` |
| `outline` | `#867369` | `outline-variant` | `#d9c2b6` |
| `error` | `#ba1a1a` | `on-error` | `#ffffff` |
| `error-container` | `#ffdad6` | `on-error-container` | `#93000a` |

### 2.3 Dark / Focus Mode Colors (Observed in `screen_18/index.html` & `DESIGN (1).md`)

| Token / Usage | HEX | Observed Usage |
|---|---|---|
| `darkCanvas` | `#171513` | `<body>` and `<main>` background in Screen 18 (`bg-[#171513]`) |
| `darkSurface` | `#1E1B19` | Focus timer/checklist cards in Screen 18 (`bg-[#1E1B19]`) |
| `darkSurfaceAlt` | `#262220` | Secondary surfaces / unchecked checkbox wells / resource rows in Screen 18 (`bg-[#262220]`) |
| `onDarkPrimary` | `#FAF8F4` / `#FFFEFC` | Primary text in Screen 18 (`text-[#FAF8F4]` in HTML; `#FFFEFC` in `DESIGN (1).md`) |
| Dark border/muted | `#C9B89D` (with opacity) / `#3A2E27` | Subtle dark-mode dividers and secondary borders in Screen 18 |

### 2.4 Third-Party Brand Colors (Observed Only in Screen 03 Google OAuth SVG)

- `#4285F4`, `#34A853`, `#FBBC05`, `#EA4335` (standard Google "G" emblem paths).

---

## 3. Typography System

### 3.1 Font Families

- **Stitch `designTheme` & 18 of 21 HTML Screens (01–13, 17–21):** `Hanken Grotesk` (`headlineFontFamily`, `bodyFontFamily`, `labelFontFamily`).
- **Screens 14, 15, 16 HTML `tailwind-config`:** `["Schibsted Grotesk", "Hanken Grotesk", "sans-serif"]` (loads both `Schibsted Grotesk` and `Hanken Grotesk` from Google Fonts).
- **`DESIGN (1).md` Baseline Specification:** Specifies `Schibsted Grotesk` as the primary typeface.
- **Icon Font (all 21 screens):** `Material Symbols Outlined`.

### 3.2 Exact Tailwind Type Scale (from `designTheme.typography` and all 21 `tailwind-config` blocks)

| Token | Font Family | Font Size | Font Weight | Line Height | Letter Spacing |
|---|---|---|---|---|---|
| `headline-lg` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `32px` | `600` | `40px` | `-0.02em` |
| `headline-lg-mobile` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `26px` | `600` | `34px` | `-0.02em` |
| `headline-md` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `22px` | `600` | `28px` | `-0.01em` |
| `headline-sm` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `18px` | `600` | `24px` | `NOT AVAILABLE` (default) |
| `body-lg` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `16px` | `400` | `24px` | `NOT AVAILABLE` (default) |
| `body-md` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `14px` | `400` | `20px` | `NOT AVAILABLE` (default) |
| `body-sm` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `12px` | `400` | `16px` | `NOT AVAILABLE` (default) |
| `label-lg` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `14px` | `500` | `20px` | `NOT AVAILABLE` (default) |
| `label-md` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `12px` | `500` | `16px` | `0.02em` |
| `label-sm` | `Hanken Grotesk` (or `Schibsted Grotesk` on S14–16) | `11px` | `500` | `14px` | `0.04em` |

### 3.3 Additional Ad-Hoc Sizes Observed in HTML Screens

- Focus Mode countdown timer (`Screen 18`): large `tabular-nums` display timer (`text-[56px]` / `text-[64px]` — exact classes documented in `screen_18.md`).
- Uppercase micro-eyebrows: `uppercase tracking-[0.08em]` (`Screen 01`), `text-[10px]` / `text-[11px]` (`Screens 11–21`).
- Button text styles: Typically `font-label-lg` (`14px`, weight `500` or `font-semibold` `600`), `min-h-[48px]` or `h-12`.

---

## 4. Spacing System

### 4.1 Design System Spacing Tokens (`designTheme.spacing` & `tailwind-config`)

| Token | Value | Pixel Equivalent (16px root) |
|---|---|---|
| `space-xs` | `0.25rem` | `4px` |
| `space-sm` | `0.5rem` | `8px` |
| `space-md` | `0.75rem` | `12px` |
| `space-lg` | `1rem` | `16px` |
| `space-xl` | `1.5rem` | `24px` |
| `gutter` | `1rem` | `16px` |
| `margin` | `1rem` | `16px` |

### 4.2 Observed Screen Dimensions & Layout Spacing

- **Canvas / Viewport Width in Stitch `screenInstances`:** `390px` mobile width across all 21 design screens (`width: 780` at 2x screenshot scale in `list_screens`, heights varying from `1768` up to `4084` for long scrollable timelines).
- **Minimum Viewport Height CSS:** `body { min-height: max(884px, 100dvh); }`
- **Safe Area Helpers:** `.pt-safe { padding-top: env(safe-area-inset-top, 0px); }`, `.pb-safe { padding-bottom: env(safe-area-inset-bottom, 0px); }`
- **Horizontal Page Padding:** `px-margin` (`16px`) or `px-gutter` (`16px`), occasionally `px-4` (`16px`) or `px-5` (`20px`).
- **Workspace Bottom Clearance (for fixed bottom nav):** `pb-24` (`96px`) on Screens 12–17 and 21; `pb-20` (`80px`) on Screen 20.
- **Card Internal Padding:** Typically `p-4` (`16px`), `p-space-lg` (`16px`), or `p-space-md` (`12px`).

---

## 5. Component Design System

*(Full cross-screen catalog is in [COMPONENTS.md](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/COMPONENTS.md).)*

- **Buttons:**
  - *Primary CTA:* `bg-accent` (`#C97B4A`), `text-surface` / `text-white` (`#FFFFFF` / `#FFFEFC`), `rounded-[10px]` or `rounded-xl` (`12px` in Tailwind config), `min-h-[48px]` / `h-12`, weight `500`–`600`.
  - *Secondary Action:* `bg-surface` (`#FFFEFC`) with `border-dividerMuted` (`#C9B89D`) or `bg-surfaceElevated` (`#EEE9E0`), `text-textPrimary`.
  - *Tertiary / Ghost:* Transparent background, `text-textSecondary` (`#3A2E27`), subtle hover/press opacity or `bg-surfaceElevated`.
- **Input Fields & Textareas:** `bg-surface` (`#FFFEFC`), `1px` border in `dividerMuted` (or `outline-variant`), `rounded-xl` / `rounded-[10px]`, focus border transitioning to `accent` (`#C97B4A`), accompanied by pill selectors (Category, Target Date, Priority in Screen 06; Resource Type chips in Screen 08).
- **Cards:** `bg-surface` (`#FFFEFC`), subtle `1px` border (`border-dividerMuted/40` to `/60` or `border-outline-variant`), `rounded-xl` (`12px`) or `rounded-2xl` (`16px`), optional `3px`–`4px` left accent bar (`bg-accent`) for active/planned sessions (Screens 11, 12, 15, 20).
- **Navigation Bars:**
  - *Top App Bar:* Sticky/fixed header (`pt-safe`) with back arrow (`arrow_back` / `chevron_left`) or `Kairon` brand lockup, screen title, `notifications` bell, and `person` avatar/profile trigger.
  - *Bottom Navigation Bar (Screens 12–17, 20, 21):* Fixed 5-item bar (`Today`, `Plan`, `Goals`, `Resources`, `Settings`) with translucent `bg-surface/95 backdrop-blur-xl` and top hairline border. *(Note: `DESIGN (1).md` specifies 4 items `Today | Plan | Goals | More`, whereas all 8 workspace HTML screens implement 5 items.)*
- **Dialogs & Dropdown Menus:**
  - *Confirmation Dialog (Screen 10):* Centered modal (`#cancel-dialog`) with dimmed backdrop and `Keep Building` / `Exit to Setup` actions.
  - *Dropdown / Context Menus (Screens 06, 07, 15, 16):* Positioned `bg-surface` menus with `rounded-xl`, `shadow-xl` / `shadow-md`, `1px` border.
  - *Bottom Sheets:* Documented in `DESIGN (1).md` Section 14 (`24px` top corners); **no rendered bottom sheet markup exists in Screens 01–21 (`NOT AVAILABLE` in HTML exports)**.
- **Tabs / Segmented Controls:** `Week | Day` (`Screen 13`), `Today | Week | Upcoming` (`Screen 21`), `Active | Planned | Completed` (`Screen 14`).
- **Lists & Timelines:** Vertical chronological timelines with time rail, connector line, status dots (`accent`, `success`, `dividerMuted`), fixed-commitment locks (`lock`), buffer rows, and interactive task checklists (`checkbox` toggling strikethrough + `success` fill).

---

## 6. Visual Effects

- **Shadows:** Predominantly flat with ultra-subtle warm-tinted shadows (`rgba(58,46,39,...)`):
  - `shadow-sm` (used 135 times across screens)
  - `shadow-[0_1px_8px_rgba(58,46,39,0.04)]` (cards & elevated bars)
  - `shadow-[0_-2px_12px_rgba(58,46,39,0.04)]` (fixed bottom nav bar)
  - `shadow-[0_1px_2px_rgba(58,46,39,0.03)]` (date chips)
  - `shadow-[0_4px_16px_-2px_rgba(201,123,74,0.32)]` / `shadow-[0_4px_16px_rgba(201,123,74,0.22)]` (selected/primary CTA emphasis on Screens 04, 11)
  - `shadow-[0_0_0_1.5px_#C97B4A]` / `shadow-[0_0_0_1px_rgba(201,184,157,0.55)]` (focus/selection rings on Screen 04)
- **Borders:** `1px` borders using `dividerMuted` (`#C9B89D`) at `30%`–`60%` opacity, `outline-variant` (`#d9c2b6`), or dashed borders (`border-dashed`) for upload drop zones (Screen 05) and empty/buffer states.
- **Backdrop Blur / Opacity:** `backdrop-blur-xl` on sticky headers and fixed bottom navigation bars; `opacity-*` (`0.60`–`0.95`) for inactive/completed rows and hover/active states.
- **Gradients:** **None used** (`0` CSS linear/radial gradients across all 21 screens, adhering strictly to `DESIGN (1).md`).
- **Rounded Corners (Tailwind `tailwind-config` vs. Explicit Classes):**
  - Config tokens: `DEFAULT: 0.25rem (4px)`, `lg: 0.5rem (8px)`, `xl: 0.75rem (12px)`, `full: 9999px`.
  - Explicit arbitrary classes observed: `rounded-[10px]` (buttons/inputs/date chips), `rounded-[16px]` (Screen 11 cards), `rounded-2xl` (`16px` standard Tailwind).
  - Note: `designTheme.designMd` YAML lists `DEFAULT: 0.5rem, md: 0.75rem, lg: 1rem, xl: 1.5rem`, whereas the Tailwind config injected into all 21 HTML files uses `DEFAULT: 0.25rem, lg: 0.5rem, xl: 0.75rem`.

---

## 7. Layout Guidelines

- **Screen Layouts:** Single-column mobile container (`max-w-[390px]` or full-width mobile viewport `390px` in Stitch) with vertical flex flow (`flex flex-col min-h-screen`).
- **Alignment:** Left-aligned editorial typography and cards for all workspace/setup screens; optically centered focal block on Splash (`Screen 01`), Plan Generation (`Screen 10`), and Focus Timer (`Screen 18`).
- **Responsive Behavior:** Designed at `390px` mobile width (`deviceType: MOBILE`); tablet/desktop multi-column rules exist in `DESIGN (1).md` Section 5.4 & 37, **not implemented as responsive breakpoints in the HTML exports** (`NOT AVAILABLE` beyond mobile viewport classes).
- **Scroll Behavior:** `overscroll-behavior: none`, hidden scrollbars (`::-webkit-scrollbar { display: none; }`), horizontal overflow scroll (`overflow-x-auto`) on 7-day strip selectors (Screens 11, 13, 21) and filter chips.
- **Component Positioning:** Sticky top header (`fixed top-0` or `sticky top-0`), scrollable `<main>` body, sticky/fixed bottom CTA footer in onboarding/review (Screens 04–09, 11, 19) or fixed 5-tab bottom navigation in main workspace (Screens 12–17, 20, 21).

---

## 8. Icons and Assets

- **Icon Family:** Google `Material Symbols Outlined` (`76` unique icon ligatures across Screens 02–21).
- **Inline SVG Assets (3 total):**
  1. [`kairon_emblem_screen_01.svg`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/assets/logos/kairon_emblem_screen_01.svg) — `72x72` brand mark (`#171513` frame + rhythm bars, `#C97B4A` focal dot) on Screen 01.
  2. [`dashed_connector_screen_02.svg`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/assets/icons/dashed_connector_screen_02.svg) — `24x24` dashed horizontal connector on Screen 02.
  3. [`google_g_logo_screen_03.svg`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/assets/logos/google_g_logo_screen_03.svg) — `24x24` multicolor Google "G" OAuth logo on Screen 03.
- **Raster Images (`<img>`) / Custom Illustrations:** **None** (`0` `<img>` tags in all 21 screens).
- **External CDN Dependencies:** `https://cdn.tailwindcss.com` and `https://fonts.googleapis.com` (`Hanken Grotesk`, `Schibsted Grotesk`, `Material Symbols Outlined`).

---

## 9. Screen-Specific Design Rules

- **Screen 01 (Splash):** Zero cards, zero buttons, zero shadows; optically centered `72x72` SVG emblem + `Kairon.` wordmark + `48px` (`w-12 h-[2px]`) progress bar with rotating status phrases.
- **Screen 02 (Welcome):** Editorial hero headline `"Your time. Planned intelligently."` with accented second line, embedded static preview card showing a 4-item daily schedule + adaptive spark pill, single primary CTA (`Get started`).
- **Screen 03 (Authentication):** Centered card-style auth actions (`Continue with Google` with multicolor SVG, `or` divider, `Continue with email`), no text inputs on initial auth choice screen.
- **Screens 04–09 (Onboarding Flow):** Shared 5-segment horizontal progress indicator at top, back button (`arrow_back`) + `Kairon` lockup, bottom primary CTA + optional `Skip for now` (or `Save as draft` on Screen 09). Screen 04 uses a 2-column domain selection grid with `#C97B4A` `1.5px` ring on selected cards.
- **Screen 10 (Initial Plan Generation):** No back button; vertical 4-stage pipeline card with completed `#7A9E7E` check nodes and active `#C97B4A` pulsing dot; `Cancel setup` opens `#cancel-dialog` confirmation modal.
- **Screen 11 (Initial Plan Review):** Sticky header labeled `Screen 11 | Initial Plan`, week summary metrics (`11` This week, `8h 30m` Planned time, `2` Active focus), 7-day selector, vertical timeline distinguishing `Fixed Commitment` (`lock`) vs. `Planned Session` (`border-l` / left `#C97B4A` bar).
- **Screens 12–17, 20, 21 (Workspace Shell):** Fixed 5-item bottom nav bar (`Today`, `Plan`, `Goals`, `Resources`, `Settings`) with active `#C97B4A` highlight. Notice Screens 14, 15, 16 carry `"Screen 14 — Goals & Roadmaps"` in their top bar and load `Schibsted Grotesk`.
- **Screen 18 (Focus Mode — Dark Mode):** Uses dark canvas (`#171513`), dark cards (`#1E1B19` / `#262220`), light cream text (`#FAF8F4`), `28:45` countdown timer, `64% remaining` track, `Pause session` / `Finish session` controls, live-updating checklist counter, and no bottom navigation bar.
- **Screen 19 (Session Summary):** Light canvas (`#FAF8F4`), `42 min` vs `45 min` stat comparison, completed vs. remaining split, `Plan updated` adaptive redistribution cards, session note, and `GitHub activity · 1 commit pushed` integration chip.
