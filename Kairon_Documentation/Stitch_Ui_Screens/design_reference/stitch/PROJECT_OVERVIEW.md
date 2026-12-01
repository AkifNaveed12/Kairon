# Kairon — Stitch Project Overview

## 1. Project Identity

| Field | Value |
|---|---|
| **Project Name** | Kairon |
| **Stitch Project ID** | `14267675965939396569` |
| **Resource Name** | `projects/14267675965939396569` |
| **Stitch Project URL** | https://stitch.google.com/projects/14267675965939396569 |
| **Project Type** | `TEXT_TO_UI_PRO` |
| **Origin** | `STITCH` |
| **Device Type** | `MOBILE` |
| **Visibility** | `PRIVATE` (`accessType: RESTRICTED`, owner: `hamzatalwarali712@gmail.com`) |
| **Created** | `2026-09-20T18:32:50.794091Z` |
| **Last Updated** | `2026-12-01T03:49:42.920650Z` |
| **Design System** | `Calm Adaptive Planning` (`assets/ea548146c11c43d9a05e691f06a01414`, version `1`) |

---

## 2. Inventory Summary

Stitch `list_screens` for `projects/14267675965939396569` returned **22 screen records** in total:

- **1 Document Record (`screenType: DOCUMENT`):**
  - `DESIGN (1).md` (`projects/14267675965939396569/screens/16590470084492223305`) — The baseline design-system and 21-screen product specification Markdown uploaded to the Stitch canvas (`780x1768`, `text/markdown`, no screenshot).
- **21 Design Screens (`screenType: DESIGN`, `deviceType: MOBILE`):**
  - `Screen 01 — Splash Screen` through `Screen 21 — Full Plan / Upcoming Schedule` — Every design screen has both a downloadable PNG screenshot (`image/png`) and downloadable HTML/Tailwind/JS source code (`text/html`).

In `get_project`, `screenInstances` lists **23 canvas instances**: 22 screen instances corresponding to the 22 records above (`390px` logical width for the 21 design screens, `780px` width for `DESIGN (1).md`) plus 1 `DESIGN_SYSTEM_INSTANCE` (`assets_ea548146c11c43d9a05e691f06a01414`, `960x540`).

---

## 3. Product & Design Purpose

From the attached Stitch design system (`Calm Adaptive Planning`) and `DESIGN (1).md`:

- **Product:** Kairon — Adaptive Personal Planning System (mobile-first Flutter application target).
- **Primary Design Principle:** *"Simple, calm, adaptive, useful."*
- **Visual Direction:** **Warm Editorial Minimalism** — warm neutral canvas (`#FAF8F4`), crisp paper-like card surfaces (`#FFFEFC`), elevated warm neutral containers (`#EEE9E0`), muted sand dividers (`#C9B89D`), espresso typography (`#171513` / `#3A2E27`), single terracotta-orange brand accent (`#C97B4A`), semantic sage green (`#7A9E7E`), and a dark-mode Focus Mode (`#171513` canvas in Screen 18).
- **Functional Scope Covered in the 21 Exported Screens:**
  1. **Brand Entry & Auth:** Splash, Welcome / First Introduction, Authentication (`Google` & `Email`).
  2. **5-Step Onboarding & Initial Plan Creation:** Life-domain personalization, Timetable import/manual entry, Goals & priorities setup, Roadmap / learning path setup (with voice draft & file import), Resources setup, Review & confirm setup, Initial plan generation progress, and Initial plan review.
  3. **Core Workspace (`Today`, `Plan`, `Goals`):** Daily Today workspace with "Now" session card and adaptive banner, Full Plan / Schedule (`Week` / `Day` views), Goals & Roadmaps hub, Goal Detail / Roadmap, Roadmap Step Detail / Work Breakdown.
  4. **Focus Execution & Adaptive Rescheduling Loop:** Task Detail / Focus Session, Dark Focus Mode / Active Work Session (countdown timer + live checklist), Session Summary & Adaptive Plan Update (with GitHub commit activity & redistributed blocks), Updated Daily Plan / Adaptive Schedule Review, and Full Plan / Upcoming Schedule (`Today` / `Week` / `Upcoming`).

> **Note on Scope Gap vs. `DESIGN (1).md`:** While `DESIGN (1).md` Section 43 outlines an initial plan with Voice Input, Notifications, Integrations, and Profile/Settings as separate numbered screens, the actual 21 generated Stitch `DESIGN` screens focus deeply on the onboarding-to-execution-to-adaptive-rescheduling loop (Screens 01–21). Dedicated standalone `Resources` tab, `Settings` tab, `Notifications`, `Integrations`, and `Voice Input` screens do not exist as separate Stitch screens in this project (though voice draft appears inline on Screen 07 and notification/settings/resources icons appear in the workspace header and bottom navigation bar).

---

## 4. Directory Map (after 2026-12-01 cleanup)

The design system and per-screen specs now live in the single source of truth:
**`Kairon_Documentation/Developement_Documentation/DESIGN.md` (v2)**.

What remains here:

- `screenshots/screen_01.png`–`screen_21.png` — approved visual reference for every Wave 1 screen.
- `SCREENS_PLAN.md` — exact on-screen copy and section inventory per screen (links to the removed `screens/*.md` files are historical).
- `assets/` — original SVGs (Kairon emblem, Google "G", dashed connector). Brand logos are also copied into `mobile/assets/logos/`.
- `raw_metadata/DESIGN_1_original.md` — archived v1 design spec (pre-Stitch).

Removed (recoverable from git commit `c82d7ca`): HTML/Tailwind exports (`source_code/`), HTML-derived per-screen inventories (`screens/`), the extracted `DESIGN.md`/`COMPONENTS.md`/`ASSETS_INVENTORY.md` (merged into DESIGN.md v2), `SOURCE_CODE_INVENTORY.md`, `STITCH_EXPORT_REPORT.md`, and raw Stitch JSON metadata.
