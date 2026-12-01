# SOURCE_CODE_INVENTORY.md — Kairon Stitch Source Code Inventory

> Inventory of all source code and document files retrieved from Stitch project `14267675965939396569` via `download_file`.

---

## 1. Format Overview

- **Exported Format from Stitch:** Self-contained HTML5 documents (`text/html`) using **Tailwind CSS Play CDN** (`https://cdn.tailwindcss.com`), an inline `<script id="tailwind-config">` design-token configuration, custom `<style>` `@layer base` safe-area rules, Google Fonts links, and vanilla JavaScript `<script>` blocks (present on 15 of 21 screens).
- **Project Document:** 1 Markdown file (`DESIGN (1).md`, `text/markdown`).
- **Unsupported / Unavailable Formats in Stitch:** Separate `.css`, `.js`, React/JSX/TSX, or Flutter/Dart exports are **NOT AVAILABLE** from Stitch MCP for this project (`download_file` exposes only `html` / `text/markdown` and `screenshot` PNGs).

---

## 2. File Inventory (22/22 Files Retrieved)

| # | Stitch Title | Stitch ID | Local File | Size | Lines | Inline JS |
|---|---|---|---|---:|---:|---|
| 00 | `DESIGN (1).md` | `16590470084492223305` | [`DESIGN (1).md`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/document_design_md/DESIGN%20%281%29.md) | 53,252 B | 3,178 | N/A (Markdown) |
| 01 | Screen 01 — Splash Screen | `9fddebf9833346db88645ab535686f32` | [`screen_01/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_01/index.html) | 8,395 B | 89 | Yes (progress bar & status phrase loop) |
| 02 | Screen 02 — Welcome / First Introduction | `ccf0a61b296e42bdada3eb01d57aa24c` | [`screen_02/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_02/index.html) | 10,825 B | 121 | No |
| 03 | Screen 03 — Authentication | `9f307a7bc59948ed8d1c75a1f3434ff6` | [`screen_03/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_03/index.html) | 10,573 B | 118 | Yes (button tap scale feedback) |
| 04 | Screen 04 — Onboarding / Personalization | `c097fdefe4ed40889cb5010b99454367` | [`screen_04/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_04/index.html) | 16,782 B | 228 | Yes (domain card multi-select toggle) |
| 05 | Screen 05 — Timetable Setup / Import | `5aeea88e66144ec2b2d70e50a58363dd` | [`screen_05/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_05/index.html) | 11,440 B | 153 | Yes (file picker, drag-drop, parsing simulation) |
| 06 | Screen 06 — Goals & Priorities Setup | `1c56181457c7466e93039222530f64bb` | [`screen_06/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_06/index.html) | 16,810 B | 241 | Yes (dropdowns, date pill toggle, dynamic goal list) |
| 07 | Screen 07 — Roadmap / Learning Path Setup | `b5594a8cfb1d4359a66df94a787dcbcb` | [`screen_07/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_07/index.html) | 18,868 B | 276 | Yes (goal picker, char counter, voice sim, file attach) |
| 08 | Screen 08 — Resources Setup | `467ba21c6c4b4ac9b207726127bd954b` | [`screen_08/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_08/index.html) | 15,266 B | 194 | Yes (type chip selector, staged resource card) |
| 09 | Screen 09 — Review & Confirm Setup | `0dc0f9cb787c4ab99b761432520449e0` | [`screen_09/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_09/index.html) | 15,402 B | 214 | Yes (primary CTA synthesis feedback) |
| 10 | Screen 10 — Initial Plan Generation | `fe42a615f4834fb49ca4ae30905716a5` | [`screen_10/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_10/index.html) | 13,535 B | 186 | Yes (cancel setup confirmation dialog toggle) |
| 11 | Screen 11 — Initial Plan Review | `ac6aac28bff24741b466cb0b90c3e444` | [`screen_11/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_11/index.html) | 19,132 B | 219 | Yes (7-day chip active selection toggle) |
| 12 | Screen 12 — Main Workspace / Today | `d99d7f60c4644f929cc3876dadebfbbd` | [`screen_12/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_12/index.html) | 16,560 B | 162 | No |
| 13 | Screen 13 — Full Plan / Schedule | `1e747ff419fc4963b79031b944399470` | [`screen_13/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_13/index.html) | 25,987 B | 335 | No |
| 14 | Screen 14 — Goals & Roadmaps | `7c4671d7b7c440c7b0f0b9aebf543d6f` | [`screen_14/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_14/index.html) | 19,966 B | 208 | No |
| 15 | Screen 15 — Goal Detail / Roadmap | `259cb2f3c744496ca64f001f628f2e28` | [`screen_15/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_15/index.html) | 25,326 B | 339 | Yes (overflow menu toggle, step complete feedback) |
| 16 | Screen 16 — Roadmap Step Detail / Work Breakdown | `78df5a4facb641dea6bd924e4178a44c` | [`screen_16/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_16/index.html) | 26,440 B | 352 | Yes (overflow menu, checklist toggles, complete CTA) |
| 17 | Screen 17 — Task Detail / Focus Session | `2527f9bbb2da41e6a5229a41ef8edc63` | [`screen_17/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_17/index.html) | 20,344 B | 240 | Yes (checklist strikethrough, Start session toggle) |
| 18 | Screen 18 — Focus Mode / Active Work Session | `0e5585e18cc44bb6a22509d07a1aeb14` | [`screen_18/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_18/index.html) | 17,308 B | 245 | Yes (live checklist counter, Pause/Resume toggle) |
| 19 | Screen 19 — Session Summary & Adaptive Plan Update | `b3e1ec97241740d09bd66205a2af188e` | [`screen_19/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_19/index.html) | 15,877 B | 197 | No |
| 20 | Screen 20 — Updated Daily Plan / Adaptive Schedule Review | `34d83dd3be6f41238768a6305cf4c21d` | [`screen_20/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_20/index.html) | 22,466 B | 338 | Yes (tactile scale feedback on Start session CTA) |
| 21 | Screen 21 — Full Plan / Upcoming Schedule | `fd4d14b402de414798931791ee2f00ed` | [`screen_21/index.html`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/source_code/screen_21/index.html) | 26,667 B | 336 | No |
