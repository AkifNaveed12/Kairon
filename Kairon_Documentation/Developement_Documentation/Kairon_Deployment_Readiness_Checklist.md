# Kairon --- Architecture, Deployment & Release Readiness Checklist

> **Purpose:** Use this document to inspect the existing repository,
> establish how Kairon is actually wired, fix development/production
> configuration, verify Google Sign-In, and ship a tested Android
> release.
>
> **Important:** This is an audit and execution checklist, not a claim
> that the repository has already been inspected. Mark each item only
> after verifying it in code, configuration, logs, or the relevant
> provider dashboard. Do not assume Kairon uses FastAPI, Supabase Auth,
> Firebase, or a particular OAuth flow until the repository confirms it.

## 0. Release objective and current known context

> **Phase 1 audit (2026-12-08):** see `docs/ARCHITECTURE_AUDIT.md`,
> `docs/SERVICE_DEPENDENCY_MAP.md`, `docs/ENVIRONMENT_VARIABLES.md`.
> Verified: one FastAPI backend (`backend/app/main.py`), Supabase Auth with
> native Google ID-token sign-in, no Firebase, no `render.yaml`; the LAN URL
> comes from git-ignored `mobile/env/phone.json` plus the committed
> `network_security_config.xml`. Render CLI was not found on PATH; the Render
> workspace was checked through the Render API (no Kairon service yet).

### Known from the project discussion

-   [x] Flutter/Dart provides the Android application, UI, navigation,
    state, and Dart data models.
-   [x] Python is used for AI-related functionality.
-   [x] A local API address `http://192.168.0.103:8000/api/v1` was found
    embedded in the previously inspected APK. Confirm where it
    originates in source code.
-   [x] The Python service has not yet been deployed to a public
    production URL (as reported by the team).
-   [x] Google Sign-In fails on multiple emulators and physical devices;
    therefore do not classify it as only a
    physical-device/release-signing issue.
-   [ ] The team has used personal API credentials for YouTube, Notion,
    Google Docs, or related integrations during local testing.
-   [ ] Render CLI is already connected, according to the team. Verify
    the selected account, workspace, service, and deployment target
    before deploying.

### Definition of done

-   [ ] Repository architecture and all runtime dependencies are
    documented.
-   [ ] Every service has a clear owner, runtime, environment, and
    deployment target.
-   [ ] No production APK points to localhost, emulator-only IPs,
    private LAN IPs, or development-only services.
-   [ ] Backend and integrations work from a clean environment, not only
    from a developer's machine.
