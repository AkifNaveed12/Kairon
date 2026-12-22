# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

The Kairon app is a Flutter Android app (iOS-ready, not shipped). The marketing website in `website/` is a separate
`web` surface.

## Stack

- App: Flutter (`mobile/`), FastAPI backend on Render (`backend/`), Supabase.
- Website: Next.js + TypeScript, static export, GSAP ScrollTrigger + Framer Motion + React Bits components, deployed
  to Vercel (user choice, 2026-12-11). The website must never change or depend on app/backend code.

## Users

Students and self-learners whose week is already full of fixed commitments (university timetable, family time,
routines, sleep) and who also try to keep up with self-study goals such as a course or a playlist. Today they keep
the timetable in one place, goals in their head, resources in browser tabs, and they fall behind when a day goes
wrong. The product is designed to stay generic (professionals, freelancers, exam candidates), but students are the
first audience.

## Product Purpose

Kairon turns a fixed timetable, routines, goals, learning resources, weekly targets and deadlines into a realistic
schedule, and recalculates it when real life changes: a missed session, a new assignment, free time. Success is a
user who knows what to do next and keeps their weekly goals without rebuilding their plan by hand.

## Positioning

A calendar shows time and a to-do list shows tasks; Kairon owns the loop between them: PLAN → EXECUTE → OBSERVE →
COMPARE → RECALCULATE. Fixed commitments are protected, the user stays in control, and a deterministic scheduler (not
an AI guess) decides where work goes. AI only helps with input (voice, timetable images, roadmap extraction).

## Operating Context

Onboarding: pick life areas, import a timetable (image, PDF, Excel/CSV or manual), set daily rhythm (bedtime, wake-up,
routines), add goals with hours per week, optional roadmap and resources, then the plan is generated. Daily: Today
screen with the next session, Plan (today / week / month / upcoming), a Gantt Timetable chart, focus sessions, missed
sessions folded back into the same week. Integrations: Google Calendar (iCal link), Notion, GitHub, YouTube.

## Capabilities and Constraints

- Android APK only; no iOS build and no Play Store listing yet. Latest release v0.3.0 (build 4), 2026-12-11:
  https://github.com/AkifNaveed12/Kairon/releases/tag/v0.3.0, asset `kairon-v0.3.0.apk`, SHA-256
  `15c2b89794a33ca96a331a25be112ac9cbc9b54d497d8e512016458321f70ee0`, minimum Android 7.0.
- Free to use. Source is public on GitHub: https://github.com/AkifNaveed12/Kairon (user-confirmed 2026-12-11).
- Sign-in: email, and Google.
- Weekly targets with same-week compensation, bedtime extension (never / 30 min / 1 h), session reminders 10 minutes
  before, offline cache.

## Brand Commitments

Name "Kairon". Emblem `mobile/assets/logos/kairon_emblem.svg`, launcher icon `mobile/assets/launcher/icon.png`.
App design system: `Kairon_Documentation/Developement_Documentation/DESIGN.md` ("Warm Editorial Minimalism": warm
canvas, espresso type, one terracotta accent, sage only for done, Hanken Grotesk). Approved hero copy:
"Your time. Planned intelligently." Voice: calm, plain, practical, never hype.

## Evidence on Hand

- Real app screens, captured from the v0.3.0 build on the emulator (demo account `kairon-demo-bse5b@example.com`
  with a real BSE-5B university timetable, `timetable_BSE-5B.png`).
- Release notes: `docs/release-notes/v0.3.0.md`.
- No users count, testimonials, ratings, press, benchmarks or impact percentages exist. Never invent them.
- No team credits on the website (not confirmed).

## Product Principles

1. Plan around real life: fixed commitments and sleep are protected, not negotiable slots.
2. Falling behind is normal: missed time comes back inside the same week, without guilt or alarm colours.
3. The user stays in control: every placement can be moved, locked or explained.
4. Calm over gamification: one clear next action, no streak pressure.
5. Honest by default: say only what the app does today.

## Accessibility & Inclusion

Large text support (1.3× tested), status always as text plus icon, reduced motion respected, WCAG AA contrast on the
warm palette. The website must honour `prefers-reduced-motion` and stay usable without animation.
