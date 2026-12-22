---
version: 1
slug: "website"
primary_target: "website"
related_targets: []
---

# Surface: Kairon website (`website/`)

Mode: Persuade. Audience: students and self-learners with a full timetable who keep falling behind on self-study.
Action: download the Android APK (v0.3.0) from the page; secondary: view the source on GitHub.
Proof on hand: real v0.3.0 screens from the emulator (BSE-5B demo week), a real screen recording, release notes,
SHA-256. No stats, testimonials or user counts exist; never invent them. Free, public source, Android only.
Constraints: separate Next.js static app; must not touch `mobile/` or `backend/`; honour reduced motion; SEO files
(metadata, sitemap, robots, llms.txt, favicon from the Kairon emblem).

## Direction contract

THESIS: The phone is the spine of the page. One full-screen Kairon phone stays pinned while a student's week
unfolds beside it; every chapter changes the screen. Refuses the category default of a split hero plus a grid of
equal feature cards.

OWN-WORLD: Kairon's app world at page scale: warm canvas #FAF8F4, paper surface #FFFEFC, espresso type #171513,
terracotta #C97B4A used scarcely (primary action, active chapter number, now-line), sage #7A9E7E only for done,
1px warm dividers, radius 12/16, Hanken Grotesk 400–700, tabular numerals, Material Symbols outline. No gradients,
no glass, no glow.

STORY: A student sees their own chaos (timetable photo, goals in their head, a missed Monday), then watches Kairon
import, plan, protect dinner and sleep, and move the missed hour into Saturday. They believe it plans around real life,
and they download the APK in one tap, checking the checksum and release notes if they care.

FIRST VIEWPORT: Centred eyebrow "Adaptive planner for students · Android", headline "Your time. Planned
intelligently." at ~96px, one line of subcopy, primary "Download APK · v0.3.0" plus quiet "View on GitHub"; below,
the phone rises tilted from the fold edge showing the real Today screen, straightening as you scroll into the pinned
chapter rail. Nav: logo, 3 links, Download.

FORM: The phone as the spine (sticky phone with numbered chapters 01–07 crossfading full-bleed real screens),
list position 2 of 7, seed:1aa1819376d3f15b. Signature interaction: GSAP ScrollTrigger pins the phone; each chapter's
progress crossfades and slides the screen, chapter numerals fill terracotta; the "missed Monday" chapter shows the
week chart reflowing. Motion grammar: one easing (expo out), 600–900ms, scrubbed only inside the pinned rail.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
