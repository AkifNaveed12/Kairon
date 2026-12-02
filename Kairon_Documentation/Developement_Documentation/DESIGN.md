# DESIGN.md — Kairon Design System (v2)

**Status:** Approved design system baseline — derived from the 21 approved Stitch screens
**Product:** Kairon — Adaptive Personal Planning System
**Client:** Flutter (Android first, iOS-ready)
**Version:** 2.0 (2026-12-01)
**Supersedes:** v1 (pre-Stitch spec, archived verbatim at `Kairon_Documentation/Stitch_Ui_Screens/design_reference/stitch/raw_metadata/DESIGN_1_original.md`)
**Visual reference:** `Kairon_Documentation/Stitch_Ui_Screens/design_reference/stitch/screenshots/screen_01.png … screen_21.png`
**Primary design principle:** Simple, calm, adaptive, useful.

> **How to read this document.** v1 was written *before* the screens existed and served as the Stitch prompt. v2 is written *from* what Stitch produced and the team approved. Where the two disagreed, Section 2 records the decision. The Stitch HTML/Tailwind exports have been removed; this file plus the PNG screenshots are the full hand-off to Flutter. **Flutter code is the implementation source of truth once a screen ships.**

---

# 1. Design Objective & North Star

Kairon must feel like **a calm assistant that helps me decide what to do next** — not a dashboard that shows everything about my life.

Every screen helps the user answer one or more of:

1. What matters now?
2. What should I do next?
3. Why is it scheduled there?
4. How much time do I have?
5. What changed — and why?

Visual priorities (unchanged from v1): clarity over decoration · hierarchy over density · action over information volume · calm over gamification · consistency over novelty · progressive disclosure · whitespace over extra cards · meaningful color only.

**Visual direction: Warm Editorial Minimalism** — paper-like surfaces on a warm neutral canvas, espresso type, one terracotta accent, sage green only for "done", flat border-first elevation.

The user journey the UI encodes:

```text
UNDERSTAND → DECIDE → ACT → OBSERVE → ADAPT
```

---

# 2. Design Decision Record (v1 spec ↔ approved Stitch screens)

| # | Topic | v1 spec said | Stitch screens did | **v2 decision** | Why |
|---|---|---|---|---|---|
| D1 | Typeface | Schibsted Grotesk | Hanken Grotesk on 18/21 screens; Schibsted on S14–16 | **Hanken Grotesk only** | Matches the approved majority; one family rule kept. Swapping is a one-token change in `AppTypography` if the team reverts. |
| D2 | Type scale | 11-step scale (Display 40 … Micro 11) | Material-style 10-step scale (32 … 11) | **Stitch scale (Section 4)** | It's what the screens were tuned against. |
| D3 | Icon family | Lucide outline | Material Symbols Outlined | **Material Symbols Outlined**, weight 400, FILL 0 (FILL 1 only for selected/semantic state) | Native to Flutter (`material_symbols_icons`), matches every screenshot, no SVG pipeline. |
| D4 | Bottom nav | 4 tabs: Today / Plan / Goals / More | 5 tabs: Today / Plan / Goals / Resources / Settings | **5 tabs** (Section 9.3) | Consistent across all 8 workspace screens; Resources is a first-class concept in the product. |
| D5 | Nav icons | — | Inconsistent across screens (`home`/`calendar_today`, `adjust`/`flag`, `auto_stories`/`menu_book`/`folder_open`) | **Normalized** (Section 9.3) | Stitch drift; one mapping only. |
| D6 | Radii | Button/input 10, card 16 | Mostly 12 (`rounded-xl`), some 10 and 16 | **Controls 12, cards 16** (Section 6) | Normalize the drift; 12 dominates the export. |
| D7 | Shadows / blur | Borders before shadows; no glass | Warm-tinted micro-shadows; `backdrop-blur-xl` on bars | **Warm micro-shadows allowed (tokens only). No blur** — bars use 95 % opaque surface instead | Blur is expensive on low-end Android and v1 forbids glass. |
| D8 | Extra palette | 8 locked colors + dark | Material-generated `primary #8c4a1e`, `tertiary #00666d`, etc. in Tailwind config | **Ignored** except `error` | Generated noise; not part of the brand. Teal tertiary is explicitly rejected. |
| D9 | Error color | "introduce locally only if required" | `#BA1A1A` used 3× | **`error #B3412E`** (warm red, Section 3.3) | Needed for form validation/accessibility; warm-shifted so it doesn't fight the palette. |
| D10 | Hero copy | "Plan around your real life." | "Your time. / Planned intelligently." | **Stitch copy** | Approved screen. |
| D11 | Screen set | 21 planned screens incl. Voice, Notifications, Integrations, Settings | 21 screens focused on onboarding → execution → adaptive loop | **Stitch set is "Wave 1"; missing screens become "Wave 2"** (Section 15) | Don't block development on screens not yet designed. |
| D12 | Debug labels | — | Top bars contain "Screen 11 \| Initial Plan", "Screen 14 — Goals & Roadmaps" | **Remove**; titles are just "Plan", "Goals", etc. | Stitch artefacts. |
| D13 | Focus Mode | Optional dark mode | Screen 18 is dark | **Focus Mode is always dark**; app-wide dark theme is later | Contained scope. |

