# Kairon — Bug & Functionality Audit (Phase 2)

> Started 2026-12-08. Environment: debug build, emulator `Medium_Phone_API_37.0` (Android 17 / API 37, x86_64, Google Play image),
> local API `uvicorn app.main:app --host 0.0.0.0 --port 8000` against the dev Supabase project, `--dart-define-from-file=env/dev.json`
> (`API_BASE_URL=http://10.0.2.2:8000/api/v1`).
> Status legend: **VERIFIED** = reproduced or observed with evidence · **CODE** = confirmed by reading code, not yet run · **OPEN** = not yet tested.

## 1. Environment checks (evidence)

| Check | Result | Evidence |
|---|---|---|
| Backend `/health` | 200 `{"status":"ok"}` | curl, backend log |
| Backend `/ready` (DB) | 200 `{"status":"ready"}` (3.5 s first hit) | curl |
| Debug build on emulator | Builds and launches; `Supabase init completed` | flutter_run.log |
| Supabase auth settings (public `/auth/v1/settings`) | signup enabled; **email confirmation required** (`mailer_autoconfirm=false`); providers enabled: `google`, `email` | HTTP GET |
| Laptop LAN IP | Wi-Fi `192.168.0.103` (matches `env/phone.json` today; DHCP may change it) | `Get-NetIPAddress` |
| Windows inbound firewall rule for TCP 8000 | **None found** | `Get-NetFirewallRule` |

## 2. Issue register

### K-01 — APK installation fails on some devices — OPEN (needs failing device or its error text)
- **Code facts:** `release { signingConfig = debug }` (`android/app/build.gradle.kts`). Every machine has its own debug keystore; this machine's was generated 2026-12-08. `minSdk = flutter.minSdkVersion`.
- **Likely causes, in order:**
  1. An APK signed on laptop A installed over one signed on laptop B gives "App not installed / package conflicts".
  2. The device's Android version is below minSdk.
  3. A split/ABI-specific APK was shared.
  4. Play Protect blocking the unknown source.
- **Reproduce:** install APK-A, then `adb install -r` APK-B built on another machine. Expect `INSTALL_FAILED_UPDATE_INCOMPATIBLE`.
- **Fix (Phase 3/9):** one permanent release keystore shared securely by the team, plus a universal APK. Ask users to uninstall older builds once.
- **Verify:** fresh install and upgrade install of two builds from different machines, both signed with the release key.

### K-02 — "Couldn't reach Kairon. Check your connection and try again." — CODE
- **Where:** `ApiException.fromDio` (`core/networking/api_client.dart`) returns this text for **any** request with no HTTP response (connect timeout 15 s, DNS failure, refused, cleartext blocked). `SupabaseAuthRepository._guard` shows the same text for `AuthRetryableFetchException`.
- **Root cause for phone builds:** `env/phone.json` points at `http://192.168.0.103:8000`. That only works when:
  - the phone is on the same Wi-Fi,
  - the laptop still has that IP,
  - uvicorn is running with `--host 0.0.0.0`, and
  - Windows Firewall allows inbound 8000. **No such rule exists on this machine.**
- **Fix:**
  - Deploy the API over HTTPS (Phase 4) and build production with that URL (Phase 3).
  - For LAN testing, add a firewall rule (documented, dev only).
  - Make the message distinguish "server unreachable" from "no internet".
- **Verify:** release APK on a physical phone on mobile data reaches the Render URL.

### K-03 — Infinite loading on some screens — PARTLY VERIFIED
- **Observed:** Plan → Week showed skeleton placeholders for ~15 s before data appeared.
- **Backend log for the same session:** each simple GET took **1.2–6.2 s** (`/schedule` 6191 ms, `/profile` 3581 ms, `/weekly-targets` 3225 ms). The database is Supabase **ap-southeast-1 (Singapore)** via the transaction pooler, and the API ran on a laptop in Pakistan, so every query pays the long round trip (Supabase auth health RTT measured 1.1 s).
- Screens that chain several calls therefore load for 10–20 s. On a slower phone network they approach the app's 15 s Dio timeout and turn into "Couldn't reach Kairon".
- **Fix:**
  - Host the API in Render's **Singapore** region, next to the database (Phase 4).
  - Re-measure there.
  - Then review per-screen request fan-out if anything is still slow.
