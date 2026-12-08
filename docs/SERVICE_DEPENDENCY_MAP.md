# Kairon — Service Dependency Map (Phase 1)

> Verified 2026-12-08 from source. "Owner" = who runs or configures the service. Items marked TBD need a team answer.

## 1. Services

| Service | Runtime | Hosted where | Public URL? | Always-on? | Owner | Status |
|---|---|---|---|---|---|---|
| Flutter app | Dart/Flutter on Android | User's phone (APK) | n/a | n/a | Team | Builds; prod config missing |
| Kairon API | Python 3.12, FastAPI, uvicorn, Docker | **Render (planned)** | **Yes, HTTPS** | **Yes** | Team (Render "My Workspace") | Not deployed |
| Kairon worker | Same image, `python -m app.workers.runner --pool all` | Render background worker (optional) | No | Yes, if used | Team | Not deployed; optional for v1 |
| Supabase | Managed (Auth, Postgres, Realtime, Storage) | Supabase Cloud, project ref `cnvghdlcwsqxcdmfgyep` | Yes (already) | Managed | TBD (who owns the Supabase project?) | Live; migrations/RLS to verify in Phase 5 |
| Google Identity (sign-in) | Google Cloud OAuth clients | Google Cloud project (teammate) | n/a | Managed | Teammate | Failing; Phase 6 |
| Groq | Hosted LLM/STT API | Groq | n/a | Managed | Team key | Key present locally |
| Gemini | Hosted LLM/vision API | Google AI | n/a | Managed | Team key | Key present locally |
| YouTube Data API v3 | Hosted API, app-owned key | Google Cloud | n/a | Managed | TBD | Key present locally |
| Google Calendar | Per-user OAuth (server-side code exchange) | Google Cloud (Web OAuth client) | Callback on API | Managed | Teammate's GCP | Configured locally with a localhost redirect only |
| GitHub | Per-user OAuth App | GitHub | Callback on API | Managed | TBD | Not configured (503) |
| Notion | Public integration (OAuth) | Notion | Callback on API | Managed | TBD | Not configured (503) |
| n8n | Scheduler calling `/internal/*` | TBD (optional) | No | If used | TBD | Workflows exported only |
| Sentry | Error tracking (optional) | Sentry | n/a | Managed | TBD | DSN set locally for the backend |

## 2. Feature → path matrix

| Feature (screen) | Dart entry | Transport | API route (prefix `/api/v1`) | Data / external |
|---|---|---|---|---|
| Launch / session restore | `main.dart`, `SplashScreen` | Supabase SDK + REST | `GET /profile` | Supabase Auth, `profiles` |
| Email sign-in/up/reset | `SupabaseAuthRepository` | Supabase SDK | — | Supabase Auth, deep link `com.kairon.kairon://login-callback` |
| Google sign-in | `SupabaseAuthRepository.signInWithGoogle` | `google_sign_in` → Supabase SDK | — | Google Identity → Supabase `signInWithIdToken` |
| Delete account | same | REST | `DELETE /account` | Supabase admin (service key) |
| Profile / preferences | `profile_repository.dart` | REST | `GET/PATCH /profile`, `GET /account/export` | `profiles` |
| Onboarding → generate plan | `onboarding_controller.dart` | REST | onboarding router → job `schedule.generate` (in-process) | Postgres |
| Timetable import (image/xlsx) | `timetable_import_sheet.dart` | REST multipart | timetable_import router → job `timetable.extract` | Storage + **Gemini** vision |
| Voice draft | `voice_repository.dart` | REST multipart | ai router | **Groq** Whisper + LLM |
| AI roadmap | goals/roadmap screens | REST | ai router → job `roadmap.extract` | **Gemini** |
| Goals, steps, targets, tasks, focus, plan | `features/*/data/*_repository.dart` | REST (+ offline queue) | goals, roadmaps, weekly_targets, tasks, focus_sessions, scheduling, rescheduling | Postgres |
| Resources (+ YouTube search) | resources screens | REST | resources, integrations/youtube | **YouTube API key** |
| Google Calendar | `google_calendar_sheet.dart` | REST + external browser | `/integrations/google-calendar/*` (+ `/callback`) | Google OAuth Web client |
| GitHub / Notion | `github_sheet.dart`, `notion_sheet.dart` | REST + external browser | `/integrations/{github,notion}/*` (+ `/callback`) | OAuth apps |
| Notifications feed | `notifications_repository.dart` | **Supabase Realtime** + REST | notifications router | `notifications` (RLS owner read) |
| Analytics, personalization | sheets | REST | analytics, personalization | Postgres |

## 3. Deployment answer (one line each)

- **Deploy now:** the Kairon API as one Render web service (Docker), always-on plan.
- **Deploy later (optional):** a worker, or n8n hitting `/internal/*`, once periodic syncs and notifications are needed.
- **Do not deploy:** Dart (it ships in the APK), `backend/scripts/*` (smoke/load checks run from a dev machine), Supabase (already hosted).