Any future deviation from these tokens is a **design-system change**, not a per-screen choice (see Section 19).

---

# 3. Color System

## 3.1 Core light tokens (locked)

| Token (`AppColors.`) | Hex | Role |
|---|---|---|
| `canvas` | `#FAF8F4` | App/page background, top bars over content |
| `surface` | `#FFFEFC` | Cards, inputs, sheets, list rows, bottom nav |
| `surfaceElevated` | `#EEE9E0` | Fixed-commitment blocks, chips/pills, progress tracks, banners, secondary buttons, icon wells |
| `dividerMuted` | `#C9B89D` | 1px borders (used at 30–60 % opacity), separators, inactive timeline nodes |
| `textPrimary` | `#171513` | Titles, task names, key numbers, active tab label |
| `textSecondary` | `#3A2E27` | Supporting text, metadata, timestamps (often at 60–80 % opacity for tertiary text) |
| `accent` | `#C97B4A` | Primary CTA, active nav/tab, progress fill, "NOW" markers, planned-session left bar, selected day |
| `success` | `#7A9E7E` | Completed tasks/blocks/milestones, checked checkboxes, confirmations |

## 3.2 Derived tokens (use these instead of ad-hoc opacity)

| Token | Value | Observed use |
|---|---|---|
| `accentSubtle` | `#C97B4A` @ 16 % on surface ≈ `#F4E4D8` | "Focus block" pill bg, selected chip bg |
| `accentWash` | `#FFF8F4` | Selected selectable-card fill (S04 domain cards), paired with the 1.5 px accent ring |
| `successSubtle` | `#7A9E7E` @ 16 % ≈ `#E6EDE4` | "Completed" pill bg |
| `textTertiary` | `#3A2E27` @ 64 % | Muted metadata, completed-row text, helper text |
| `dividerSubtle` | `#C9B89D` @ 40 % | Default card border |
| `scrim` | `#171513` @ 40 % | Dialog backdrop |
| `onAccent` | `#FFFEFC` | Text/icons on accent buttons |

## 3.3 Semantic

| Token | Hex | Rule |
|---|---|---|
| `error` | `#B3412E` | Form errors and destructive confirmations only. Always paired with text + icon. Never a brand color. |
| `errorSubtle` | `#B3412E` @ 12 % | Error banner background |

There is **no warning color**. "Rescheduled", "moved", "at risk" use `accent` + an explicit label — rescheduling must never look alarming.

## 3.4 Focus Mode (dark) tokens — Screen 18

| Token | Hex | Role |
|---|---|---|
| `darkCanvas` | `#171513` | Page background |
| `darkSurface` | `#1E1B19` | Timer card, checklist rows |
| `darkSurfaceAlt` | `#262220` | Secondary buttons, icon wells, unchecked checkbox |
| `onDarkPrimary` | `#FAF8F4` | Primary text |
| `onDarkSecondary` | `#C9B89D` | Metadata, labels |
| `accent` / `success` | unchanged | Accent stays `#C97B4A` in dark |

## 3.5 Color rules

- Accent is **scarce**: one primary CTA per screen, the active nav item, progress, and "now/changed" markers. Never a large background, never a gradient, never on every card.
- Green means **done** — nothing else. Not a second brand color.
- Gradients: **none**. Glassmorphism / blur: **none**. Colored glows: **none**.
- Third-party brand color appears only inside third-party logos (Google "G" on auth).
- No widget hard-codes a hex value. `Color(0xFF…)` lives only in `core/theme/app_colors.dart`.

---

# 4. Typography

## 4.1 Family

**Hanken Grotesk** (Google Fonts, SIL OFL) for everything. No second UI family. Numeric displays (timer, stats) use `FontFeature.tabularFigures()`.

Production note: bundle the font files under `mobile/assets/fonts/` (weights 400/500/600/700) rather than fetching at runtime; `google_fonts` is acceptable during early development only, with `GoogleFonts.config.allowRuntimeFetching = false` in release builds.

## 4.2 Scale (`AppTypography.`)

| Token | Size / Line height | Weight | Tracking | Typical use |
|---|---|---|---|---|
| `headlineLg` | 32 / 40 | 600 | −0.02 em | Onboarding/editorial heroes ("Your time.") |
| `headlineLgMobile` | 26 / 34 | 600 | −0.02 em | Page titles on small phones |
| `headlineMd` | 22 / 28 | 600 | −0.01 em | Section heads ("Today's Schedule"), hero task titles |
| `headlineSm` | 18 / 24 | 600 | 0 | Card titles, list group headers |
| `bodyLg` | 16 / 24 | 400 | 0 | Lead paragraphs, timeline task names |
| `bodyMd` | 14 / 20 | 400 | 0 | Default body, descriptions |
| `bodySm` | 12 / 16 | 400 | 0 | Metadata, captions |
| `labelLg` | 14 / 20 | 500 (600 on buttons) | 0 | Buttons, inputs, tabs |
| `labelMd` | 12 / 16 | 500 | +0.02 em | Pills, nav labels, chips |
| `labelSm` | 11 / 14 | 500 | +0.04 em | UPPERCASE eyebrows ("NOW", "TOMORROW", "FOCUS MODE") |
| `display` *(special)* | 56–64 / 1.0 | 600 | −0.03 em, tabular | Focus Mode countdown only |