- Still to test: backend-down behaviour (needs a signed-in session).
- **Code facts verified:**
  - All job-polling loops are bounded:
    - plan generation: 180 × 350 ms
    - timetable: 120 × 450 ms
    - roadmap: 120 × 450 ms
    - integrations: 40 × 500 ms
  - Dio has 15 s timeouts.
  - A polling loop is therefore unlikely to spin forever.
- **Candidates to reproduce:**
  - (a) `SplashScreen._route` swallows API errors and sends a signed-in, *not-onboarded* user to Today, whose data can't exist.
  - (b) Screens built on Riverpod providers that never surface an error state.
  - (c) The roadmap poll treats `dead` as non-terminal and then casts a null `result` (`roadmap_ai_repository.dart`), which throws a TypeError instead of a clean error.
  - (d) The timetable poll gives up at ~54 s while the backend vision timeout is 120 s, so the user sees "timed out" while the job may still succeed.

### K-04 — Some pages do not appear — OPEN
- Candidate: the same splash fallback as K-03(a). Also check every bottom-nav destination and deep route once signed in.

### K-05 — No dedicated profile page — VERIFIED (code)
- There is no `/profile` route in `app_router.dart`. Settings shows a read-only `_ProfileCard` (name/email from the auth session).
- The backend already supports `GET/PATCH /api/v1/profile`, `GET /account/export` and `DELETE /account`. The app calls `GET /profile` (splash, settings preferences) and `DELETE /account`.
- **Missing UI:** edit display name, timezone and other profile fields; "Export my data" (backend exists, UI stub).
- **Fix:** add a Profile screen backed by the existing endpoints (feature work, Phase 3+ with approval).

### K-06 — Basic actions do not work — VERIFIED (code: placeholders show "not yet available")

| Screen | Action | File |
|---|---|---|
| Today | Quick add (+) | `today/presentation/screens/today_screen.dart:57` |
| Plan | Quick add / Plan settings | `plan/presentation/screens/plan_screen.dart:178` |
| Goals | Goal archive | `goals/presentation/screens/goals_screen.dart:263` |
| Goal detail | Edit goal | `goals/presentation/screens/goal_detail_screen.dart:46` |
| Focus mode | Focus options | `focus_session/presentation/screens/focus_mode_screen.dart:238` |
| Onboarding review | Save as draft | `onboarding/presentation/screens/review_screen.dart:109` |
| Onboarding resources | Link import | `onboarding/presentation/screens/resources_screen.dart:173` |
| Onboarding roadmap | Step-by-step roadmap builder | `onboarding/presentation/screens/roadmap_screen.dart:224` |
| Settings | Privacy policy, Terms of service, Export my data | `settings/presentation/screens/settings_screen.dart:188-190` |
| Auth | Set a new password after a reset link (link opens the app, no screen) | `auth/data/supabase_auth_repository.dart:73` |
| Auth | Terms / Privacy links on the sign-in screen are plain text | `auth/presentation/screens/auth_screen.dart:118` |

These are missing implementations, **not** network failures. The team must decide which are in scope for this release.

