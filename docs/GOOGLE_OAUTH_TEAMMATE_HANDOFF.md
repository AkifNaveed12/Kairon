# Kairon — Google OAuth Setup: Handoff for the Google Cloud Console Owner (Phase 6)

> Written 2026-12-08. **Who does this:** the teammate who owns the Google Cloud project. Nobody else on the team
> can change it. Nothing below needs a code change. After you finish, tell the team and they run the checks in §6.
> Client IDs and SHA fingerprints are identifiers, not secrets. **Never** send the client secret in chat or commit it.

## 0. Status (updated 2026-12-08 16:00)

| Item | State |
|---|---|
| Android client for SHA-1 `CF:F3:…:6A:EC` | ✅ created. **Sign-in verified** on the emulator (release APK) |
| Render redirect URI on the Web client | ✅ saved. Google accepts it (checked: no `redirect_uri_mismatch`) |
| Test users for Calendar | ❌ `hello.hamzaali712@gmail.com` gets `Error 403: access_denied`. Add it (and every tester) under Audience → Test users |
| Other teammates' SHA-1s | ⏳ waiting for their fingerprints |
| Supabase redirect allow-list (`com.kairon.kairon://login-callback`) | ⏳ not confirmed |

## 1. What was broken and why

Google sign-in in the Android app fails on every emulator and phone with:

```
GoogleSignInException: UNREGISTERED_ON_API_CONSOLE
"This android application is not registered to use OAuth2.0"
```

Cause: the Google Cloud project has **no Android OAuth client** for package `com.kairon.kairon` with the SHA-1 of the
key that signed the APK. The code is correct, so **only the console needs to change.**

## 2. How Kairon uses Google (so you configure the right things)

| Feature | Flow | Google pieces it needs |
|---|---|---|
| **Sign in with Google** | Native Android: `google_sign_in ^7.2.0` (Credential Manager) → Google ID token → `supabase.auth.signInWithIdToken` | **Android** OAuth client (package + SHA-1), **plus** the **Web** client as `serverClientId`; the Supabase Google provider holds the Web client ID |
| **Google Calendar sync** | Server-side OAuth on the Render backend → callback on Render → tokens stored encrypted | **Web** OAuth client with the Render redirect URI, the Calendar API enabled, and the `calendar.events` scope |

- **No Firebase.** Do **not** download `google-services.json`, and do not create a Firebase project for this.
- **No browser redirect for sign-in.** Native sign-in does not use the Supabase `/auth/v1/callback` URL (see §3.4).
- **One Web client is used for both.** The app's `GOOGLE_WEB_CLIENT_ID` and the backend's `GOOGLE_OAUTH_CLIENT_ID` are
  **the same client** in project number **`821283106222`** (checked 2026-12-08). All steps below happen in that project.

## 3. Steps in Google Cloud Console

Open https://console.cloud.google.com and select the project whose **project number is `821283106222`**
(Dashboard → Project info). Each step is idempotent: if an item already exists, check it and continue.

### 3.1 Android OAuth client (fixes sign-in)

APIs & Services → **Credentials** → **Create credentials → OAuth client ID**:

| Field | Value |
|---|---|
| Application type | **Android** |
| Name | `Kairon Android (<owner>-debug)` |
| Package name | `com.kairon.kairon` (exact; from `mobile/android/app/build.gradle.kts` `applicationId`) |
| SHA-1 certificate fingerprint | one per machine and keystore, see the table below |

Each Android client holds **one** SHA-1, so create one client per fingerprint. All of them share the same package.

| Signing key | SHA-1 | SHA-256 (for reference) | Status |
|---|---|---|---|
| Hamza's laptop: debug keystore (`%USERPROFILE%\.android\debug.keystore`) | `CF:F3:28:6B:B6:2D:5C:E5:C6:73:16:0B:CE:81:6D:3E:27:F8:6A:EC` | `35:35:63:38:CD:DA:26:38:FC:07:62:03:2F:28:3E:4A:AE:EA:CB:5F:86:04:07:63:E9:D9:C4:C4:0B:F8:AA:D3` | **add now** |
| Each other teammate who builds APKs (debug keystore) | each teammate sends theirs (see below) | | add when received |
| Release keystore (Phase 9) | not created yet | | add when the release key exists |
| Google Play app signing | only if the app goes to the Play Store | | n/a for now |

**Why one SHA-1 per teammate:** the release APK is currently signed with the **debug** key of whoever builds it
(`signingConfig = debug`). Each laptop's debug key is different, so an APK built on a laptop whose SHA-1 is not
registered fails with the same error. A shared release keystore (Phase 9) will replace this with one fingerprint.

How a teammate gets their SHA-1 (Windows, in the repo):

```sh
cd mobile/android
./gradlew signingReport        # look for "Variant: release" (or debug) → SHA1
```

or

```sh
keytool -list -v -alias androiddebugkey -keystore "%USERPROFILE%\.android\debug.keystore" -storepass android -keypass android
```

### 3.2 Web OAuth client (check only)

Credentials → the **Web application** client whose ID starts with `821283106222-` and matches `GOOGLE_WEB_CLIENT_ID`:

