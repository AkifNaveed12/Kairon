# Prompt for the next session — Phases 7 → 12

Paste everything below the line into Claude Code, opened in the repo root (`D:\Kairon` or your clone).

---

Continue Kairon backend development from **Phase 7 through Phase 12**, phase by phase, as described in
`Kairon_Documentation/Developement_Documentation/planning.md` §22–§27:

- Phase 7: tasks, checklist, focus sessions, progress (`feature/tasks-focus`)
- Phase 8: Scheduler V1, onboarding submit, generation job (`feature/scheduler-v1`)
- Phase 9: dynamic rescheduling and change explanations (`feature/dynamic-rescheduling`)
- Phase 10: minimum viable day and planning preferences (`feature/planning-preferences`)
- Phase 11: offline cache and sync queue (`feature/offline-sync`)
- Phase 12: voice input (`feature/voice-input`)

**Read first, before coding:** `HANDOFF.md` (status line at §6), `context.md` (latest entries: Phases 2–6),
`PROGRESS.md`, `planning.md` §8 (client shortcuts to replace), §12–§14 (conventions, security, git) and the phase's
docs listed in each phase. `DESIGN.md` for any UI.

**State you inherit:** Phases 1–6 are merged into `test`, `dev` and `main` and live on the dev Supabase project
(migrations `supabase/migrations/20261204000000…0005`). Backend: FastAPI modular monolith in `backend/app/modules/*`,
SQL migrations are the only schema source (SQLAlchemy models mirror them), async SQLAlchemy + asyncpg through the
transaction pooler. Mobile: Flutter + Riverpod in `mobile/lib/features/*`. 78 backend tests and 17 Flutter tests pass.

**Conventions to keep (copy what Phases 3–6 do):**
- Every table: `user_id → auth.users on delete cascade`, RLS `"owner all"` with `(select auth.uid()) = user_id`,
  `set_updated_at` trigger, a `version` column where clients edit concurrently.
- Errors use the envelope `{"error":{code,message,request_id,fields?}}`; non-owned ids → 404; duplicates → 409;
  stale `version` → 409 `VERSION_CONFLICT`; lists use `{items, pagination}`.
- Module layout: `domain.py` (pure logic, unit-tested) · `models.py` · `schemas.py` (`extra="forbid"`) · `service.py` ·
  `router.py` (rate-limited `reads`/`writes`), registered in `app/api/v1/router.py`.
- Add every new user table to `_EXPORTED` in `app/modules/profile/service.py` (account export).
- Time: only through `app/shared/time.py`; weeks start Monday in the profile timezone.
- Weekly targets (`app/modules/weekly_targets/service.py::_completed`) return 0 for `minutes`/`sessions` —
  **Phase 7 must compute them from progress records** and remove that `shortcut:`.
- Client: repositories with `_guard` → `ApiException`; replace fixtures marked `shortcut:` (run `/ponytail-debt`);
  tests override repositories with fakes in `mobile/test/support/`.

**Per phase, in order:**
1. Branch `feature/<name>` from `test`.
2. Migration → apply it → module → unit tests → live integration tests (+ RLS test) → Flutter wiring → widget tests.
3. Quality gate from the phase section (all listed cases, plus IDOR and pagination).
4. Gates: `uv run ruff check`, `ruff format --check`, `mypy app`, `KAIRON_TEST_ENV=real uv run pytest -q tests`,
   `flutter analyze`, `flutter test`. Verify on the emulator: start the API
   (`cd backend && uv run uvicorn app.main:app --host 0.0.0.0 --port 8000`), then
   `cd mobile && flutter run -d emulator-5554 --dart-define-from-file=env/dev.json`.
5. Docs before merging: `context.md` entry (Changed / Issue / Resolution / Affected), `PROGRESS.md` row,
   implemented-section in `API_SPECIFICATION.md` and `database_schema.md` (like §45.1/§14.1), planning §8 shortcuts
   removed, `HANDOFF.md` §6 status, and `Kairon_Documentation/Versions_Documentation/v0.<phase>.0-<name>.md` + its
   README row.
6. Push the branch, merge `--no-ff` into `test`, push. At the end merge `test` → `dev` → `main`.

**Rules:**
- Never read, print or commit `backend/.env` or `mobile/env/dev.json` (both git-ignored). Ask me if a key is missing.
- Small conventional commits, **no Co-Authored-By or any AI attribution**.
- Don't reformat files you didn't change (format only touched files; check `git diff --stat`).
- Use `/ponytail` for minimal complete code and `/impeccable` for any UI (Wave 2 sheets follow DESIGN.md §9.10).
- LLM work (Phase 12 voice parsing): server-side only, strict JSON schema validation, timeouts and fallback,
  treat transcripts as untrusted input.

**Applying migrations:** if the Supabase CLI is linked, `npx supabase db push`; otherwise apply the new SQL file with
`psql "$DATABASE_URL"` / asyncpg and record it in `supabase_migrations.schema_migrations` (version = file timestamp).

When done, report per phase what shipped, test counts, what was verified on the emulator, and any remaining
shortcuts or manual steps.
