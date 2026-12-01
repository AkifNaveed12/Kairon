# ASSETS_INVENTORY.md — Kairon Stitch Assets Inventory

> Complete inventory of all assets discovered in Stitch project `14267675965939396569` (via `get_project`, `list_screens`, `list_design_systems`, and parsing all 21 HTML files).

---

## 1. Summary

| Asset Category | Count | Local Preservation Status |
|---|---|---|
| Full-Resolution Screen Screenshots (`.png`) | 21 | Downloaded & saved to `screenshots/screen_01.png`–`screen_21.png` |
| Project Thumbnail Screenshot | 1 (alias of Screen 01) | Identical resource name (`screens/9fddebf9833346db88645ab535686f32/fileEntries/screenshot`) |
| Inline SVG Logos / Brand Marks | 2 | Extracted to `assets/logos/` |
| Inline SVG Decorative / Connector Icons | 1 | Extracted to `assets/icons/` |
| Raster `<img>` Assets / Illustrations / Photos | 0 | `NOT AVAILABLE` (no `<img>` elements exist in any screen) |
| Local Font Files (`.ttf` / `.woff2`) | 0 | Loaded remotely via Google Fonts CDN (`https://fonts.googleapis.com`) |
| Icon Font Set (`Material Symbols Outlined`) | 76 unique icons | Loaded remotely via Google Fonts CDN (`https://fonts.googleapis.com`) |
| Design System Manifest (`Calm Adaptive Planning`) | 1 | Saved in `raw_metadata/design_systems.json` |

---

## 2. Extracted Inline SVG Assets

| Asset File | Category | Source Screen | `viewBox` | Size | Purpose / `aria-label` |
|---|---|---|---|---|---|
| [`kairon_emblem_screen_01.svg`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/assets/logos/kairon_emblem_screen_01.svg) | Logo | Screen 01 | `0 0 72 72` | 736 B | `"Kairon emblem: balanced temporal rhythm"` (`#171513` frame/lines + `#C97B4A` focal circle) |
| [`google_g_logo_screen_03.svg`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/assets/logos/google_g_logo_screen_03.svg) | Logo | Screen 03 | `0 0 24 24` | 721 B | Standard multicolor Google `"G"` OAuth icon (`#4285F4`, `#34A853`, `#FBBC05`, `#EA4335`) |
| [`dashed_connector_screen_02.svg`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/assets/icons/dashed_connector_screen_02.svg) | Icon | Screen 02 | `0 0 24 24` | 214 B | Dashed horizontal connector line (`stroke-dasharray="2 3"`) |

*(Directories `assets/images/`, `assets/illustrations/`, and `assets/other/` were created per the project directory structure and are currently empty because Stitch screens contain no raster `<img>` assets or separate illustrations.)*

---

## 3. Screen Screenshots (Downloaded via Stitch MCP `download_file`)