Observed in screenshots: Today page title ("Today") renders at ~32/600; task titles in the NOW card at 22/600. Uppercase is used only for short eyebrows (`labelSm`, tracking 0.04–0.08 em).

## 4.3 Rules

- Hierarchy through size/weight/color — never by switching fonts.
- Weights in use: 400, 500, 600, 700 (700 only for wordmark/rare emphasis). Never whole screens bold.
- Hero accent pattern: second line in `accent` ("Your time." / **"Planned intelligently."**). Accent ≤ ~30 % of a heading.
- Support system text scaling up to 1.3× without clipping; long titles wrap to 2 lines then ellipsize.

---

# 5. Spacing & Layout

## 5.1 Scale (`AppSpacing.`) — 4 px base

| Token | px |
|---|---|
| `xs` | 4 |
| `sm` | 8 |
| `md` | 12 |
| `lg` | 16 |
| `xl` | 24 |
| `xxl` | 32 |
| `xxxl` | 48 |

`gutter` = `margin` = 16 (horizontal page padding). Comfortable sections may use 20; heroes 24. Never 32 px page padding on phones.

## 5.2 Layout rules (from screens)

- Design width **390 dp**, single column. Respect safe areas (`SafeArea` top/bottom).
- Section spacing: 24–32 between sections, 8–12 between cards in a list, 16 inside cards.
- Workspace screens reserve bottom space for the nav bar (content padding-bottom ≈ 96).
- Onboarding/review screens use a **sticky bottom CTA area** (primary + optional text action), not a bottom nav.
- Horizontal scrolling only for: 7-day strip, filter chips. Hide scrollbars.
- Left-aligned editorial layout everywhere except Splash (S01), Plan Generation (S10) and Focus timer (S18), which are optically centered.
- Tablet: cap content at ~600 dp and center; two-pane later. No separate visual language per platform.

---

# 6. Shape — Radii (`AppRadii.`)

| Token | px | Use |
|---|---|---|
| `xs` | 4 | Progress bars, checkbox, tiny tags |
| `sm` | 8 | Small controls, icon wells, day-strip cells |
| `md` | 12 | **Buttons, inputs, banners, menus** |
| `lg` | 16 | **Cards**, schedule blocks, NOW card |
| `xl` | 24 | Bottom-sheet top corners, dialogs |
| `full` | 999 | Pills/chips, avatar, status badges, nav indicator dot |

Do not pill-shape buttons. Left accent bars on planned blocks are 3–4 px wide and follow the card's left radius.

---

# 7. Elevation (`AppElevation.`)

Mostly flat. Border first, shadow second. Shadows are warm-tinted (`#3A2E27`), never black-heavy, never colored-glow (the Stitch accent-glow CTA shadow is dropped).

| Level | Treatment | Use |
|---|---|---|
| 0 | none | Page, text sections |
| 1 | 1px `dividerSubtle` border | Cards, inputs, rows |
| 2 | border + `0 1px 8px rgba(58,46,39,0.04)` | NOW card, summary pill, elevated cards |
| 3 | `0 -2px 12px rgba(58,46,39,0.04)` | Bottom nav bar (top hairline + shadow) |
| 4 | `0 4px 16px rgba(58,46,39,0.10)` | Menus, dialogs, sheets |

Selection ring: `0 0 0 1.5px accent` (selected domain card S04). Focus ring: 2 px accent outline.

---

# 8. Iconography

- **Material Symbols Outlined** via `material_symbols_icons` (`Symbols.*`). Weight 400 (set once in `ThemeData.iconTheme`; 300 rendered visibly thinner than the approved comps); optical size 20–24.
- FILL 0 everywhere; FILL 1 only for the active nav item or a semantic status (checked, completed).
- Sizes: 16 (inline meta), 18–20 (buttons/rows), 22–24 (bars/nav). Touch target ≥ 44×44 regardless of glyph size.
- No emoji as UI. No mixed icon sets. `auto_awesome` (sparkle) **only** where AI actually ran.

## 8.1 Canonical icon map

| Meaning | Symbol | Meaning | Symbol |
|---|---|---|---|
| Today | `home` | Back | `arrow_back` |
| Plan | `calendar_month` | Close / Exit | `close` |
| Goals | `adjust` | More | `more_horiz` |
| Resources | `menu_book` | Notifications | `notifications` |
| Settings | `settings` | Profile | `person` |
| Add | `add` | Edit | `edit` |
| Fixed commitment | `lock` | Time / scheduled | `schedule` |
| Buffer / commute | `directions_walk` | Gym/fitness | `fitness_center` |
| Plan changed | `tune` | Moved/redistributed | `alt_route` / `sync_alt` |
| Completed | `check_circle` | Info | `info` |
| Start session | `play_arrow` | Pause | `pause` |
| Finish | `flag` | Note | `edit_note` |
| Voice | `mic` | Upload / import | `upload_file` |
| External link | `open_in_new` | Privacy / secure | `lock` / `verified_user` |
| AI assist (real AI only) | `auto_awesome` | Code resource | `code` |

## 8.2 Brand assets (keep)

