# context.md

## 2026-12-02 — Flutter foundation + screens S01–S06 (frontend-first)

Changed:
Design tokens and Material theme (`mobile/lib/core/theme`), go_router (`core/routing`), Riverpod onboarding draft state, and screens S01 Splash, S02 Welcome, S03 Auth, S04 Domains, S05 Timetable, S06 Goals, matched against the Stitch PNGs at 390 dp.

Issue / Root Cause:
`SliverFillRemaining` + shrink-wrapped `GridView` threw on intrinsic sizing; the comps also place footers in flow, not pinned to the bottom.

Resolution:
Onboarding uses a plain scroll column with a 40 dp footer gap; the domain grid is two plain rows. The font is bundled (no runtime fetch). Auth, timetable import and step 4 navigation are marked `shortcut:` until the backend phases land.

Affected:
mobile/lib/{app,core/theme,core/routing,shared/widgets,features/auth,features/onboarding}, mobile/assets, pubspec (flutter_svg added, google_fonts removed), DESIGN.md (accentWash token, icon weight 400).
