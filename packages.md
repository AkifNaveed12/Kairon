# Kairon: Packages and Why They Are Used

Source of truth:

- Mobile: `mobile/pubspec.yaml`
- Backend: `backend/pyproject.toml`
- Website: `website/package.json`

Versions are the minimum versions those files declare.

---

## 1. Mobile app: Flutter 3.44 / Dart 3.12 (`mobile/`)

### Runtime dependencies

| Package | Version | Why it is used |
|---|---|---|
| `flutter` (SDK) | 3.44 | UI framework. One Dart codebase, drawn pixel-exact to the design system; native ARM code in release builds. |
| `flutter_riverpod` | ^3.5.0 | State management and dependency injection. Data sources are providers (`weekPlanProvider`, `tasksProvider`…). Screens watch them; invalidating a provider refreshes every screen that uses it. Tests swap in fakes with `overrideWithValue`. |
| `go_router` | ^18.1.5 | Navigation by routes (`/plan/timetable`, `/goals/:goalId`). `StatefulShellRoute` gives the 5 tabs, each with its own history. Redirects for signed-out users and unfinished onboarding. |
| `dio` | ^5.11.1 | HTTP client for the FastAPI backend. Interceptors add the bearer token, refresh the token on 401, and send `If-Match` (version check) and `Idempotency-Key` (no duplicate writes). |
| `supabase_flutter` | ^2.18.3 | Supabase **Auth** (Google and email sign-in, sessions) and the **Realtime** notification feed. All other data goes through FastAPI. |
| `google_sign_in` | ^7.2.0 | Native Google account picker; its ID token is exchanged with Supabase Auth. |
| `flutter_secure_storage` | ^11.2.0 | Keeps session tokens encrypted (Android Keystore). |
| `sqflite` | ^2.4.6 | Local SQLite database for the offline cache and the outbox of changes made offline. |
| `shared_preferences` | ^2.5.6 | Small key-value settings, plus a fallback offline store. |
| `record` | ^7.2.0 | Microphone recording for voice capture. The audio is sent to Groq Whisper for speech-to-text. |
| `file_picker` | ^13.4.1 | Picks a timetable photo, PDF, Excel or CSV, and files for resource import. |
| `flutter_local_notifications` | ^21.0.0 | Session reminders scheduled on the device. The project uses no Firebase and no remote push. |
| `timezone` | ^0.11.2 | Timezone database so local reminders fire at the right local time. |
| `flutter_timezone` | ^5.1.1 | Reads the phone's IANA timezone (e.g. `Asia/Karachi`) and sends it to the API for repeating events and free time. |
| `url_launcher` | ^6.3.3 | Opens external links: OAuth in the browser, YouTube, privacy and terms pages. |
| `intl` | ^0.20.2 | Date and time formatting ("Sat, Dec 12", "15:20"). |
| `material_symbols_icons` | ^4.2960.0 | The single icon family (Material Symbols, weight 400) that the design system requires. |
| `flutter_svg` | ^2.5.1 | Draws the Kairon logo and emblem from SVG. |
| `freezed_annotation`, `json_annotation` | ^3.1.0, ^4.12.0 | Annotations for code generation. **Declared but not used in `lib/`**: models parse JSON by hand. |

### Dev dependencies

| Package | Version | Why it is used |
|---|---|---|
| `flutter_test` (SDK) | — | Unit and widget tests (96 tests). |
| `mocktail` | ^1.0.5 | Fake objects for tests. |
| `flutter_lints` | ^6.0.0 | Lint rules checked by `flutter analyze`. |
| `flutter_launcher_icons` | 0.14.4 | Generates the app icon in every size. |
| `build_runner`, `freezed`, `json_serializable` | ^2.15.1, ^3.2.5, ^6.15.2 | Code generators. **Declared but not used** (no generated models in `lib/`). |

---

## 2. Backend API: Python 3.12 + FastAPI (`backend/`)

### Runtime dependencies