- `assets/logos/kairon_emblem_screen_01.svg` — 72×72 emblem (espresso frame + rhythm bars + accent dot). Use for splash and app icon source.
- Wordmark: "Kairon" in Hanken Grotesk 600–700 + accent-colored period/dot ("Kairon.").
- `assets/logos/google_g_logo_screen_03.svg` — official Google "G" for the auth button only.
- `dashed_connector_screen_02.svg` is decorative and replaced by a Flutter `CustomPainter`; not needed as an asset.

---

# 9. Components

Each component lists anatomy, tokens, and states. Build them in `mobile/lib/shared/widgets/` **only when a second feature needs them** (until then they live inside the feature).

## 9.1 Buttons

| Variant | Spec | Examples |
|---|---|---|
| **Primary** | bg `accent`, text `onAccent` `labelLg/600`, radius `md`, min height 48 (52 for sticky CTAs), full-width in forms/CTAs, optional leading icon (gap 8) | Get started, Continue, Create my plan, Use this plan, Start session, Mark step complete |
| **Secondary** | bg `surface` + 1px `dividerMuted` border, text `textPrimary` — or bg `surfaceElevated` w/o border on cards | Continue with Google/email, Add manually, Adjust plan, Reschedule window, Move, Open detail |
| **Tertiary / text** | no bg, text `textSecondary` (or `accent` for inline links like "Details", "View schedule →") | Skip for now, Save as draft, Cancel setup, Something changed? |
| **Icon button** | 40–44 square, radius `md`, transparent or `surface` with border (e.g., the "+" on Today) | add, notifications, more_horiz |
| **Dark (Focus)** | Primary = accent; secondary = `darkSurfaceAlt` with subtle border | Pause session / Finish session |
| **Destructive** | Secondary style + `error` text/icon, always behind a confirm dialog | Delete step, Delete account |

States: default · pressed (≈8 % darker overlay, no bounce/scale) · focused (2 px accent ring) · disabled (38 % opacity, no accent) · loading (spinner replaces label, width locked, no double submit). Only **one** primary button per screen region.

## 9.2 Top bars

1. **Workspace root bar** (S12, S13, S14, S21): left "Kairon•" wordmark + `|` + section title (`Today`/`Plan`/`Goals`); right `notifications` icon + 40 px accent-filled avatar (`person`). Background `canvas`, sticky, hairline on scroll.
2. **Detail bar** (S15–S17, S19): `arrow_back`/`close` + breadcrumb label ("Roadmaps", "Python & ML", "Step Detail"), right `more_horiz` + avatar.
3. **Onboarding bar** (S04–S09): `arrow_back` left, centered "Kairon." lockup, right spacer; below it the **5-segment progress bar** (segments 4 px high, radius full, gap 6; filled = `accent`, empty = `surfaceElevated`).
4. **Focus bar** (S18): `close` "Exit", centered "• FOCUS MODE" eyebrow, `more_horiz` + avatar, on `darkCanvas`.

## 9.3 Bottom navigation (workspace shell)

5 destinations, fixed, bg `surface` @ 95 %, top hairline `dividerSubtle`, elevation level 3, height 64 + safe area.

| Tab | Icon | Screens |
|---|---|---|
| Today | `home` | S12, S20 |
| Plan | `calendar_month` | S13, S21 |
| Goals | `adjust` | S14, S15, S16, S17 |
| Resources | `menu_book` | Wave 2 |
| Settings | `settings` | Wave 2 |

Active: icon + label `textPrimary`/`accent`, 4 px accent dot under the label. Inactive: `textSecondary`. Implemented with `go_router` `StatefulShellRoute` so each tab keeps its own stack. Hidden on onboarding, plan generation, and Focus Mode.

## 9.4 Cards & banners

- **Base card:** `surface`, radius `lg`, 1px `dividerSubtle`, padding 16. Whole-card tap when one destination; secondary actions in a `more_horiz` menu — never 3–4 visible buttons.
- **NOW / Up-next hero card** (S12, S20): 4 px left accent bar · eyebrow "● NOW · 17:00 – 18:15 (1H 15M)" in `accent labelSm` · status pill ("Focused") · title `headlineMd` · context line "Roadmap: … · Stage 1" `bodyMd textSecondary` · resource chip (`surfaceElevated`, `menu_book` icon) · full-width primary "Start session". Elevation 2.
- **Daily summary pill** (S12): "3 planned sessions · 2h 45m" left, "1 of 3 completed" right, linear progress beneath.
- **Adaptive banner** (S11–S20): `surfaceElevated`, radius `md`, leading `tune` icon in `textSecondary`, **bold lead** ("Plan updated") + one-line reason, trailing accent "Details" link and optional `close`. Max 2 lines; expanded detail lives on S20/Rescheduling view. Appears **only when something materially changed**.
- **Goal card** (S14): eyebrow (priority · target date), title, one-line outcome, progress bar + %, "Next step" row, "N sessions this week". No more than one metric row.
- **Resource row** (S08, S15–S18): 40 px icon well (`surfaceElevated`, type icon), title, "Type · progress" meta, trailing `open_in_new`.
- **Summary/edit card** (S09): label, value, trailing "Edit" text button.
- **Stat trio** (S11, S19): three equal columns — big number `headlineMd`, caption `bodySm`. Max three. No KPI grids elsewhere.

## 9.5 Schedule blocks (the core component)

One `ScheduleBlock` widget, variant by state:

