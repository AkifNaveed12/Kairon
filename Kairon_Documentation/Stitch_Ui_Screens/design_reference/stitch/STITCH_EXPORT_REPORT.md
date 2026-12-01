# STITCH_EXPORT_REPORT.md — Kairon Stitch Extraction Report

- **Project Name:** Kairon
- **Stitch Project ID:** `14267675965939396569`
- **Stitch URL:** https://stitch.google.com/projects/14267675965939396569
- **Extraction Date:** `2026-12-01`
- **Original Stitch Project Modified:** **No** (strictly read-only MCP calls used: `list_projects`, `get_project`, `list_screens`, `get_screen`, `list_design_systems`, `download_file`)
- **Existing Repository Application Files Modified:** **None** (only `design_reference/stitch/` created)

---

## 1. Extraction Totals

| Item | Discovered | Retrieved | Missing / Failed | Notes |
|---|---:|---:|---:|---|
| Total Stitch `list_screens` Records | 22 | 22 | 0 | 21 `DESIGN` screens + 1 `DOCUMENT` (`DESIGN (1).md`) |
| `DESIGN` Screen PNG Screenshots | 21 | 21 | 0 | Saved as `screenshots/screen_01.png`–`screen_21.png` |
| `DESIGN` Screen HTML Source Files | 21 | 21 | 0 | Saved as `source_code/screen_01/index.html`–`screen_21/index.html` |
| `DOCUMENT` Markdown File (`DESIGN (1).md`) | 1 | 1 | 0 | Saved in `source_code/document_design_md/DESIGN (1).md` & `raw_metadata/DESIGN_1_original.md` |
| Project Design System (`Calm Adaptive Planning`) | 1 | 1 | 0 | Saved in `raw_metadata/design_systems.json` |
| Project Metadata & Canvas Instances | 1 | 1 | 0 | Saved in `raw_metadata/project_metadata.json` |
| Inline SVG Assets Extracted | 3 | 3 | 0 | Saved to `assets/logos/` (2) and `assets/icons/` (1) |
| Raster `<img>` / Local Font Binary Assets | 0 | 0 | 0 | None present in HTML exports; fonts/icons load via Google Fonts CDN |

---

## 2. Failed Retrieval Operations

- **0 failed MCP calls.** Every `get_project`, `list_screens`, `list_design_systems`, `list_projects`, `get_screen`, and `download_file` call succeeded.

---

## 3. Unsupported / Unavailable Operations in Stitch MCP

The connected Stitch MCP server provides read-only retrieval via `list_projects`, `get_project`, `list_screens`, `get_screen`, `list_design_systems`, and `download_file`. The following items are **not exposed by Stitch MCP** and are therefore documented as `NOT AVAILABLE`:

1. **Original User Prompts per Screen:** Neither `get_project` nor `get_screen` returns the original text prompt used to generate individual screens (the baseline prompt templates exist inside `DESIGN (1).md`).
2. **Explicit Navigation / Prototype Edges:** Stitch `screenInstances` provides canvas coordinates (`x`, `y`, `width`, `height`), not interactive prototype link graphs; navigation connections in `SCREENS_PLAN.md` are grounded strictly in visible `<a>` hrefs, back/forward buttons, and bottom navigation bars in the exported HTML.
3. **Separate CSS / React / TSX / Flutter Exports:** Stitch `download_file` returns self-contained HTML + Tailwind Play CDN + vanilla JS only.
4. **Screens Beyond Screen 21:** `list_screens` returned 22 total records (1 `DOCUMENT` + 21 `DESIGN` screens), with no `nextPageToken`. Screens listed in `DESIGN (1).md` Section 43 that were not generated as standalone Stitch screens (e.g., dedicated `Resources` tab, `Settings` tab, `Notifications`, `Integrations`, `Voice Input` standalone screens) do not exist in the Stitch project.

---

## 4. Verification Summary

- [x] All 22 Stitch screen records verified against `raw_metadata/screens_inventory.json`.
- [x] All 21 PNG files decoded from base64 and verified non-empty (`43 KB`–`477 KB`).
- [x] All 21 HTML files and `DESIGN (1).md` saved verbatim without modification.
- [x] All 3 inline SVG assets extracted cleanly and verified.
- [x] All JSON metadata files (`project_metadata.json`, `screens_inventory.json`, `design_systems.json`, `projects_list.json`) verified valid JSON.
- [x] Existing Kairon repository root (`README.md`, `.git`) verified untouched.
