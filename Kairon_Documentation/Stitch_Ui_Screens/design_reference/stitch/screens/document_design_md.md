# Document 00 — `DESIGN (1).md`

## 1. Identity & Metadata

| Field | Value |
|---|---|
| **Original Stitch Title** | `DESIGN (1).md` |
| **Original Stitch ID** | `16590470084492223305` |
| **Resource Name** | `projects/14267675965939396569/screens/16590470084492223305` |
| **Screen Type** | `DOCUMENT` |
| **Canvas Coordinates** | `x=0, y=0, width=780, height=1768` |
| **MIME Type** | `text/markdown` |
| **Download Resource** | `projects/14267675965939396569/files/16590470084492225374` |
| **Screenshot** | `NOT AVAILABLE` (`screenshot: {}` in Stitch metadata for `DOCUMENT` type) |
| **Local Source File** | [`DESIGN (1).md`](../source_code/document_design_md/DESIGN%20%281%29.md) (53,252 bytes, 3,178 lines) |

## 2. Purpose

Authoritative baseline product & UI/UX specification Markdown uploaded to the Stitch project (`DESIGN.md — Adaptive Personal Planning System`), containing the locked color palette, Schibsted Grotesk typography scale, spacing/radius/elevation rules, component contracts, Stitch prompt prefix, and initial 21-screen prompt specifications.

## 3. Notable Differences vs. Exported HTML Screens

1. **Typeface:** `DESIGN (1).md` specifies `Schibsted Grotesk` only; Stitch `designTheme` and 18/21 HTML screens use `Hanken Grotesk`, while Screens 14–16 load both `Schibsted Grotesk` and `Hanken Grotesk`.
2. **Bottom Navigation:** `DESIGN (1).md` Section 11.1 specifies 4 items (`Today`, `Plan`, `Goals`, `More`); all 8 workspace HTML screens (12–17, 20, 21) implement 5 items (`Today`, `Plan`, `Goals`, `Resources`, `Settings`).
3. **Icon Family:** `DESIGN (1).md` Section 11.2 recommends `Lucide`; all HTML screens use Google `Material Symbols Outlined`.
4. **Screen Inventory Alignment:** `DESIGN (1).md` Section 43 lists standalone `Voice Input`, `Notifications`, `Integrations`, and `Profile / Settings` screens, whereas the 21 Stitch `DESIGN` screens expand the onboarding, roadmap breakdown, focus session, and adaptive plan-update flow instead.
