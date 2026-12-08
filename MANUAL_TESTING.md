# Kairon — Manual Testing Guide (APK, founding-user routine)

**Version under test:** `v0.1.1` APK · **Written:** 2026-12-07 · **Tester:** founding user on a real Android phone

This guide walks through every screen using one real week:

| Routine item | Value |
|---|---|
| University | Mon–Fri 08:30–16:30 (classes from `Timetable/classtimetable.jpeg`) |
| Gym | Mon–Fri 17:00–18:30 |
| Study goal | FastAPI backend — **10 h / week**, **2 h / day**, evenings |
| Family time | Every day 21:00–22:00 |
| Sleep | In bed by 23:00, **00:00 at the latest** |
| Wake | 07:00 on 08:30-class days (Mon, Thu) · 08:30 on late-class days (Tue, Wed, Fri, weekend) |
| Missed session | Must come back **inside the same week**, never inside sleep |

Tick each box as you go. If a step fails, note the step number, a screenshot, and the time. The API log shows the `request_id` for that time.

---

## 0. One-time setup on the PC

### 0.1 Backend keys
`backend/.env` must contain (values from your dashboards, never commit this file):

```
DATABASE_URL=...            SUPABASE_URL=...            SUPABASE_JWT_AUDIENCE=authenticated
GROQ_API_KEY=...            # voice (Whisper) + text/JSON + Excel/CSV timetable reading
GEMINI_API_KEY=...          # timetable images/PDFs (vision)
YOUTUBE_API_KEY=...         # optional: Resources → Find on YouTube
APP_ENV=development
```

### 0.2 Start the API and the background worker (two terminals)

```powershell
cd backend
uv sync
uv run uvicorn app.main:app --host 0.0.0.0 --port 8000      # 0.0.0.0 so the phone can reach it
```

```powershell
cd backend
uv run python -m app.workers.runner --pool all              # REQUIRED: timetable + roadmap extraction run here
```

Check from the phone's browser (same Wi-Fi): `http://192.168.0.103:8000/health` → `{"status":"ok"}`.
If it doesn't load, allow the port once (PowerShell **as Administrator**):

```powershell
netsh advfirewall firewall add rule name="Kairon API 8000" dir=in action=allow protocol=TCP localport=8000
```

> The APK talks to `http://192.168.0.103:8000`. If your PC's Wi-Fi IP changes (`ipconfig` → IPv4), put the new IP in
> **both** `mobile/env/phone.json` (`API_BASE_URL`) and the dev-only network configs
> `mobile/android/app/src/{debug,profile}/res/xml/network_security_config.xml`, then rebuild (§0.3).
> Release builds are HTTPS-only and refuse `APP_ENV=development`, so local-API testing uses a **profile** (or debug) build.

### 0.3 Build the APK

```powershell
cd mobile
flutter pub get
# env/phone.json = copy of env/dev.json with API_BASE_URL=http://192.168.0.103:8000/api/v1 (git-ignored)
# Profile = release-speed build that may still use plain HTTP to the local API (release builds cannot).
flutter build apk --profile --dart-define-from-file=env/phone.json
# output: mobile/build/app/outputs/flutter-apk/app-profile.apk
# Production (hosted HTTPS API): copy env/production.example.json to env/prod.json, fill it, then
# flutter build apk --release --dart-define-from-file=env/prod.json
```

Emulator instead of a phone: `flutter build apk --profile --dart-define-from-file=env/dev.json` (uses `10.0.2.2`).
Smaller per-CPU files: add `--split-per-abi`.

### 0.4 Install
- **USB:** `adb install -r mobile/build/app/outputs/flutter-apk/app-profile.apk` (or `app-release.apk` for a production build)
- **Or** on the **phone**, open GitHub → Releases → `v0.1.1` → download `Kairon-v0.1.1.apk` → open it → allow "Install unknown apps". (An `.apk` is an Android app: Windows cannot open it.)

---

## 1. Sign in

| # | Step | Expected | ✓ |
|---|---|---|---|
| 1.1 | Open Kairon → Welcome → **Continue with email** → enter your email + password | Lands on Today (existing account) or onboarding (new account) | ☐ |
| 1.2 | Wrong password once | Clear error, no crash, can retry | ☐ |
| 1.3 | Close the app fully, reopen | Still signed in (session restored), no Welcome screen | ☐ |
| 1.4 | No account yet? **Create account** with email | Confirmation/sign-in works, onboarding starts | ☐ |

