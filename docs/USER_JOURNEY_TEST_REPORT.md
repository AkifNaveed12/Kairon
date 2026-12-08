# Kairon — User Journey Test Report (Phase 8)

> Run 2026-12-08. Three layers of evidence:
> 1. **Deployed API journey:** a new student, end to end, against `https://kairon-api-9inz.onrender.com`. It uses a throwaway
>    account that is deleted through the app's own *Delete account* endpoint at the end.
> 2. **Device:** the release APK built with `env/prod.json` on the Android emulator (API 37).
> 3. **Automated suites:** Flutter widget tests, backend unit tests, and the live integration suite against Supabase.
>
> Timings are from Pakistan to Render/Supabase in Singapore.

## 1. Journey results (deployed API)

| Journey | Step | Result | Time |
|---|---|---|---|
| **J1 Auth** | password sign-in (Supabase) | ✅ 200 | — |
| | profile auto-created by the trigger | ✅ 200 | 0.7 s |
| | refresh-token exchange (what restores a session on app restart) | ✅ 200 | — |
| | invalid / expired token | ✅ 401 | — |
| **J2 Onboarding** | complete onboarding: life areas, goal with roadmap text, 2 tasks, first plan | ✅ 200 | 0.5 s |
| | goals and tasks created | ✅ 200 | 0.2–0.4 s |
| **J3 Plan** | generate schedule (7-day window) | ✅ 200 | 0.5 s |
| | week schedule / today / dashboard | ✅ 200 | 0.3–0.5 s |
| **J4 Execute** | start focus session → finish (progress recorded) | ✅ 201 / 200 | 0.2–0.5 s |
| | complete task | ✅ 200 | 0.5 s |
| | **offline replay**: same `Idempotency-Key` sent again | ✅ 200, same result, no double count | 0.2 s |
| | completing an already-completed task | ✅ 200 merge (by design, doc 18 §24) | 0.2 s |
| | stale `If-Match` on a task *completion* | 200 merge, **by design** (see §4, N1) | — |
| **J5 Adapt** | "Something changed" reschedule + change log | ✅ 200 | 0.3–0.4 s |
| **J6 AI** | roadmap extraction job | ✅ 202 → `succeeded` | 2.4–4.8 s |
| | voice parse (typed fallback) | ✅ 200 | 1.6–1.9 s |
| | YouTube search | ✅ 200 | 0.2–0.8 s |
| **J7 Insight & privacy** | notifications, analytics overview | ✅ 200 | 0.2–0.4 s |
| | export my data | ✅ 200 | 0.7 s |
| **J8 Error paths** | unknown id → 404; invalid body → 422 (field errors); no token → 401 | ✅ | 0.2–0.4 s |
| **J9 Account** | delete account → 204, and the auth user is really gone (Admin API 404) | ✅ | 0.4–0.6 s |

**Result:** every journey works on the deployed API. The one row marked FAIL by the script was a wrong expectation on my side (§4 N1).
No request in the journey took longer than 2 s, except the asynchronous AI and vision jobs.

## 2. Device results (release APK, emulator)

| # | Journey | Result | Evidence |
|---|---|---|---|
| D1 | Cold start with production config | ✅ Welcome screen; the config guard accepts `APP_ENV=production` | `shots/20_prod_launch.png` |
| D2 | Session restore after relaunch (email account) | ✅ opened straight to Today | `shots/30_launch.png` |
| D3 | Today / Plan / Goals / Resources / Settings load from Render | ✅ each < 4 s, no errors in logcat | `shots/31–34` |
| D4 | Offline sync status | ✅ "Synced · just now" | `shots/31_settings.png` |
| D5 | Sign out → Welcome | ✅ | `shots/45_signout.png` |
| D6 | **Google sign-in** | ✅ after the console fix (K-07): account picker → session → onboarding | `shots/47–48`, DB row provider=google |
| D7 | Onboarding as a new Google user (done by the team) | ✅ reached Today with a scheduled "Focus session: Python" and imported classes | `shots/50_relaunch.png` |
| D8 | Google Calendar connect | ⚠️ the Render redirect is accepted; the tester is blocked with `403 access_denied` until added as a **test user** | `shots/43_chrome.png` |
| D9 | Voice draft (onboarding → roadmap) | ❌ → **fixed (K-10)**: the emulator mic recorded silence. The app now says "We didn't pick up any sound…" instead of a vague error, and the API rejects silent clips | team screenshot, unit/widget tests |
| D10 | Timetable photo import | ❌ → **fixed (K-11)**: the server finished in 115 s, but the app gave up at about 78 s. The app now waits up to 4 min, and Gemini thinks less | `ai_interactions`, tests |
| D11 | Today "+" quick add | ❌ "Quick add isn't available yet" (known K-05) | `shots/51_plus.png` |