| Variant | Visual |
|---|---|
| **Fixed commitment** | bg `surfaceElevated`, no border, `lock` icon before time, "Fixed Commitment" label right, text `textPrimary`/`textSecondary` |
| **Buffer** | bg `surface`, minimal, trailing contextual icon (`directions_walk`), no accent |
| **Planned (upcoming)** | bg `surface`, 1px border, `schedule` icon + time in `accent`, title `bodyLg/600`, context line, optional "Next up" pill, `more_horiz` |
| **Current / in progress** | as planned + 3–4 px left accent bar + "IN PROGRESS" `labelSm accent` |
| **Completed** | text dimmed to `textTertiary`, `check_circle` + "Completed" in `success` |
| **Rescheduled** | as planned + "Rescheduled" pill (`accentSubtle`) — reason on tap. Never alarming. |
| **Missed** | as planned, dimmed, "Missed" label + action "Reschedule". No red. |
| **Locked (manual)** | as planned + small `lock` icon; scheduler won't move it |

Time format: `09:00 – 15:30 (6h 30m)`. Status is always text + icon, never color alone.

## 9.6 Timeline & roadmap progression

- **Day timeline** (S12, S20): stacked `ScheduleBlock`s, 8–12 gap; optional time rail with a "now" marker line in `accent`.
- **Roadmap steps** (S15): vertical node line (`dividerMuted`), node states — completed (`success` filled check), current (accent ring + card with left accent bar + "Mark step complete" checkbox + "Details"), upcoming (numbered "03" in `dividerMuted` outline).
- **Generation pipeline** (S10): vertical 4–5 stage list; done = `success` check, active = pulsing `accent` dot (1.2 s, reduced-motion → static), pending = `dividerMuted` dot.

## 9.7 Inputs & selectors

- **Text field / textarea:** `surface`, 1px `dividerMuted`, radius `md`, height 48–52, label above, helper below. Focus → `accent` border. Error → `error` border **+** message + icon. Character counter for limited fields ("0 / 400").
- **Selectable domain card** (S04): 2-column grid, icon + label; selected = 1.5 px accent ring + accent check badge.
- **Attribute pills** (S06): Category / Target date / Priority pills in `surfaceElevated`, open a menu or sheet.
- **Type chips** (S08): single-select, `surfaceElevated` → selected `accentSubtle` + `accent` text.
- **Upload drop zone** (S05, S07): dashed 1.5 px `dividerMuted`, radius `lg`, icon well + title + one-line hint + primary action.
- **Checkbox** (S15–S18): 22 px, radius `xs`; checked = `success` fill + white check, label gets strikethrough + `textTertiary`.
- **Voice draft toggle** (S07): inline secondary pill with `mic`; listening state = accent text "Listening…" + subtle pulse.

## 9.8 Date & horizon controls

- **7-day strip** (S11, S13, S21): cells 48×64, radius `sm`, weekday `labelSm` + date `headlineSm`; selected = `accent` bg + `onAccent` text; today (unselected) = accent dot.
- **Segmented control** (`Week | Day`, `Today | Week | Upcoming`, `Active 2 | Planned 1 | Completed 1`): track `surfaceElevated`, radius `md`, selected segment `surface` + elevation 1, label `labelLg` 600.
- **Week pager:** "Sep 24 – Sep 30" with chevrons + "Jump to today" text action.

## 9.9 Progress

Linear only (4–6 px, radius full): track `surfaceElevated`, fill `accent` (in progress) or `success` (complete). Pair with text ("8 of 20 steps · 40%"). No circular rings except the Focus timer card's linear bar.

## 9.10 Overlays

- **Menu** (S15, S16): `surface`, radius `md`, elevation 4, items 48 high, icon + label, destructive last with `error`.
- **Dialog** (S10 cancel): radius `xl`, scrim, title + one sentence + two actions (primary right).
- **Bottom sheet** (not in Stitch, needed for quick edits/reschedule): radius `xl` top, drag handle, `surface`.
- **Snackbar:** `textPrimary` bg, `canvas` text, optional accent action ("Undo").

## 9.11 System states (every network-backed screen)

| State | Pattern |
|---|---|
| Loading | Skeletons shaped like the content (no full-screen spinners except S01/S10) |
| Empty | Small icon · short title · one sentence · one primary action |
| Error | "Couldn't load today's plan" · "Your data is safe. Try again." · Retry. Never raw errors/IDs |
| Offline | Non-blocking strip: "Offline · Last synced 8 min ago"; cached data stays readable; queued actions marked pending |
| Refreshing | Pull-to-refresh, keep content visible |

---

# 10. Motion (`AppMotion.`)

- `fast` 150 ms (press, toggle), `medium` 220 ms (expand, banners), `slow` 300 ms (route, sheet). Curve: `Curves.easeOutCubic` (enter), `easeInCubic` (exit).
- Allowed: fade/slide, checkbox fill, progress fill, single pulse dot on active states, short "what moved" highlight when the plan changes.
- Banned: bounce, elastic, scale-down on press, perpetual floating, parallax, spinning neural/AI visuals.
- Respect `MediaQuery.disableAnimations` (reduced motion → instant).

---

# 11. Content & Voice

Short, direct, human, factual. Never judge the user, never hype the AI.