> **Google sign-in** in a release APK needs the release SHA-1 registered in Google Cloud + Supabase (planning §44). Until then use email.

## 2. Clean up old commitments (important)

Your account has old manual entries with AM/PM mistakes (for example "Further classes" Tue 11:00 → 04:30 = 17½ h). They block the whole day, so **no study sessions get planned** and every import shows "Overlaps existing …".

| # | Step | Expected | ✓ |
|---|---|---|---|
| 2.1 | Settings → Fixed schedule (or onboarding "Let's start with your schedule" → edit) | List of commitments | ☐ |
| 2.2 | Remove `App`, `Further classes`, `wednesday`, `thurday classes se + mvc`, `os+sda`, `Operating system`, `coal` entries | Each disappears | ☐ |
| 2.3 | Try to add a repeating commitment 11:00 → 04:30 (AM) | **Rejected:** "A repeating commitment can last at most 16 hours. Check AM/PM on the end time." | ☐ |

## 3. Timetable upload (AI)

How it works:
- **Image/PDF** goes to the Gemini vision model (`gemini-3.5-flash`, falling back to `gemini-flash-latest`, then `gemini-flash-lite-latest`). It takes about 30–100 s and runs in the worker.
- **Excel (.xlsx) / CSV** has its cells read exactly and structured by Groq `gpt-oss-120b`. It takes about 6 s and is the most accurate.
- Nothing is saved until you confirm the review.

| # | Step | Expected | ✓ |
|---|---|---|---|
| 3.1 | Fixed schedule → **Import timetable** → **Choose file** → `classtimetable.jpeg` | "Reading your timetable…" then review sheet | ☐ |
| 3.2 | Check the review against the real timetable | 12 classes: Mon MAD Lab 08:30–11:30, OS Lab 13:30–16:30 · Tue Web Tech 11:00–12:30/13:00, Web Lab 13:30–16:30 · Wed Calculus 09:30–11:00, MAD 11:00–12:30/13:00 · Thu SDA 08:30–10:00, Calculus 10:00–11:30, COAL Lab 13:30–16:30 · Fri OS 09:30–11:30, SDA 11:30–13:00 (+COAL) | ☐ |
| 3.3 | Note any wrong time | Images can be off by one 30-min slot. That's why review exists; fix or untick it | ☐ |
| 3.4 | **Discard**, then repeat with an Excel version of the timetable (`.xlsx`) | Review in about 10 s, all 12 classes with exact times and rooms | ☐ |
| 3.5 | Upload a random non-timetable photo | Friendly "no classes found" / error, nothing saved | ☐ |
| 3.6 | **Discard** (we use one University block in §4 so campus gaps stay free) | Review closes, nothing added | ☐ |