## 3. Automated suites

| Suite | Result |
|---|---|
| Flutter (`flutter test`) | **66 / 66** passed (includes new silence and slow-poll tests); `flutter analyze`: no issues |
| Backend unit (`pytest tests/unit`) | **192 / 192** passed |
| Backend live integration (`KAIRON_TEST_ENV=real pytest tests/integration`, in-process app → real Supabase) | not completed (stopped for low memory, see §5) |
| Smoke (`scripts/smoke_check.py` → Render) | `SMOKE_OK: health, ready, auth_guard, profile, tasks, schedule` |
| Isolation (Phase 5) | 22 / 22 |

## 4. Notes and open issues

| # | Type | Finding | Action |
|---|---|---|---|
| N1 | By design | Task **completion** ignores a stale `If-Match`, so a completion queued offline is never lost. Stale edits through other endpoints still return `409 VERSION_CONFLICT` (`tasks/service.py`, doc 18 §24) | none |
| N2 | Open (K-05) | Today "+" quick add and some secondary actions are stubs | product decision: build or hide before release |
| N3 | Open | Voice draft is only reachable from onboarding (roadmap step) | add an entry point (Goals / Plan) or accept |
| N4 | Open (K-09) | Some manual fixed commitments show overnight spans (AM/PM entry mistakes) | the user edits them; the parser is already guarded |
| N5 | Team | Calendar test users; Supabase redirect allow-list for email links | `THIRD_PARTY_INTEGRATIONS.md` §4 |
| N6 | Deploy | K-10 (server half), K-11 (Gemini speed) and Sentry reach users only after the branch is merged and Render redeploys | awaiting approval |
| N7 | Not yet run | voice with a **real microphone** (physical phone, or emulator host audio on); email-confirmation deep link on a phone; airplane-mode offline queue → reconnect on a device; a physical-device pass of D1–D10 | Phase 9 (release candidate) |

## 5. Live integration suite

**Not completed.** The run was stopped part-way by Claude Code because the machine ran low on memory; this is not a test failure.
The `auth.users` count went from 19 to 21, so the interrupted run probably left 2 test users behind (they are normally removed in teardown). They need to be deleted once the team approves.
To re-run when memory allows: `KAIRON_TEST_ENV=real uv run pytest tests/integration -q`.

## 6. Follow-up fixes (2026-12-08, branch `feat/phase6-7-oauth-integrations`, not yet deployed)

Reported by the team after Phase 8 and fixed:

| Report | Fix | Evidence |
|---|---|---|
| "Build manually" on the roadmap step said "isn't available" | Step-by-step roadmap builder sheet; steps saved with the roadmap | widget test `describeSteps`; analyzer clean |
| Plan "Add" / Today "+" said "isn't available" | Quick add sheet (title, duration, priority, goal, due date); the task create triggers a replan | `new_features_test.dart` |
| No calendar view beyond week | Plan → Month grid (sessions + classes/Google Calendar events), day list below; fixed events labelled by source | widget test + emulator screenshot |
| Settings Privacy & data rows were stubs | In-app Privacy policy and Terms (written from actual data flows; team should review), JSON export via `GET /account/export` | widget test |
| No edit profile | Edit profile: photo add/change/remove (private `user-uploads` bucket, signed URLs, PNG/JPEG ≤ 5 MB), name, email change by confirmation link (email accounts only; Google accounts read-only) | `test_profile_avatar_api.py` (real Supabase) + widget test |
| Edit goal / View archive were stubs | Edit goal sheet; archived goals sheet with Restore | widget test |
| Skipped days were never folded back in | `POST /schedule/catch-up` on app open/resume (throttled 10 min): past planned sessions (≤ 14 days) → missed, one replan into free slots under the daily target | `test_catch_up_api.py` (real Supabase) + emulator |
| Missed sessions showed as "NOW" and counted as planned (found during device check) | Client maps `missed` status: dimmed "Missed" pill, excluded from counts, no reschedule actions | emulator screenshot |

Not verified on the deployed API: `/profile/avatar` and `/schedule/catch-up` need a Render deploy. Email change also needs Supabase "Secure email change" and the redirect allow-list confirmed (S5/S6).
Still stubbed: Focus options, resource Link import, review "Save as draft".