| Screen | Local Path | Dimensions (`list_screens`) | Size | Remote Stitch `downloadUrl` |
|---|---|---|---|---|
| Screen 01 | [`screen_01.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_01.png) | `780x1768` | 43,143 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065bee5ec42a1409688fc7ef374f43:download` |
| Screen 02 | [`screen_02.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_02.png) | `780x1768` | 122,456 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065bf2a2fe4a4183596249a28d5411:download` |
| Screen 03 | [`screen_03.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_03.png) | `780x1768` | 94,935 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065bf5f84e3c5fd1d0f9f8e487a2c8:download` |
| Screen 04 | [`screen_04.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_04.png) | `780x1768` | 139,009 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c00201f98bd6237a5724961fe7f:download` |
| Screen 05 | [`screen_05.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_05.png) | `780x1768` | 105,037 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c0026525e0e4369a3aa207f6a77:download` |
| Screen 06 | [`screen_06.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_06.png) | `780x1768` | 125,692 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c002a1be6530cb52e90cf83e9cf:download` |
| Screen 07 | [`screen_07.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_07.png) | `780x1822` | 159,478 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c008cc831f51378577f8cb0f9a8:download` |
| Screen 08 | [`screen_08.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_08.png) | `780x1850` | 154,937 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c0091846b80e14357900d88b5b9:download` |
| Screen 09 | [`screen_09.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_09.png) | `780x2722` | 229,133 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c009741f64d027846ee907e1f79:download` |
| Screen 10 | [`screen_10.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_10.png) | `780x1768` | 152,209 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c00e55250985c6c477510f051db:download` |
| Screen 11 | [`screen_11.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_11.png) | `780x2290` | 258,362 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c00e954f854d16c23b7b0e42a22:download` |
| Screen 12 | [`screen_12.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_12.png) | `780x2344` | 242,075 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c00ed4b449e04e74029f501d87e:download` |
| Screen 13 | [`screen_13.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_13.png) | `780x3706` | 403,936 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c00f39711eb0e202c3e9fc67a3f:download` |
| Screen 14 | [`screen_14.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_14.png) | `780x2966` | 318,373 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c00f7cb0e5094a3d557e22e9581:download` |
| Screen 15 | [`screen_15.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_15.png) | `780x3930` | 477,326 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c00fc747fc69d73938239b66470:download` |
| Screen 16 | [`screen_16.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_16.png) | `780x3280` | 381,160 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c01028759e834406e8aa1f256d7:download` |
| Screen 17 | [`screen_17.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_17.png) | `780x3338` | 335,977 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c0108bb68cf3fe153490bf17f5f:download` |
| Screen 18 | [`screen_18.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_18.png) | `780x2334` | 211,865 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c010d20b67e36970281915df43d:download` |
| Screen 19 | [`screen_19.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_19.png) | `780x3142` | 300,941 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c0113434ffda2296e1f79eb88c8:download` |
| Screen 20 | [`screen_20.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_20.png) | `780x4082` | 391,740 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c0118987b334f67432a4ef13054:download` |
| Screen 21 | [`screen_21.png`](file:///d:/CUIWAH/5th%20sem/mobile%20app/Semester%20Project%20App/Kairon/design_reference/stitch/screenshots/screen_21.png) | `780x4084` | 435,631 B | `https://stitch.googleapis.com/v1/projects/14267675965939396569/files/screenshot_00065c011cb01a37362e75066d04d6c4:download` |

---

## 4. Material Symbols Outlined Icon Inventory (76 Unique Icons)

All UI icons in Screens 02–21 come from `Material Symbols Outlined`:

`add`, `add_circle`, `add_link`, `adjust`, `alt_route`, `archive`, `arrow_back`, `arrow_forward`, `arrow_forward_ios`, `arrow_right_alt`, `auto_awesome`, `auto_mode`, `auto_stories`, `calendar_month`, `calendar_today`, `calendar_view_week`, `center_focus_strong`, `check`, `check_circle`, `chevron_left`, `chevron_right`, `close`, `code`, `commit`, `description`, `directions_walk`, `done_all`, `edit`, `edit_calendar`, `edit_note`, `event`, `event_available`, `event_note`, `event_repeat`, `expand_more`, `favorite_border`, `file_upload`, `fitness_center`, `flag`, `folder_open`, `home`, `info`, `label`, `laptop_chromebook`, `location_on`, `lock`, `mail`, `menu_book`, `mic`, `more_horiz`, `more_vert`, `notifications`, `open_in_new`, `pause`, `pause_circle`, `person`, `person_outline`, `play_arrow`, `radio_button_unchecked`, `rule_settings`, `schedule`, `schedule_send`, `school`, `settings`, `shopping_bag`, `sticky_note_2`, `swap_calls`, `sync_alt`, `task_alt`, `terminal`, `timelapse`, `tune`, `update`, `upload_file`, `verified_user`, `work_outline`.

---

## 5. Remote Font & CDN References

| Resource | Purpose | Screens | Local Download Status |
|---|---|---|---|
| `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:...` | Primary UI Font (`Hanken Grotesk`) | All 21 screens | Remote CDN reference preserved |
| `https://fonts.googleapis.com/css2?family=Hanken+Grotesk:...&family=Schibsted+Grotesk:...` | Dual font load (`Schibsted Grotesk` + `Hanken Grotesk`) | Screens 14, 15, 16 | Remote CDN reference preserved |
| `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:...` | UI Icon Font | All 21 screens | Remote CDN reference preserved |
| `https://cdn.tailwindcss.com` | Tailwind CSS Play CDN runtime | All 21 screens | Remote CDN reference preserved |
| `https://lh3.googleusercontent.com/aida/...` | Project `thumbnailScreenshot.downloadUrl` in `project_metadata.json` | Project metadata | Covered by `screenshots/screen_01.png` via Stitch MCP |