| Prefer | Avoid |
|---|---|
| "Plan updated · ML study moved to 8:30 PM to preserve your commute buffer." | "AI optimized your schedule! 🚀" |
| "You worked for 42 minutes." | "Amazing job!!" |
| "Couldn't load today's plan. Your data is safe." | "Error 500" |
| "Building your plan" → "Your plan is ready" | "Our neural engine is thinking…" |

Loading copy for generation (S10) must reflect real backend stages: *Understanding your goals → Checking your schedule → Organizing your roadmap → Finding realistic time → Creating your plan.* Don't claim AI work that isn't happening.

---

# 12. Accessibility

- Touch targets ≥ 44×44; contrast ≥ 4.5:1 body, 3:1 large text (`textSecondary` on `canvas` passes; `textTertiary` only for non-essential meta).
- Status never by color alone (icon + label).
- `Semantics` labels on all icon-only buttons; logical reading order; visible focus.
- Text scaling to 1.3× tested on 360 dp width; reduced motion honored.
- Note: white text on `accent` (#C97B4A) is ~3.2:1 → use **labelLg 600 (≥14 px bold)** on primary buttons, which qualifies as large/bold text; don't put small body copy on accent.

---

# 13. Flutter Theme Implementation Contract

```text
mobile/lib/core/theme/
├── app_colors.dart       // Section 3 — the only place hex values exist
├── app_typography.dart   // Section 4 — TextTheme built from Hanken Grotesk
├── app_spacing.dart      // Section 5
├── app_radii.dart        // Section 6
├── app_elevation.dart    // Section 7 (BoxShadow lists)
├── app_motion.dart       // Section 10
└── app_theme.dart        // ThemeData.light() + focusDarkTheme, ColorScheme mapping, component themes
```

- Map tokens into `ColorScheme` (`primary`=accent, `onPrimary`=onAccent, `surface`=surface, `error`=error, `outline`=dividerMuted…) **and** expose a `ThemeExtension<KaironColors>` for tokens Material has no slot for (`surfaceElevated`, `success`, `accentSubtle`, `textTertiary`).
- Configure `FilledButtonTheme`, `OutlinedButtonTheme`, `TextButtonTheme`, `InputDecorationTheme`, `NavigationBarTheme`, `CardTheme`, `ChipTheme`, `DialogTheme`, `BottomSheetTheme`, `SnackBarTheme` so screens rarely pass style parameters.
- Material 3 on; disable splash ripples globally (`splashFactory: NoSplash.splashFactory`) and use subtle overlay highlights instead (calm feel).
- Golden tests for `ScheduleBlock`, `NowCard`, `AdaptiveBanner`, buttons in all states.

---

# 14. Screen Specifications (Wave 1 — approved Stitch screens)

Format per screen: **Purpose · Layout (top→bottom) · Key components · Actions/navigation · States & data**. Screenshot = `stitch/screenshots/screen_NN.png`. Route names are the planned `go_router` paths.

### Module A — Entry & Authentication

**S01 · Splash** — `/splash`
- Purpose: brand moment while bootstrap runs (config, session restore). ≤ 1.5 s target.
- Layout: centered emblem (72) + "Kairon." wordmark + "PERSONAL PLANNING SYSTEM" eyebrow; bottom: 48×2 accent progress line + rotating status phrase.
- No cards, buttons, shadows. Routes to Welcome (no session) / Today (session) / Onboarding (session, setup incomplete).

**S02 · Welcome** — `/welcome`
- Layout: logo lockup + eyebrow → hero "Your time." / "**Planned intelligently.**" (`headlineLg`, line 2 accent) → body paragraph → static **schedule preview card** (TODAY · date · "4 commitments" pill; 4 rows with dot rail, time, type pill Fixed / Focus block / Habit / Goal, duration; footer "✦ Plan automatically adapted to your free slots") → primary "Get started" → 4-dot page indicator.
- The preview card is illustrative and built from real `ScheduleBlock` styling (no image).

**S03 · Authentication** — `/auth`
- Layout: back + "Adaptive Space" badge → lockup + "Welcome to Kairon" + one-line narrative → **Continue with Google** (secondary, Google G) → "or" divider → **Continue with email** (secondary) → "New to Kairon? Create an account" → footer Terms · Privacy Policy.
- Data: Supabase Auth (Google OAuth + email magic link/password). Email flow opens a separate email/password step (to be designed with the same input spec).

### Module B — Guided Onboarding (5 steps, shared onboarding bar + sticky CTA)

**S04 · Step 1 — Personalization** — `/onboarding/domains`
- "Let's make Kairon yours." → "What do you want to manage with Kairon?" / "Choose all that apply" → 2-col selectable domain cards: University/Studies, Learning, Work, Personal, Fitness, Projects → Continue + reassurance "You can change this anytime in settings".
- Data: `profiles.domains` (generic categories — never hard-code one user type).

**S05 · Step 2 — Timetable** — `/onboarding/timetable`
- "Let's start with your schedule." → dashed drop zone (`calendar_month`, "Upload your timetable", image/PDF, **Import timetable** primary) → **Add manually** secondary → info guidance strip → Skip for now → privacy line (`lock`).
- Upload → backend extraction job → **review screen** of extracted recurring events (Wave 2 design; must exist before save — AI output is never saved unreviewed).

**S06 · Step 3 — Goals & Priorities** — `/onboarding/goals`
- "What are you working toward?" → goal entry card (title input + Category / Target date / Priority pills + "Add goal") → list of added goals → guidance callout → Continue / Skip.

**S07 · Step 4 — Roadmap / Learning Path** — `/onboarding/roadmap`
- "How do you want to get there?" → goal context selector → natural-language textarea (0/400) with **Voice draft** toggle and hint "AI arranges into stages" → "or" → **Import existing roadmap** card (file) → "Create manually step by step" link → Add roadmap / Skip.
- AI path returns a *proposed* staged roadmap that the user confirms/edits.

**S08 · Step 5 — Resources** — `/onboarding/resources`
- Context pill "For roadmap: …" → "What will you use to get there?" → staged resource card(s) → add form (URL/title input + type chips Course/Book/Docs/Video/Website/Article + Add resource) → "or" Import links or bookmarks → **Continue to my plan** / Skip.

### Module C — Plan Synthesis

**S09 · Review & Confirm** — `/onboarding/review`
- "Ready to build your plan?" → 4 summary cards with Edit (Goals, Roadmap, Resources, Fixed schedule) → trust banner (`verified_user`) → **Create my plan** / Save as draft.

**S10 · Plan Generation** — `/onboarding/generating`
- No back. "Kairon" header → "Building your plan" → pipeline card (5 stages, Section 9.6) → context pill "Considering: 2 goals · 1 roadmap · 3 resources · Fixed schedule" → reassurance copy → **Cancel setup** (text) → dialog "Pause plan creation?" [Keep building] [Exit to setup].
- Data: async job (`POST /schedule/generate` → job id → poll/stream status). Stage labels map to real job phases.

**S11 · Initial Plan Review** — `/onboarding/plan-review`
- "Your plan is ready" → protected-commitments info banner → stat trio (sessions this week · planned time · active focus) → 7-day strip → selected-day timeline (fixed / buffer / planned blocks) → sticky **Use this plan** / Adjust plan.

### Module D — Workspace: Today & Plan (bottom nav visible)

**S12 · Today** — `/today` *(home)*
- Root bar → "Good afternoon" / **Today** / date + `+` icon button → daily summary pill with progress → adaptive banner (dismissible) → **NOW card** → "Today's Schedule" + "Something changed?" chip → timeline (Section 9.5 variants) → "TOMORROW · Tue, Sep 25 — 2 sessions · 2h planned — View schedule →".
- Answers the dashboard questions in ≤ 5 s. No charts, KPI grids, or productivity scores.
- Actions: Start session → S17/S18 · Details / Something changed? → S20 (change explanation) · View schedule → S13 · `+` → quick add (sheet).

**S13 · Plan (Week/Day)** — `/plan`
- Root bar → "Plan" + Add → segmented Week|Day + "Today" jump → week pager with "11 sessions · 8h 30m" → 7-day strip → adaptive banner → day-grouped timelines ("Monday · Sep 24" …) with milestone tags.
- Answers: when am I busy, where is usable time, where is load concentrated.

### Module E — Goals, Roadmaps, Work Breakdown

**S14 · Goals hub** — `/goals`
- Root bar → "Goals" + "+ New goal" → segmented Active n | Planned n | Completed n → pacing banner ("5 sessions scheduled this week across 2 active goals") → goal cards → Planned section → Completed "View archive".

**S15 · Goal Detail / Roadmap** — `/goals/:goalId`
- Detail bar ("Roadmaps", menu: Edit / Pause / Archive goal) → header card (status · priority · target date · sessions this week) → adaptive banner → overall progress ("8 of 20 steps · 40%") → **Roadmap Steps** vertical progression → Resources (n) + Add link → "Upcoming work in your plan" + "See all scheduled work in Plan".

**S16 · Roadmap Step Detail / Work Breakdown** — `/goals/:goalId/steps/:stepId`
- Breadcrumb bar (menu: Edit step / Reschedule all / Skip step / Delete step) → step card (Estimated 4h 30m · Logged 1h 45m · 3 of 6 tasks 50 %) → banner "Schedule balanced" → **Work Breakdown (6)** checklist + Add task → Scheduled Sessions (3) + See plan → Resources (2) → primary **Mark step complete**.

### Module F — Execution & Adaptive Loop

**S17 · Task Detail** — `/tasks/:taskId`
- Detail bar → eyebrow "Goal · Step 02 · BST Implementation" + "Scheduled" pill → title → session meta card ("Today · 17:00 – 17:45 (45 min)") → action stack: **Start session** (primary), "Start focus mode · Timer & calm mode" (secondary), "Reschedule window" (secondary) → "Plan in sync" banner → Scope & acceptance → Checklist (4) + Add item → Resources (2) → Notes → Flow & context (dependencies).

**S18 · Focus Mode** (dark) — `/focus/:sessionId` (full-screen, no bottom nav)
- Focus bar → breadcrumb eyebrow + "● Active Focus" pill → task title (white, `headlineLg`) → **timer card** (`display` 28:45, "remaining of 45 min planned session", linear progress, "16m 15s elapsed · 64 % remaining") → [Pause session] [Finish session] → "+ Add session note" → Task Checklist "1 of 4 completed · Auto-saves" → Session Resources → footer "Plan in sync." note.
- Engineering: timer state survives backgrounding (persist start/pause timestamps, not a ticking counter); keep-awake optional; checklist writes go through the offline queue.

**S19 · Session Summary & Plan Update** — `/sessions/:sessionId/summary`
- `close` bar "Session Complete" → hero "Session complete — You worked for 42 minutes." → stat trio (Planned 45 · Actual 42 · Checklist 2/4) → Completed in this session → Remaining work (1h estimated) → **Plan updated** section (deadline held, rescheduled slots "Tomorrow 14:30", "Friday 16:00", info line) → Session note → GitHub activity chip (only if integration connected; worded as activity, not proof) → Back to Today / View updated schedule.
- This is the visual proof of the product loop: **execute → observe → reschedule → explain.**

**S20 · Updated Today / Adaptive Review** — `/today?changed=1` (same route as S12, change-expanded state)
- Minimal header → "Monday, Sep 21 · Plan updated · Just now" → Adaptive Update card with expandable **"What changed? (3 adjustments)"** list (completed / moved / shifted to tomorrow, each with before → after) → Up next card → Today's Timeline (incl. Rescheduled blocks) → Continuing tomorrow → View full schedule in Plan.
- This screen **is** the v1 "Rescheduling Explanation" (v1 §61) realised as a state of Today, not a separate page.

**S21 · Plan — Upcoming** — `/plan?horizon=upcoming`
- Root bar → "Plan" · "Updated just now" · `tune` Settings → segmented Today | Week | Upcoming → pager + 7-day strip → "This week" summary (12 sessions · 7h 30m · 3 goals + roadmap target progress) → day groups with fixed blocks and adaptive task cards (Move / Adjust / Open detail).
- S13 and S21 are one `PlanScreen` with a horizon parameter, not two codebases.

---

# 15. Wave 2 — screens still to design (same system, no new patterns)

Required by IDEA.md/V1 scope but not in the Stitch set. Design them with this document before building:

| Screen | Notes |
|---|---|
| Email sign-in / sign-up form | ✅ Built — `/auth/email` (sign-in, sign-up, forgot password) |
| Timetable extraction **review** | Mandatory confirm step after S05 import |
| Roadmap AI **proposal review** | Mandatory confirm step after S07 AI/voice |
| Voice input (standalone sheet) | Idle → Listening → Processing → Preview → Confirm; not a chatbot |
| Resources tab | ✅ Built — grouped by goal, goal filter chips, reuses resource row; add/edit sheets come with backend Phase 5 |
| Settings / Profile | ✅ Built — profile card · Account · Planning · Notifications · Integrations · Privacy & data · About · Sign out · Delete account (confirm dialog). Row editors land with their backend phases; Appearance omitted until a second theme exists |
| Notifications | Grouped list; categories: upcoming session, deadline, schedule change, missed work, weekly review, integration status |
| Integrations | Rows: Google Calendar, GitHub, Notion, YouTube — optional, status + connect/manage, privacy note. (n8n is internal infra — **not** a user-facing integration.) |
| Quick add / reschedule sheets | Bottom sheets per 9.10 |
| Empty / error / offline variants | Per 9.11 for S12, S13, S14 |

---

# 16. Navigation Map

```text
Splash ─┬─ (no session) ── Welcome ── Auth ── Onboarding S04→S05→S06→S07→S08 ── S09 Review ── S10 Generating ── S11 Plan review ──┐
        ├─ (session, setup incomplete) ── resume onboarding                                                                      │
        └─ (session) ─────────────────────────────────────────────────────────────────────────────────────────────────────────────┤
                                                                                                                                  ▼
                         ┌──────────────────────────── Workspace shell (bottom nav) ───────────────────────────────┐
                         │ Today (S12/S20)   Plan (S13/S21)   Goals (S14→S15→S16)   Resources*   Settings*        │
                         └─────────────────────────────────────────────────────────────────────────────────────────┘
Task detail (S17) ── Focus mode (S18, full-screen) ── Session summary (S19) ── Today (S20 state)
```

Deep links (`kairon://task/:id`, notification taps) resolve into the shell with the correct tab stack.

---

# 17. Anti-patterns (strict)

Purple/blue SaaS gradients · glass/blur · neon/glow · emoji icons · mixed icon sets · KPI grids · decorative charts · fake productivity scores · fake "AI insights" · sparkles as decoration · pill-shaped everything · more than one card style per purpose · multiple competing accents · red for rescheduling · huge text on ordinary screens · tiny text to fit more · debug labels like "Screen 14 —" in UI · hard-coded hex values in widgets.

---

# 18. Quality Gates

**Before building a screen:** matches screenshot · tokens only · one primary action · states (loading/empty/error/offline) defined · data source/API known.

**Before merging a screen:** run on a 360 dp and a 412 dp device · compare to screenshot side-by-side · text scale 1.3× · reduced motion · TalkBack pass on primary flow · golden tests for new shared components · no new colors/fonts/radii/icons.

---

# 19. Change Control

A new color, font, radius, shadow, icon family, button style, card pattern, or navigation pattern is a **design-system change**: update this document (and the Decision Record in §2) first, then code. Screens never invent local design language.

> **Less interface. More clarity.**

## End of DESIGN.md