> To keep the individual classes instead, confirm them here and skip 4.1 (commitments can't overlap each other). Be aware that the planner may then use free periods between classes.

## 4. Your routine

| # | Step | Expected | ✓ |
|---|---|---|---|
| 4.1 | **Add manually** → "University", repeat Mon–Fri, 08:30–16:30 | Added | ☐ |
| 4.2 | Add "Gym", Mon–Fri, 17:00–18:30 | Added | ☐ |
| 4.3 | Add "Family time", every day, 21:00–22:00 | Added | ☐ |
| 4.4 | Add "Sleep in", Tue/Wed/Fri/Sat/Sun, 07:00–08:30 (keeps late-class mornings free) | Added | ☐ |
| 4.5 | Settings → **Planning preferences** → Normal, daily target **120** min, session **120m**, break **10m**, Stop work **23:00**, Sleep **00:00**, Wake **07:00** → Save | Saved; Settings shows "Normal (2h/day) · 120m · Sleep 00:00–07:00" | ☐ |

## 5. Goal, weekly target and study task

| # | Step | Expected | ✓ |
|---|---|---|---|
| 5.1 | Goals → open **FastAPI** (or New goal "FastAPI backend") | Goal detail | ☐ |
| 5.2 | **Set target** → Minutes → `600` → Set target | "This week: 0 of 600 min" | ☐ |
| 5.3 | Add a task "FastAPI backend study", estimate **600 min**, preferred time **Evening**, deadline Sunday 23:00 | Task created, plan rebuilds automatically | ☐ |
| 5.4 | **Plan** tab → this week | One 2-h study block per day, in free evening time (e.g. 18:30–20:30 on weekdays, mornings at the weekend). **Never** inside 08:30–16:30, 17:00–18:30, 21:00–22:00, or after 23:00 | ☐ |
| 5.5 | Count the week | About 600 min total, at most 120 min on any day | ☐ |

## 6. Self-adapting: miss a session

| # | Step | Expected | ✓ |
|---|---|---|---|
| 6.1 | Plan → tap today's (or the next) study block → **Mark missed** | Block shows Missed | ☐ |
| 6.2 | Look at the rest of the week | The missed 2 h come back **this week** in free slots, before 23:00. Nothing moves into sleep or family time, and no day goes over its budget (where possible) | ☐ |
| 6.3 | Bell (notifications) | A "plan changed" notice explains the move | ☐ |
| 6.4 | Mark a block missed on **Sunday** | It may not fit any more this week; the app says so rather than pushing into sleep | ☐ |
| 6.5 | Tap a block → **Reschedule window** → pick another evening | Block moves, no overlap with commitments | ☐ |

## 7. Focus session

| # | Step | Expected | ✓ |
|---|---|---|---|
| 7.1 | Today → study block → task → **Start focus mode** | Timer runs | ☐ |
| 7.2 | Pause → Resume → Finish (after a few minutes) | Summary shows minutes; goal "This week" progress goes up | ☐ |
| 7.3 | Lock the phone for 1 min during focus, unlock | Timer is still correct (wall-clock based) | ☐ |

## 8. Voice (Groq Whisper `whisper-large-v3-turbo` + `gpt-oss-120b`)

| # | Step | Expected | ✓ |
|---|---|---|---|
| 8.1 | Goals → FastAPI → roadmap → **Voice draft** → **Start speaking** (allow microphone) | "Listening… 00:0x / 02:00" | ☐ |
| 8.2 | Say: *"I will give 3 hours daily and cover all backend in FastAPI this month"* → **Done speaking** | About 3–6 s, then a draft (title + description) you can edit | ☐ |
| 8.3 | Edit the title → **Use this draft** | Text lands in the roadmap description | ☐ |
| 8.4 | Voice draft → **Type instead** → type the same sentence → Structure draft → close with ✕ | Draft appears; closing does **not** crash (fixed in this QA pass) | ☐ |
| 8.5 | Deny microphone permission | "Microphone permission denied" → **Type draft instead** works | ☐ |
| 8.6 | Speak Urdu/English mix | Transcribed; draft is in English | ☐ |

## 9. Other screens

| # | Screen | Check | ✓ |
|---|---|---|---|
| 9.1 | Today | Next session, progress, empty states make sense | ☐ |
| 9.2 | Plan → week / upcoming | Blocks match §5.4, swipe weeks | ☐ |
| 9.3 | Goals → step detail → Add task / Skip step / Reschedule all | Works, plan updates | ☐ |
| 9.4 | Resources → Add link / Find on YouTube | Link saved; YouTube search needs `YOUTUBE_API_KEY` | ☐ |
| 9.5 | Settings → Progress & analytics (7 / 30 days) | Planned vs completed, adherence, recent days (first load can take several seconds) | ☐ |
| 9.6 | Settings → Adaptive personalization | Shows "needs more data" until enough sessions | ☐ |
| 9.7 | Settings → Notifications preferences | Toggles save; quiet hours respected | ☐ |
| 9.8 | Settings → Google Calendar / GitHub / Notion | Shows Not connected; connect needs OAuth apps (see HANDOFF §8) | ☐ |
| 9.9 | Airplane mode → open Today / Plan | Cached data shown, offline banner; actions sync after reconnect | ☐ |
| 9.10 | System font size to largest | Text wraps, nothing cut off | ☐ |
| 9.11 | Settings → Sign out → sign in again | Data is all still there | ☐ |

## 10. Limits and load (PC, optional)

```powershell
cd backend
uv run python scripts/load_check.py --rps 100 --seconds 10      # /health and /ready under 100 req/s
```

Expected: `/health` all 200; `/ready` all 200 (it hits the DB at most once every 5 s). One user sending more than **120 reads / 60 writes per minute** gets `429` with `Retry-After`, and the server stays up.

---

## Known limits in v0.1.1
- The backend runs on your PC, so the phone must be on the same Wi-Fi. A hosted HTTPS API comes with the production release (planning §44).
- Wake time is one value for all days; late-class mornings are covered by the "Sleep in" commitment (§4.4).
- Image timetables can be one slot off. Prefer Excel/CSV, and always check the review.
- Free AI tiers: Gemini may answer "high demand" (the app retries other models); Groq has about 1000 requests/day.
- Google sign-in, Google Calendar, GitHub and Notion need OAuth setup (HANDOFF §8).
