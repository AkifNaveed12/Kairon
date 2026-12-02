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

## 2026-12-02 — Onboarding S07–S11 and Today S12 (frontend-first)

Changed:
Roadmap, Resources, Review, Plan Generation and Plan Review steps plus the Today workspace with its 5-tab shell. Review reads the real onboarding draft; S11 → Today replaces the stack.

Issue / Root Cause:
No scheduler backend exists yet, but S10–S12 need a plan; the Android build also failed on Kotlin incremental caches across drives (C: pub cache vs D: project).

Resolution:
`PlanRepository` is the single seam; `FixturePlanRepository` (marked `shortcut:`) returns a deterministic week until the FastAPI scheduler lands. `kotlin.incremental=false` in android/gradle.properties. Resource input only becomes a link for http(s).

Affected:
mobile/lib/features/{onboarding,plan,today}, mobile/lib/app/workspace_shell.dart, core/routing, core/utilities, shared/widgets (OrDivider, showNotYetAvailable).

## 2026-12-02 — Progress report and secrets guide

Changed:
Added `Kairon_Documentation/Developement_Documentation/PROGRESS.md`: build status (Wave 1 UI 12/21, frontend ~40 %, V1 ~15 %), what is intentionally fake, pending frontend order (tab shell → S13/S21 → S14–S16 → S17–S20 → Wave 2 → quality gate), backend phases, and where env vars/API keys go.

Issue / Root Cause:
Teammates had no single place to see status, and no rule yet for where secrets live.

Resolution:
Secrets only in `backend/.env` (git-ignored; `.env.example` committed) and platform secret stores; Flutter gets public config only (API URL, Supabase URL + anon key) via `--dart-define-from-file=env/dev.json`. `test`/`dev` branches still to be created before backend work.

Affected:
Kairon_Documentation/Developement_Documentation/PROGRESS.md (keep it updated at the end of every feature branch).