- [ ] Type is **Web application**. It must not be an Android client: `serverClientId` must be a Web client.
- [ ] **Authorized redirect URIs** contains **exactly**:
  ```
  https://kairon-api-9inz.onrender.com/api/v1/integrations/google-calendar/callback
  ```
  Keep `http://localhost:8000/api/v1/integrations/google-calendar/callback` as well if teammates test Calendar
  against a local backend.
- [ ] Do **not** add the Render URL anywhere else. Authorized JavaScript origins are not needed.

### 3.3 APIs, consent screen and test users

- [ ] APIs & Services → **Library** → **Google Calendar API** → Enabled.
- [ ] **Google Auth Platform → Branding:** app name `Kairon` and a support email.
- [ ] **Data access (scopes):** `openid`, `.../auth/userinfo.email`, `.../auth/userinfo.profile` and
      `https://www.googleapis.com/auth/calendar.events`. Sign-in uses only the three basic scopes. The Calendar
      connection requests only `calendar.events` (`backend/app/modules/integrations/providers/google_calendar/adapter.py`).
- [ ] **Audience:** while the publishing status is **Testing**, add every tester's Gmail under **Test users**.
      Otherwise sign-in works but Calendar connect is blocked for them. `calendar.events` is a *sensitive* scope,
      so publishing to everyone later requires Google verification.

### 3.4 Not needed for Kairon (please don't change)

- No Firebase project or `google-services.json`.
- No `https://cnvghdlcwsqxcdmfgyep.supabase.co/auth/v1/callback` redirect: Kairon uses native ID-token sign-in, not the
  Supabase browser redirect flow. Adding it does no harm if it is already there.
- No new Web client. Rotating or replacing it would break the backend (`GOOGLE_OAUTH_CLIENT_ID` on Render), the app
  build (`GOOGLE_WEB_CLIENT_ID`) and Supabase together.

## 4. Steps in the Supabase dashboard (project `cnvghdlcwsqxcdmfgyep`)

| # | Where | What | Status |
|---|---|---|---|
| 1 | Authentication → Sign In / Providers → **Google** | Enabled ✔ (verified via `/auth/v1/settings`). **Client IDs** must contain the Web client ID from §3.2, with its secret in **Client Secret**. Leave "Skip nonce checks" **off** unless sign-in later fails with a *nonce* error | check |
| 2 | Authentication → **URL Configuration** → Redirect URLs | add `com.kairon.kairon://login-callback`. Used by email confirmation and password reset (`Env.authRedirectUrl`); the Android intent filter already matches it | **add** |

## 5. Render (backend), already done by Akif

| Variable | Value | Status |
|---|---|---|
| `GOOGLE_OAUTH_CLIENT_ID` / `GOOGLE_OAUTH_CLIENT_SECRET` | the Web client from §3.2 | set ✔ |
| `GOOGLE_OAUTH_REDIRECT_URI` | `https://kairon-api-9inz.onrender.com/api/v1/integrations/google-calendar/callback` | set ✔ (the backend refuses http/localhost in production) |

If the Web client secret is ever rotated, update it in **both** Render and Supabase (§4 #1).

## 6. Verification after the console changes

Changes can take **5 minutes to a few hours** to propagate. Uninstall and reinstall the app before testing.

| # | Test | Expected |
|---|---|---|
| 1 | Emulator, debug or release APK built on Hamza's laptop → Continue with Google | account picker → signed in → Today screen; Settings shows "Signed in with Google" |
| 2 | Same test on a physical phone | same |
| 3 | APK built by another teammate (after their SHA-1 is added) | same |
| 4 | Sign out → Continue with Google again | works; no `UNREGISTERED_ON_API_CONSOLE` in `adb logcat` |
| 5 | Settings → Integrations → Connect Google Calendar | Google consent shows `calendar.events` → returns to the app → status "Connected" |
| 6 | A Gmail **not** in Test users → Calendar connect | blocked with "access denied" (expected while in Testing) |
| 7 | Sign up with email → confirmation email link on the phone | opens Kairon (needs §4 #2) |

Error codes and what they mean:

| Seen in `adb logcat` / app | Meaning | Fix |
|---|---|---|
| `UNREGISTERED_ON_API_CONSOLE` | package + SHA-1 of this APK not registered | §3.1 with this machine's SHA-1, then wait |
| `[16] Account reauth failed` / `canceled` right after picking an account | Android client in a **different** project than the Web client | create the Android client in project `821283106222` |
| Supabase `Unacceptable audience in id_token` | Supabase Google provider has a different Client ID | §4 #1: put the Web client ID |
| Supabase `nonce` error | nonce check mismatch | §4 #1: enable "Skip nonce checks" |
| Calendar `redirect_uri_mismatch` | Render URI missing on the Web client | §3.2 |
| Calendar `access_denied` / "app not verified" | user not in Test users | §3.3 |

## 7. Information the team needs back from you

1. Confirmation that the Android client(s) were created (client IDs are fine to share; secrets are not).
2. Confirmation that the Render redirect URI is on the Web client, and the Calendar API is enabled.
3. The consent-screen publishing status (Testing / In production) and who is on the Test users list.
4. Whether the Supabase Google provider shows the same Web client ID (§4 #1).