### K-07 — Google Sign-In fails on emulators and phones — **FIXED 2026-12-08 (console)**
- **Fixed 2026-12-08 15:57:** the console owner created the Android OAuth client (`com.kairon.kairon` + SHA-1 `CF:F3:…:6A:EC`) in project `821283106222`. On the production release APK (Render API), Continue with Google → account picker → Supabase session → onboarding. The DB shows a new user with provider `google` and an auto-created profile. APKs built on other laptops still need their SHA-1 registered (`docs/GOOGLE_OAUTH_TEAMMATE_HANDOFF.md` §3.1).
- **Reproduced 2026-12-08 09:55** (debug build, emulator, a team member's Google account added to the emulator):
  1. Tap Continue with Google.
  2. Pick the account.
  3. Google Play services logs:
     `Server returned error: This android application is not registered to use OAuth2.0, please confirm the package name and SHA-1 certificate fingerprint match what you registered in Google Developer Console` and `[8] Unknown error [status=UNREGISTERED_ON_API_CONSOLE]`.
  4. Credential Manager returns an error and the user is back on the sign-in screen.
- **Root cause:** there is no Android OAuth client for package `com.kairon.kairon` + this build's signing SHA-1 in the Google Cloud project that owns `GOOGLE_WEB_CLIENT_ID`. Every machine's debug key and every release key needs its own entry, so the error appears on every device whose APK came from an unregistered key.
- **Fix:** Google Cloud Console (teammate), see Phase 6 handoff. No app code change is required for this error. Phase 3 added a debug log of the `GoogleSignInException` code.
- Earlier notes (kept for history):
- **Observed (2026-12-08, emulator, debug build):** tapping "Continue with Google" opens Google's account sheet titled **"Choose an account — to continue to Kairon"**. So `GOOGLE_WEB_CLIENT_ID` is valid and belongs to a project with a "Kairon" consent screen. Cancelling shows "Google sign-in was cancelled." (handled correctly). The emulator has no Google account, so the flow stopped there.
- **Not yet observed:** what happens after an account is chosen. That is where a package/SHA-1 mismatch fails (`GoogleSignInException` with a configuration/`DEVELOPER_ERROR`-type code), and where Supabase `signInWithIdToken` can reject the token if the Web client ID is missing from the provider's authorized client IDs.
- **Code facts:** `google_sign_in 7.x` → `GoogleSignIn.instance.authenticate()` (Android Credential Manager) → `idToken` + access token for `email profile` → `supabase.auth.signInWithIdToken(provider: google)`. No redirect URI is involved. `_guard` hides the exception code (all non-cancel errors → generic text).
- **Debug SHA-1 of this machine:** `CF:F3:28:6B:B6:2D:5C:E5:C6:73:16:0B:CE:81:6D:3E:27:F8:6A:EC` (keystore created 2026-12-08). It must be registered in an **Android** OAuth client (`com.kairon.kairon`) in the same GCP project as the Web client. The teammate must confirm whether it is.
- **Needed to finish:** a Google test account signed in on the emulator (done by a team member, not by Claude), then capture logcat and the exception code. Phase 6 adds code logging.

### K-09 — Fixed commitments show impossible times — NEW, OBSERVED
- Today/Plan show "Further classes **11:00 – 04:30 (17h 30m)**" and "**09:30 – 01:00 (15h 30m)**". These look like afternoon end times (16:30, 13:00) stored as early-morning 12-hour values, which makes the class span overnight. They are the 8 manual entries with AM/PM mistakes already recorded in HANDOFF.md §8 (new entries over 16 h are rejected since QA pass 2). The founding user must delete them in the app.
- **To investigate (with approval):** the source row in `fixed_commitments`, and the timetable parser's AM/PM handling (`backend/app/modules/timetable_import/`, `ai/spreadsheet.py`).

### K-08 — Integrations depend on developer credentials — VERIFIED (config + screenshots)
- `error_screenshot/` shows "Google Calendar integration is not configured on this server", "Notion integration is not configured on this server", "Voice transcription is not configured" and "YouTube: Not available". These are the backend's 503 responses when the env vars are empty.
- The current `backend/.env` now has Groq/Gemini/YouTube/Google Calendar values but **no Notion or GitHub OAuth values**, and the Calendar redirect is `http://localhost:8000/...` (a phone's browser cannot reach it).
- Ownership model is analyzed in Phase 7.

### K-10 — Voice draft: "Couldn't hear speech clearly" — FIXED 2026-12-08 (needs Render deploy for the server half)
- **Reported** by the team on the emulator (onboarding → roadmap → Voice draft).
- **Evidence:**
  - the live STT endpoint transcribes real speech correctly: a 4.2 s WAV gave "Add a task to finish the database report by Friday evening." in 1.7 s
  - the app's recorder produces valid 16 kHz PCM-16 WAV
  - the Android emulator's virtual microphone records **silence** unless *Extended controls → Microphone → "Virtual microphone uses host audio input"* is on (the toggle resets on every emulator start)
  - a second bug was found while testing: a **silent** clip sent to Groq Whisper comes back as the invented text **"Thank you."**, which could become a fake task
- **Fix:**
  - app: `isSilentPcm16Wav()` checks the clip before upload and shows "We didn't pick up any sound. Check that your microphone is on and not muted, or type instead." Nothing is uploaded
  - backend: `is_silent_pcm16_wav()` returns 422 `NO_SPEECH_DETECTED` before calling the provider, which stops the hallucinations
  - tests: 1 backend unit test, plus 2 Flutter tests (silence detection; a silent clip is never uploaded)
- **On a device:** use a physical phone, or enable host audio input on the emulator.
- **Related gap:** voice draft is only reachable from onboarding (roadmap step). The Today "+" says "Quick add isn't available yet" (K-05).

### K-11 — Timetable import: "Timetable extraction timed out" — FIXED 2026-12-08 (app; backend speed-up needs deploy)
- **Evidence:** `ai_interactions` shows the team's photo import **succeeded server-side after 115 s** (Gemini `gemini-3.5-flash`, 12 events). The app stopped polling after about 78 s (120 polls × 450 ms + round trips), so it reported a timeout for an import that completed.
- **Measured (synthetic 12-class timetable image, same production prompt):**
  - default thinking: 46.5 s
  - `thinkingLevel=low`: 18.7–37.8 s
  - `minimal`: 33.0 s
  - under load, `low` once took 88 s
  - all variants extracted 12/12 classes
- **Fix:**
  - app: polls on a **4-minute wall-clock budget** with backoff (0.6 s → 3 s) and tells the user "Photos can take a minute or two. Keep this open."
  - backend: Gemini 3 requests send `thinkingConfig.thinkingLevel = "low"` (older fallback models are untouched, because they reject the field)
  - test: a slow extraction is polled until review, then times out on budget

## 3. Feature test checklist (debug emulator, local API)

| # | Feature | Status | Evidence / note |
|---|---|---|---|
| 1 | Launch → welcome (signed out) | **PASS** | screenshot 01 |
| 2 | Welcome → auth screen | **PASS** | screenshot 02 |
| 3 | Google sign-in sheet opens | **PASS** | screenshot 03 |
| 4 | Google sign-in cancel handled | **PASS** | screenshot 04 |
| 5 | Google sign-in complete | **PASS** (2026-12-08, after the console fix) | was `UNREGISTERED_ON_API_CONSOLE` (K-07); now signs in on the release APK against Render |
| 6 | Email sign-up (confirmation mail) | OPEN | needs an inbox the team controls |
| 7 | Email sign-in | **PASS** (session existed) | Settings shows "Signed in with Email"; profile, schedule, goals and notifications loaded (all 200) |
| 8 | Splash → onboarding for new user | OPEN | |
| 9 | Onboarding: domains → timetable → goals → roadmap → resources → review → generate → plan review | OPEN | |
| 10 | Today / Plan / Goals / Resources / Settings tabs | **PASS (slow)** | all render; Plan ~15 s skeleton (K-03) |
| 11 | Task detail, focus session, session summary | OPEN | |
| 12 | Voice draft (Groq) | OPEN | |
| 13 | Timetable import image/xlsx (Gemini) | OPEN | |
| 14 | AI roadmap | OPEN | |
| 15 | Notifications feed (Realtime) | OPEN | |
| 16 | Integrations sheets (Calendar/GitHub/Notion/YouTube) | OPEN | |
| 17 | Sign out / session restore | Sign out **PASS** → Welcome; restore OPEN | |
| 18 | Delete account | OPEN | destructive: only on a throwaway account |
| 19 | Backend stopped → error states (K-02/K-03) | OPEN | |
| 20 | Offline queue + sync banner | OPEN | |