-   [x] Google Sign-In works using the intended production OAuth
    configuration. *(2026-12-08: release APK + Render + Supabase, emulator. Other teammates' SHA-1s still pending)*
-   [ ] Core user journeys pass on emulator and at least one physical
    Android device.
-   [ ] A signed release artifact is tested before publishing.
-   [ ] Secrets, user data, and third-party OAuth tokens are handled
    safely.

------------------------------------------------------------------------

## 1. Repository reconnaissance --- understand before changing

### 1.1 Inventory the repository

-   [x] Record the repository URL, branch, latest commit, and release
    tag.
-   [x] Identify the Flutter application root (`pubspec.yaml`).
-   [x] Identify all Python directories and entry points (`main.py`,
    `app.py`, `manage.py`, etc.).
-   [x] Identify whether there are multiple Python services, workers,
    scripts, or AI model processes.
-   [x] Identify Dockerfiles, `render.yaml`, `requirements.txt`,
    `pyproject.toml`, `Procfile`, and deployment scripts.
-   [x] Identify Supabase files/migrations/functions, Firebase files,
    and other hosted services.
-   [x] Identify CI workflows under `.github/workflows/`.
-   [x] Identify all environment templates (`.env.example`,
    `env.sample`, etc.).
-   [x] Check `.gitignore` and confirm real `.env` files, credentials,
    keystores, and service-role keys are not committed.

### 1.2 Build a verified architecture map

Complete this table from actual imports, call sites, configuration, and
runtime behavior.

  -----------------------------------------------------------------------------------
  Component               What to record                      Verified value
  ----------------------- ----------------------------------- -----------------------
  Flutter app             Entry point, state management,      
                          routing                             

  Dart data models        Which API/database responses they   
                          represent                           

  Python service(s)       Framework, entry point,             
                          responsibilities                    

  AI runtime              Hosted API, local model, downloaded 
                          model, GPU requirement              

  API transport           REST, WebSocket, gRPC, direct SDK,  
                          other                               

  Database                Supabase/Postgres/Firebase/other;   
                          who connects to it                  

  Authentication          Supabase Auth/Firebase/custom       
                          OAuth/other                         

  File storage            Supabase Storage/object             
                          storage/local disk                  

  External integrations   YouTube, Notion, Google Docs, etc.  

  Background jobs         Worker, scheduler, queues, cron     

  Hosting                 Render service(s), other providers  
  -----------------------------------------------------------------------------------

### 1.3 Trace real request flows

For each major feature, trace the complete path and record the source
files/functions.

-   [ ] App launch → configuration load → auth/session restore → initial
    screen.
-   [ ] Sign in → OAuth provider → callback/deep link → session
    persistence.
-   [ ] Profile screen → profile query/API → database policy → UI state.
-   [ ] Each AI feature → Dart service/client → Python endpoint →
    model/provider → response parsing → UI.
-   [ ] Each database feature → Dart Supabase client or Python API →
    database/table → RLS policy.
-   [ ] Each integration (YouTube/Notion/Google Docs) → consent → token
    handling → provider API → result.
-   [ ] Image/file upload and download → storage provider → access
    policy.
-   [ ] Logout → token/session cleanup → navigation state.

For every flow, record: 1. Triggering screen/button. 2. Dart method and
request payload. 3. URL/endpoint or SDK operation. 4. Python route (if
any). 5. External service/database involved. 6. Expected response and
error behavior. 7. Whether it works in debug emulator, release emulator,
and physical device.

### 1.4 Decide what actually needs deployment

Do not deploy Dart as a backend simply because the app is written in
Dart.

-   [ ] Flutter/Dart client: compiled into the Android APK/AAB and
    installed on the user's phone.
-   [ ] Python API/AI service: deploy only if the app calls it over a
    network or it must run continuously in the cloud.
-   [ ] Python scripts used only for development/data preparation: may
    not need deployment.
-   [ ] Supabase: already-hosted managed service if the project uses
    Supabase Cloud; verify project status and configuration.
-   [ ] Background workers/schedulers: deploy separately only if they
    must run independently of API requests.
-   [ ] Model files: determine whether they are bundled, downloaded,
    hosted by the Python service, or accessed through a third-party
    model API.

**Architecture decision:** A single Python deployment may host all
compatible API/AI routes. Separate services are justified only by
independent scaling, resource, security, availability, or runtime
requirements. Record the reason before creating multiple Render
services.

------------------------------------------------------------------------

## 2. Configuration and environment audit

### 2.1 Find every endpoint and environment-dependent value

Search the whole repository, including Dart, Python, Android, JSON,
YAML, and build scripts, for: - `localhost`, `127.0.0.1`, `10.0.2.2` -
private LAN addresses such as `192.168.x.x` and `10.x.x.x` - `http://`
endpoints - old Render/Railway/temporary tunnel URLs - Supabase project
URLs and keys - OAuth client IDs, redirect schemes, package IDs -
development/test flags and mock data - API keys and tokens

Suggested searches:

``` bash
# From repository root (if ripgrep is installed)
rg -n -i "localhost|127\.0\.0\.1|10\.0\.2\.2|192\.168\.|http://" .
rg -n -i "API_BASE_URL|SUPABASE|GOOGLE|CLIENT_ID|REDIRECT|NOTION|YOUTUBE" .
rg -n -i "TODO|FIXME|mock|dummy|fake|hardcoded" lib android python .
```

-   [x] For every match, classify it as intentional local development,
    test fixture, documentation, or a production defect.
-   [x] Confirm there are no hidden secondary API URLs in individual
    service classes.
-   [x] Confirm production configuration cannot silently fall back to a
    local address.

### 2.2 Establish explicit development and production configuration

> **Phase 3 (2026-12-08):** implemented in `mobile/lib/core/config/env.dart` (APP_ENV validation, unit tests in
> `mobile/test/core/env_test.dart`), split network security config (release HTTPS-only), `env/production.example.json`,
> backend `Dockerfile` binds `$PORT`, production settings reject http/localhost OAuth redirects. Evidence: a release
> APK built with `env/dev.json` shows "Kairon is not configured"; the release APK's network config has no cleartext domains.

Use one central configuration layer in Flutter. Example pattern (adapt
names and paths to the project):

``` dart
class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  static void validate() {
    if (apiBaseUrl.isEmpty) {
      throw StateError('API_BASE_URL is not configured');
    }
    if (environment == 'production' &&
        (apiBaseUrl.contains('localhost') ||
         apiBaseUrl.contains('127.0.0.1') ||
         apiBaseUrl.contains('192.168.'))) {
      throw StateError('Production API_BASE_URL is a local address');
    }
  }
}
```

Build examples:

``` bash
# Development: use the correct local address for the chosen test device.
flutter run --dart-define=APP_ENV=development \
  --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1

# Production: replace with the real deployed HTTPS API URL.
flutter build apk --release \
  --dart-define=APP_ENV=production \
  --dart-define=API_BASE_URL=https://YOUR-REAL-SERVICE.example.com/api/v1
```

Notes: - Android emulator `10.0.2.2` usually reaches the host machine's
loopback interface; a physical phone cannot use that emulator alias. - A
physical phone using a local development server needs the laptop's
reachable LAN IP, same network, server bound to an accessible interface
(not only `127.0.0.1`), and firewall rules. This is for testing, not
production. - `--dart-define` values are compiled into the app and are
not secrets. Never put private API keys, service-role keys, passwords,
or private tokens there. - Ensure API paths are joined consistently;
avoid accidental duplicated or missing `/api/v1` segments. - Ensure
production uses HTTPS and valid certificates.

### 2.3 Python environment

-   [x] Identify required Python version.
-   [x] Confirm dependencies are pinned/reproducible.
-   [ ] Identify model/provider credentials and runtime requirements.
-   [ ] Identify whether the service needs persistent disk, GPU, large
    model downloads, or long-running jobs.
-   [x] Confirm the app binds to `0.0.0.0` and uses the
    platform-provided port.
-   [x] Add health/readiness endpoint, e.g. `/health`, that does not
    expose secrets.
-   [ ] Add request timeouts, bounded retries, structured logs, and safe
    error responses.
-   [x] Confirm CORS only if browser-based clients require it; native
    Flutter HTTP requests are not governed by browser CORS in the same
    way.
-   [ ] Confirm no development-only file paths or local model paths are
    required in production.

Example Render start command only if the repository is confirmed to use
FastAPI + Uvicorn:

``` bash
uvicorn YOUR_MODULE:app --host 0.0.0.0 --port $PORT
```

Do not copy this command until the actual Python framework and ASGI/WSGI
entry point have been verified.

------------------------------------------------------------------------

## 3. Backend deployment readiness --- Render

### 3.1 Before creating/deploying a service

-   [ ] Confirm the Python service's root directory.
-   [ ] Confirm build command and start command from the actual
    framework.
-   [ ] Confirm the correct branch and repository are connected.
-   [ ] Confirm required environment variables are documented by name
    and purpose.
-   [ ] Confirm secrets are entered in Render's environment settings,
    not committed to Git.
-   [ ] Confirm model/provider API limits, expected memory/CPU, disk,
    and cold-start behavior.
-   [ ] Confirm whether a free service can sleep or restart and whether
    that is acceptable for the app's user experience.
-   [ ] Confirm any local filesystem writes are temporary or use
    persistent/object storage as appropriate.
-   [ ] Confirm logs do not print credentials, authorization headers,
    tokens, or personal data.

### 3.2 Deploy and verify

-   [ ] Deploy the Python service.
-   [ ] Save the exact public service URL.
-   [ ] Open the health endpoint and verify a successful response.
-   [ ] Test each API endpoint with valid, invalid, unauthenticated, and
    boundary inputs.
-   [ ] Verify database connectivity from the deployed service.
-   [ ] Verify AI provider/model connectivity from the deployed service.
-   [ ] Verify timeouts and errors are returned clearly.
-   [ ] Verify the service survives restart/redeploy.
-   [ ] Check logs for missing environment variables, import errors,
    model download failures, memory exhaustion, and provider errors.

Do not mark deployment complete merely because Render reports a
successful build. The deployed endpoints must pass functional tests.

------------------------------------------------------------------------

## 4. Supabase and data ownership

First establish whether Flutter connects directly to Supabase, Python
connects to Supabase, or both do.

> **Phase 5 (2026-12-08):** see `docs/SUPABASE_CONFIGURATION.md`. RLS is on for all 38 tables with owner-only
> policies. The isolation test passed 19/19 against the deployed API and REST (throwaway users deleted). The
> private bucket has no client policies. Fixed the same day: migration-history drift (history now 26/26),
> client grants (migration `20261208000016`: anon revoked, no TRUNCATE) and bucket limits (10 MB, 5 MIME types).
> Re-test: 22/22 passed. One shared project for dev and production (team decision). Dashboard items for the team: backup plan and auth redirect allow-list.

-   [x] Record Supabase project URL and the client-safe publishable/anon
    key location.
-   [x] Confirm no `service_role` or secret key is bundled in the APK.
-   [x] Inventory tables, relationships, storage buckets, Edge
    Functions, and migrations.
-   [x] Review Row Level Security (RLS) on every exposed table.
-   [x] Test that user A cannot read or modify user B's private records.
-   [x] Confirm profile rows are created and linked to the authenticated
    user ID.
-   [x] Confirm storage policies protect private files.
-   [ ] Confirm production and development data are intentionally
    separated.
-   [ ] Confirm backup and recovery expectations.

**Important client-data distinction:** Using one Supabase project does
not automatically give each client/customer their own database. If
Kairon is a multi-user product, users normally have separate records
protected by authentication and RLS (for example,
`user_id = auth.uid()`). If a client truly needs a separate
database/tenant, that requires an explicit tenant-isolation and
provisioning design.

------------------------------------------------------------------------

## 5. Google Sign-In --- mobile-specific audit

Google Sign-In failing on both emulators and physical phones means
investigate the entire OAuth flow. Do not assume release SHA
fingerprints are the only cause.

### 5.1 Identify the authentication implementation

> **Verified 2026-12-08:** Supabase Auth + `google_sign_in ^7.2.0` native ID-token flow (no redirect). Emulator error:
> `UNREGISTERED_ON_API_CONSOLE`, "This android application is not registered to use OAuth2.0"
> (package `com.kairon.kairon` + signing SHA-1 not registered). See `docs/BUG_AND_FUNCTIONALITY_AUDIT.md` K-07.

-   [x] Is the app using Supabase Auth with Google provider?
-   [ ] Firebase Authentication?
-   [ ] `google_sign_in` plus a custom backend?
-   [ ] Another OAuth library/provider?
-   [x] Identify exact package names and versions.
-   [x] Trace the sign-in method, callback, token exchange, session
    creation, and error handling.
-   [x] Capture the full exception/error code from emulator logs.

The correct console configuration depends on this answer. Do not mix
Firebase instructions with a Supabase-only OAuth flow.

### 5.2 Android application identity and signing

Record the exact: - \[x\] Android `applicationId` from Gradle (not
merely the display name). - \[x\] Debug signing certificate SHA-1 and
SHA-256. - \[x\] Release signing certificate SHA-1 and SHA-256 (docs/RELEASE.md). - \[ \]
Play App Signing certificate fingerprints if the app will be distributed
through Google Play. - \[ \] OAuth Android client configured with the
exact package name + matching certificate fingerprint.

Obtain local debug certificate fingerprints (default debug keystore):

``` bash
keytool -list -v \
  -alias androiddebugkey \
  -keystore ~/.android/debug.keystore \
  -storepass android \
  -keypass android
```

On Windows, the default keystore is normally under:

``` text
%USERPROFILE%\.android\debug.keystore
```

For a release keystore, use the actual keystore path and alias:

``` bash
keytool -list -v -keystore PATH_TO_RELEASE_KEYSTORE -alias YOUR_ALIAS
```

Never share or commit the keystore or its passwords. SHA fingerprints
are identifiers, not private signing keys.

### 5.3 Google Cloud Console / provider setup

> **Phase 6 (2026-12-08):** handoff written in `docs/GOOGLE_OAUTH_TEAMMATE_HANDOFF.md`. It covers:
> project number `821283106222`; an Android client for `com.kairon.kairon` with SHA-1 `CF:F3:…:6A:EC` (plus one per
> teammate); the existing Web client (shared by app sign-in and Calendar) with the Render callback; the Calendar API;
> consent-screen test users; and the Supabase Google provider and redirect allow-list. The 5.3/5.4 items stay open
> until the console owner confirms and the §6 checks pass. Native ID-token flow, so the Supabase `/auth/v1/callback` is not used.

-   [ ] Select the correct Google Cloud project.
-   [ ] Configure OAuth consent screen / Google Auth Platform branding
    and audience.
-   [ ] Add required test users while the app is in testing mode, or
    complete the publishing/verification steps appropriate to requested
    scopes.
-   [ ] Create/verify an **Android OAuth client** using the exact
    Android package name and the relevant SHA-1 fingerprint. Add
    separate clients for debug and release certificates when needed.
-   [ ] If the implementation requires a **Web application OAuth client
    ID**, create/verify that separately. Do not substitute an Android
    client ID where a Web client ID is required.
-   [ ] Configure only the scopes actually needed; sensitive/restricted
    Google scopes may require additional verification.
-   [ ] Check OAuth consent-screen publishing status and test-user
    restrictions.

### 5.4 Supabase-specific Google provider setup (only if Supabase Auth is confirmed)

-   [ ] Enable Google in Supabase Authentication → Sign In / Providers.
-   [ ] Put the correct Google **Web client ID and client secret** into
    the Supabase Google provider configuration, if required by the
    selected Supabase flow.
-   [ ] Copy the exact Supabase callback URL displayed by the Supabase
    dashboard. It commonly has this form:

``` text
https://YOUR_PROJECT_REF.supabase.co/auth/v1/callback
```

-   [ ] Add that exact callback URL to the Google OAuth Web client's
    **Authorized redirect URIs**.
-   [ ] Do not invent or substitute the Render API URL for the Supabase
    OAuth callback.
-   [ ] Configure the mobile app's return/deep-link URL in the Flutter
    OAuth flow and in Supabase Authentication → URL Configuration /
    allowed redirect URLs as applicable.
-   [x] Ensure the app's Android intent filter and redirect
    scheme/host/path match the URI used in code exactly.
-   [ ] Test the complete browser → Google → provider callback → app
    deep link → session exchange flow.

### 5.5 Firebase-specific setup (only if Firebase Authentication is confirmed)

-   [ ] Register the exact Android package/application ID in the correct
    Firebase project.
-   [ ] Add debug and release SHA-1/SHA-256 fingerprints in Firebase
    project settings.
-   [ ] Enable Google as a Firebase Authentication provider.
-   [ ] Download the correct `google-services.json` for that Android app
    and place it in the required Android app module location.
-   [ ] Verify Gradle Google Services plugin configuration.
-   [ ] If using Play App Signing, add the Play app-signing certificate
    fingerprint too.
-   [ ] Verify callback/intent-filter configuration required by the
    actual plugin.

### 5.6 Google URL terminology --- do not confuse these

-   **Authorized redirect URI:** A callback endpoint used by the OAuth
    provider/server flow. For Supabase Auth, use the exact callback
    shown by Supabase (commonly `/auth/v1/callback`).
-   **Android OAuth client:** Identified by Android package name and
    signing certificate SHA-1; it is not configured by adding a website
    URL.
-   **Authorized JavaScript origins:** Relevant to browser-based web
    OAuth clients; generally not the field used to identify a native
    Android app.
-   **Mobile deep link/redirect URI:** The URI that returns the OAuth
    result to the installed app; must match the app's configured intent
    filter and provider allow-list.
-   **Render API URL:** Your backend base URL. It is not automatically
    an OAuth redirect URI.
-   **Supabase project URL:** The hosted Supabase endpoint; it is not
    the Android app's deep-link URI.

Do not fill console fields until the exact authentication SDK and flow
have been identified from the repository.

------------------------------------------------------------------------

## 6. Third-party integrations and client-owned credentials

The team has used personal credentials for local testing. Decide whether
each integration is: 1. A developer-owned application credential used by
all users, or 2. A user-specific account connection where each user
grants consent to their own Google/Notion/etc. account.

> **Phase 7 (2026-12-08):** see `docs/THIRD_PARTY_INTEGRATIONS.md`. The matrix (credential owner, flow, scopes,
> storage) is in its §1. Live results: Calendar connect URL correct (blocked only by test users); GitHub and Notion return a
> clean 503 (no OAuth apps yet); YouTube, Groq and Gemini work; the roadmap job succeeds. Fixed: `sentry-sdk` added and
> pinned `<3` (3.x would crash startup); smoke script schedule window. Open: test users, team-owned keys, and the
> optional GitHub/Notion apps. PKCE is n/a: codes are exchanged server-side by a confidential client.

Create an integration matrix:

  ----------------------------------------------------------------------------------
  Integration   Credential   OAuth/API   Required    Token       User
                owner        flow        scopes      storage     disconnect/revoke
  ------------- ------------ ----------- ----------- ----------- -------------------
  YouTube       To verify                                        

  Google        To verify                                        
  Docs/Drive                                                     

  Notion        To verify                                        

  Other         To verify                                        
  ----------------------------------------------------------------------------------

Checklist: - \[ \] Remove personal access tokens and test credentials
from source code and release configuration. - \[x\] Determine whether
each provider allows the intended multi-user use case. - \[ \] Use OAuth
authorization-code flow with PKCE where supported/appropriate for mobile
public clients. - \[x\] For server-side integrations, exchange codes and
store refresh/access tokens securely on the backend. - \[x\] Never embed
a client secret or long-lived private token in the APK. - \[x\] Request
least-privilege scopes. - \[x\] Handle expired/revoked tokens and
re-consent. - \[x\] Provide a disconnect/revoke action and delete stored
tokens when appropriate. - \[ \] Verify provider app publishing,
test-user, quota, and verification requirements. - \[ \] Explain to
users what account data the integration accesses.

A user's personal Google/Notion account connection is not the same thing
as giving that user a separate Supabase database. Keep account
authorization, tenant data isolation, and application ownership as
separate design decisions.

------------------------------------------------------------------------

## 7. API reliability and application behavior

For every network call: - \[ \] Set connection and response timeouts. -
\[ \] Show loading state only while the request is pending. - \[ \]
Ensure every loading state ends in success, empty, or error state. - \[
\] Catch and classify network, authentication, permission, validation,
server, and parsing errors. - \[ \] Provide retry only when retry is
safe. - \[ \] Avoid infinite retries and duplicate writes. - \[ \]
Handle offline/no-network state. - \[ \] Handle expired sessions and
refresh/re-authentication. - \[ \] Validate response schemas and
nullable fields. - \[ \] Log request IDs and safe diagnostic context,
never tokens or secrets. - \[ \] Confirm AI calls have realistic
timeout/latency behavior and user feedback.

Check specifically: - \[ \] "Couldn't connect to Kairon" error path. -
\[ \] Infinite loading on every affected screen. - \[ \] Profile route,
profile widget, profile query, and profile creation path. - \[ \]
Buttons that appear tappable but have no implemented action. - \[ \]
Empty states and first-time-user journeys. - \[ \] Back navigation and
deep-link return navigation. - \[ \] Pagination, image loading, file
uploads, and long-running AI requests.

A missing profile page or unimplemented button is an application feature
defect, not automatically a hosting issue.

------------------------------------------------------------------------

## 8. Test plan --- emulator first, then physical devices

Use a test matrix and record evidence. Do not mark a test as passed from
a successful app launch alone.

  ---------------------------------------------------------------------------------------
  Test                        Debug emulator Release        Physical       Result /
                                             emulator       device         evidence
  --------------------------- -------------- -------------- -------------- --------------
  Fresh install / first                                                    
  launch                                                                   

  Existing session restore                                                 

  Google Sign-In                                                           

  Sign out                                                                 

  Profile creation and                                                     
  viewing                                                                  

  Each main navigation                                                     
  destination                                                              

  Each basic                                                               
  create/read/update/delete                                                
  action                                                                   

  Each AI feature                                                          

  YouTube integration                                                      

  Google Docs/Drive                                                        
  integration                                                              

  Notion integration                                                       

  Offline / backend                                                        
  unavailable                                                              

  Slow network / timeout                                                   

  Expired/revoked OAuth token                                              

  App restart and session                                                  
  persistence                                                              

  Android back button / deep                                               
  links                                                                    

  Upload/download and                                                      
  permissions                                                              
  ---------------------------------------------------------------------------------------

### Phase 8 results (2026-12-08) — full detail in `docs/USER_JOURNEY_TEST_REPORT.md`

| Test | Release emulator → Render | Deployed API journey | Physical device |
|---|---|---|---|
| Fresh install / first launch | ✅ D1 | — | ⏳ |
| Existing session restore | ✅ D2 | ✅ refresh token | ⏳ |
| Google Sign-In | ✅ D6 (after K-07) | — | ⏳ |
| Sign out | ✅ D5 | — | ⏳ |
| Profile creation and viewing | ✅ | ✅ trigger-created | ⏳ |
| Each main navigation destination | ✅ D3 (5 tabs) | ✅ | ⏳ |
| Basic create/read/update/delete | ✅ onboarding, tasks | ✅ J2–J4, J9 | ⏳ |
| Each AI feature | ⚠️ voice and timetable fixed (K-10/K-11), deploy pending | ✅ roadmap, voice parse | ⏳ |
| YouTube integration | ✅ | ✅ | ⏳ |
| Google Docs/Drive | n/a (not in app) | — | — |
| Notion / GitHub | 503 "not configured" (team decision, T-items) | — | — |
| Offline / backend unavailable | ✅ sync status; idempotent replay | ✅ J4 replay | ⏳ airplane mode |
| Slow network / timeout | ✅ timetable now waits 4 min | — | ⏳ |
| Expired/revoked OAuth token | ✅ invalid JWT → 401 | ✅ | ⏳ |
| App restart and session persistence | ✅ D2 | — | ⏳ |
| Android back / deep links | partial (OAuth return) | — | ⏳ |
| Upload and permissions | ✅ timetable upload; mic permission | — | ⏳ real mic |
| Delete account | — | ✅ J9 (auth user removed) | ⏳ |

Open: K-05 quick add stub; voice draft only reachable from onboarding; the physical-device pass is Phase 9.

### Suggested order

1.  Verify each feature in debug emulator against local services.
2.  Verify the same features in release mode on emulator.
3.  Deploy the backend and configure production services.
4.  Verify release emulator against production services.
5.  Install the same release build on physical devices.
6.  Test on a different network (mobile data or another Wi-Fi).
7.  Run a fresh-install test and an upgrade test from the previous
    release.

This comparison helps isolate: - Debug vs release differences. - Local
vs production backend differences. - Emulator vs physical Android
differences. - Account/provider configuration differences.

### Useful Android commands

``` bash
adb devices
adb install -r path/to/app-release.apk

# Clear old logs, reproduce one issue, then inspect logs.
adb logcat -c
adb logcat -v time

# Filter examples (Windows CMD):
adb logcat -v time | findstr /i "flutter exception socket supabase google auth"
```

Capture the complete exception and stack trace, not only the final UI
message.

------------------------------------------------------------------------

## 9. Release engineering and GitHub Releases

-   [x] Choose and document the permanent Android `applicationId` (`com.kairon.kairon`, docs/RELEASE.md).
-   [x] Choose a permanent release signing keystore (created 2026-12-08, outside the repo).
-   [ ] Back it up in the team password manager (owner: team).
-   [x] Never commit the keystore or passwords (`key.properties`, `*.jks` gitignored).
-   [x] Keep the same signing identity for future APK updates (Gradle never falls back to debug).
-   [x] Increment `version` / build number in `pubspec.yaml` (0.2.0+3).
-   [x] Confirm app label, icon, splash screen, permissions, and package
    identity.
-   [x] Confirm release API URL and environment are correct (`env/prod.json`: production, Render HTTPS).
-   [x] Confirm no debug logging exposes sensitive information.
-   [x] Build APK (signed with the release key, verified):

``` bash
flutter clean
flutter pub get
flutter analyze
flutter test

flutter build apk --release \
  --dart-define=APP_ENV=production \
  --dart-define=API_BASE_URL=https://YOUR-REAL-SERVICE.example.com/api/v1
```

-   [ ] Install the exact output APK on test devices.
-   [x] Record SHA-256 checksum of the tested artifact (docs/RELEASE.md; physical-device run still pending).
-   [ ] Upload that exact artifact to GitHub Releases.
-   [ ] Provide release notes, version, known limitations, and minimum
    Android version.
-   [ ] If publishing on Google Play, build and test an AAB and
    configure Play App Signing.

Do not change signing keys between releases. A different signing
certificate can prevent an installed app from being updated.

------------------------------------------------------------------------

## 10. Security and privacy review

-   [ ] No private API keys, client secrets, service-role keys,
    passwords, or private OAuth tokens in Dart assets, APK, Git history,
    or logs.
-   [ ] Assume anything compiled into a mobile app can be extracted.
-   [ ] Use backend-held secrets for privileged operations.
-   [ ] Enforce authorization on the server/database, not only by hiding
    UI buttons.
-   [ ] Verify Supabase RLS and tenant/user isolation.
-   [ ] Validate and sanitize backend inputs.
-   [ ] Apply rate limits and abuse controls to costly AI endpoints.
-   [ ] Limit upload size/type and validate files.
-   [ ] Use HTTPS for production traffic.
-   [ ] Avoid logging personal information and tokens.
-   [ ] Define data retention, deletion, and account-disconnect
    behavior.
-   [ ] Review Android permissions and remove unnecessary ones.

------------------------------------------------------------------------

## 11. Issue register

Record every observed problem and its evidence. Do not label a suspected
cause as confirmed until tested.

  ----------------------------------------------------------------------------------------------------------
  ID      Issue          Reproduction   Debug      Release    Physical   Evidence / Root    Owner   Status
                         steps          emulator   emulator   device     logs       cause           
  ------- -------------- -------------- ---------- ---------- ---------- ---------- ------- ------- --------
  K-01    APK                                                                                       
          installation                                                                              
          failure                                                                                   

  K-02    "Couldn't                                                                                 
          connect to                                                                                
          Kairon"                                                                                   

  K-03    Infinite                                                                                  
          loading                                                                                   

  K-04    Some pages not                                                                            
          displayed                                                                                 

  K-05    No dedicated                                                                              
          profile page /                                                                            
          profile flow                                                                              

  K-06    Basic actions                                                                             
          fail                                                                                      

  K-07    Google Sign-In                                                                            
          fails on                                                                                  
          emulator and                                                                              
          phone                                                                                     

  K-08    YouTube                                                                                   
          integration                                                                               

  K-09    Google                                                                                    
          Docs/Drive                                                                                
          integration                                                                               

  K-10    Notion                                                                                    
          integration                                                                               
  ----------------------------------------------------------------------------------------------------------

### Root-cause categories

-   [ ] Wrong/missing API base URL.
-   [ ] Python service not deployed or unavailable.
-   [ ] Missing production environment variable.
-   [ ] Backend route or response-schema mismatch.
-   [ ] Authentication/session/callback configuration.
-   [ ] Android package ID or signing fingerprint mismatch.
-   [ ] Supabase RLS/database/storage policy.
-   [ ] Missing feature, route, or button implementation.
-   [ ] Release-only configuration or dependency issue.
-   [ ] Android permission, deep-link, or network security issue.
-   [ ] Third-party quota, scope, consent, or token problem.
-   [ ] Other (record evidence).

------------------------------------------------------------------------

## 12. Final production sign-off

### Architecture

-   [ ] All services and data flows are documented and verified.
-   [ ] It is clear which Python processes need hosting and which Dart
    code ships inside the APK.
-   [ ] No unnecessary second backend/service has been introduced.
-   [ ] All external integrations and credential owners are documented.

### Deployment

-   [ ] Python service deployed and health check passes.
-   [ ] Production environment variables configured.
-   [ ] Supabase production project, policies, and migrations verified.
-   [ ] Flutter production endpoint points to the real HTTPS service.
-   [ ] No local-only URLs remain in the production artifact.

### Authentication and integrations

-   [ ] Google Sign-In succeeds on emulator and physical Android.
-   [ ] OAuth callbacks and Android deep links return to the app.
-   [ ] User-specific integrations use the intended consent and token
    model.
-   [ ] No developer's personal token is shipped to clients.

### Product quality

-   [ ] Core user journeys pass.
-   [ ] No infinite loading on network failure.
-   [ ] Profile and all advertised pages/actions are implemented.
-   [ ] AI features pass against the deployed service.
-   [ ] Offline, slow-network, and expired-session behavior is
    acceptable.

### Release

-   [ ] Signed release APK/AAB built.
-   [ ] Exact release artifact tested on physical device(s).
-   [ ] Version and release notes updated.
-   [ ] Signing material backed up securely.
-   [ ] Release artifact checksum recorded.
-   [ ] Team approves publishing.

**Release decision:** `NOT READY` until all critical/high-severity
issues are resolved or explicitly accepted and documented.

------------------------------------------------------------------------

## 13. Recommended execution sequence

1.  **Repository audit:** map the real architecture, entry points,
    endpoints, integrations, and environment variables.
2.  **Issue reproduction:** test each reported problem in debug emulator
    and record evidence/logs.
3.  **Configuration cleanup:** centralize endpoints and separate
    development from production settings.
4.  **Backend deployment:** deploy the verified Python service(s) to
    Render and test every endpoint.
5.  **Data/auth setup:** verify Supabase policies and configure the
    actual Google OAuth implementation.
6.  **Integration setup:** replace personal test credentials with the
    intended user-consent or application-owned credential model.
7.  **Production build:** create a signed release build pointing to
    production services.
8.  **Release verification:** test release emulator, physical devices,
    fresh install, upgrade, and different networks.
9.  **Publish:** upload only the exact tested artifact.

> **Working rule:** Change one layer at a time, test it, and record the
> evidence. This prevents a backend, OAuth, database, and UI change from
> being mixed together and makes root-cause analysis much faster.