| Package | Version | Why it is used |
|---|---|---|
| `fastapi` | >=0.115 | Async web framework: routing, dependency injection (current user, database session, rate limits), automatic request and response validation. |
| `uvicorn[standard]` | >=0.32 | ASGI server that runs FastAPI in the Docker container on Render (`$PORT`). |
| `pydantic-settings` | >=2.6 | Loads environment variables (`DATABASE_URL`, `GEMINI_API_KEY`…) into one typed settings object. Rejects unsafe production settings. |
| `sqlalchemy[asyncio]` | >=2.0.36 | Async ORM. Python classes (`Task`, `ScheduleBlock`…) mirror the SQL migrations. |
| `asyncpg` | >=0.30 | Fast async PostgreSQL driver. Connects through the Supabase connection pooler (port 6543). |
| `pyjwt[crypto]` | >=2.10 | Verifies Supabase access tokens against Supabase's published public keys (expiry, audience, issuer). `user_id` comes from the token, never from the client. The `[crypto]` extra brings `cryptography`, whose **Fernet** encryption protects stored OAuth tokens. |
| `httpx` | >=0.28 | Async HTTP client for Gemini, Groq, Google Calendar, GitHub, Notion, YouTube and Supabase Storage. Each sits behind a port interface so tests can fake it. |
| `python-multipart` | >=0.0.34 | Accepts file uploads: timetables, avatars, voice audio, resource files. |
| `openpyxl` | >=3.1 | Reads Excel timetables cell by cell (exact, faster than vision AI). |
| `python-dateutil` | >=4.0.0 | Date parsing and arithmetic. |
| `tzdata` | >=2026.6 | IANA timezone data for `zoneinfo`. Times are stored in UTC; each user's timezone is on their profile. |
| `sentry-sdk` | >=2.20,<3 | Error reporting in production. |

### Dev dependencies

| Package | Version | Why it is used |
|---|---|---|
| `pytest` | >=8.3 | Test runner (252 unit, security, contract and end-to-end tests, plus live integration suites). |
| `pytest-asyncio` | >=0.24 | Runs the async tests. |
| `ruff` | >=0.8 | Lint and format checks. |
| `mypy` | >=1.13 | Static type checking. |
| `types-openpyxl`, `types-python-dateutil` | — | Type hints so mypy can check those libraries. |

Tooling: **uv** manages the Python environment and the lockfile. Python's built-in `zoneinfo` handles timezones.

---

## 3. Marketing website: Next.js (`website/`)

### Runtime dependencies

| Package | Version | Why it is used |
|---|---|---|
| `next` | 16.5.1 | Framework (App Router), built as a **static export** (`output: "export"`): plain HTML/CSS/JS, fast and easy for search engines, hosted on Vercel. |
| `react`, `react-dom` | 19.3.1 | UI components. |
| `gsap` | ^3.15.1 | Scroll-driven animation (ScrollTrigger), e.g. the "loop" band. |
| `@gsap/react` | ^2.1.2 | `useGSAP` hook: GSAP animations cleaned up correctly inside React. |
| `framer-motion` | ^15.0.2 | Component animation: screenshot swaps, the phone straightening in the hero, the progress rail. |
| `lenis` | ^1.3.30 | Smooth scrolling, driven by the GSAP clock so it stays in sync with ScrollTrigger. |

### Dev dependencies

| Package | Version | Why it is used |
|---|---|---|
| `typescript` | ^5 | Strict typing for the site code. |
| `@types/node`, `@types/react`, `@types/react-dom` | ^20, ^19, ^19 | Type definitions. |
| `eslint`, `eslint-config-next` | ^10, 16.5.1 | Lint rules for Next.js. |
| `sharp` | ^0.35.6 | Converts the app screenshots to WebP. |

React Bits components (SplitText, ScrollReveal, Magnet) are **copied into** `src/components/reactbits/`. They are not installed as a package.

---

## 4. Services (not packages, but part of the stack)

| Service | Why it is used |
|---|---|
| **Supabase** (PostgreSQL, Auth, Storage, Realtime) | Source of truth for all data. Row Level Security on every table, Google and email sign-in, private `user-uploads` bucket with signed URLs, live notification feed. |
| **Render** | Hosts the FastAPI Docker container in Singapore (same region as Supabase). Auto-deploys from `main`. |
| **Vercel** | Hosts the static website (https://getkairon.vercel.app). Auto-deploys from `main`. |
| **Gemini API** | Vision and structured extraction: timetable photos and PDFs, AI roadmaps. |
| **Groq API** | Fast LLM for voice and text parsing, and Whisper speech-to-text. |
| **Google Calendar, GitHub, Notion, YouTube APIs** | Optional integrations: read-only events, repo activity, page import, video search. |
| **GitHub Actions** | CI: ruff, mypy, pytest, `flutter analyze`, `flutter test` (Flutter pinned to 3.44.1). |
| **GitHub Releases** | Distributes the signed Android APK. |
| **n8n** | Only triggers jobs (calendar sync, GitHub sync, weekly review). No business logic. |
