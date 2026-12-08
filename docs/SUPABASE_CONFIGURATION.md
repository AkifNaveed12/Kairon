# Kairon — Supabase Configuration & Verification (Phase 5)

> Verified 2026-12-08 against the live project with read-only catalog queries and an isolation test against the
> deployed API (two throwaway users, deleted afterwards). Fixes S1, S3 and S4 were applied the same day (§8) and the
> isolation test was re-run afterwards: **22 / 22 passed**.

## 1. Project

| Item | Value |
|---|---|
| Project | `cnvghdlcwsqxcdmfgyep` (`https://cnvghdlcwsqxcdmfgyep.supabase.co`), region **ap-southeast-1** |
| Postgres | 17.12 |
| Used by | **Production** (Render `kairon-api`) **and** local development (same project, team decision 2026-12-08) |
| Users | 18 in `auth.users`, all email-confirmed, all with a `profiles` row |
| Auth providers | email (confirmation required, `mailer_autoconfirm=false`), google |
| Model | **Shared multi-user database**. Every user-owned row has `user_id → auth.users(id) on delete cascade`, and isolation is per row. There is no per-customer database or tenant. |

## 2. Who talks to the database

| Client | How | RLS applies? |
|---|---|---|
| Kairon API (Render / local) | `DATABASE_URL` → Supavisor transaction pooler :6543, role **`postgres`** (`rolbypassrls = true`) | **No.** Isolation is enforced in code (`app/shared/ownership.py`, `WHERE user_id = :current_user`) |
| Kairon API → Storage | service-role key, signed URLs (60 s) for bucket `user-uploads` | No (service role) |
| Flutter app | Supabase Auth (sign-in, refresh, sign-out) | n/a |
| Flutter app | Realtime on `public.notifications` with the user's JWT | **Yes**: policy "owner read" |
| Anyone holding the publishable key | PostgREST `/rest/v1/*`, Storage API | **Yes**: signed out, no table grants at all (401); signed in, RLS per row. Storage has no client policies |

## 3. Schema and migrations

- 38 tables in `public`, all created by `supabase/migrations/*` (26 files, through `20261208000016`).
- **Fixed 2026-12-08: migration-history drift.** Before the fix, `supabase_migrations.schema_migrations` records **19** versions (up to `20261205000009`). Migrations `20261205000010`–`20261205000014` and `20261207000015` are **applied in effect**, which I verified:
  - `personalization_*` and `daily_analytics_snapshots` tables exist
  - all 8 indexes from `…12` and `…14` exist
  - `oauth_consumed_states` (`…13`) exists
  - `jobs.pool`, `lease_expires_at`, `heartbeat_at` (`…14`) exist
  - `files_mime_check` includes xlsx and csv (`…15`)

  They were run outside the CLI (SQL editor), so their history rows are missing.
- Before the fix, `npx supabase db push` would have re-run them, and `…13` (`create table` without `if not exists`) would have failed the push.
- **Repair applied:** the 6 missing history rows, plus `…16`, were inserted into `supabase_migrations.schema_migrations`. This is the same effect as `supabase migration repair --status applied …`, and the schema itself was not changed. History now holds **26 rows**, which matches the 26 files.
- **Rule for the team:** apply schema changes only through `npx supabase db push` (or add the history row in the same transaction). Running SQL directly in the dashboard SQL editor is what caused this drift.

## 4. Row Level Security

- **RLS enabled on all 38 public tables** (none forced; not needed, because the API role bypasses RLS by design).
- **34 tables** have exactly one owner policy for role `authenticated`: `using ((select auth.uid()) = user_id)` (same `with check` for ALL policies). The `(select auth.uid())` form is the recommended, cached form.
  - Read-only for clients: `ai_interactions`, `jobs`, `notifications` (SELECT only).
  - `profiles`: SELECT + UPDATE on `id = auth.uid()`. INSERT comes only from the trigger.
- **4 tables have RLS and no policy** (deny-all for clients; backend-only): `integration_tokens`, `audit_logs`, `oauth_consumed_states`, `youtube_cache`. This is correct.
- **No policy grants anything to `anon`.**
- **Grants (hardened 2026-12-08, migration `20261208000016`):**
  - `anon` has **no** privileges on any public table or sequence. Signed-out REST calls now get 401 instead of an empty result.
  - `authenticated` lost `TRUNCATE`, which RLS cannot filter. It keeps SELECT/INSERT/UPDATE/DELETE, and RLS policies filter those per row. Realtime notifications need its SELECT, and the integration suites expect RLS (not a grant) to be what rejects cross-user writes.
  - Default privileges for role `postgres` in `public` were changed the same way, so future tables inherit these rules.

## 5. Functions, triggers, storage, realtime

| Item | State |
|---|---|
| `public.handle_new_user()` | `SECURITY DEFINER`, `search_path=""`, **not executable by `anon`/`authenticated`**. Trigger `on_auth_user_created` on `auth.users` creates the `profiles` row. |
| `public.set_updated_at()` | invoker, `search_path=""` |
| Views | none |
| Storage bucket `user-uploads` | **private**, `file_size_limit` **10 MB**, `allowed_mime_types` = pdf, png, jpeg, xlsx, csv (matches the API and `files_mime_check`; set by `…16`). **No storage policies**, so only the service role can read or write. |
| Realtime publication | `public.notifications` only |

## 6. Isolation test (2026-12-08, deployed API `https://kairon-api-9inz.onrender.com` + Supabase REST)

Two users, A and B, were created confirmed through the Admin API and signed in with password. A created a goal and uploaded a file; B then attacked both.
First run (before the fixes): **19 / 19 passed**. Re-run after migration `…16`: **22 / 22 passed**. The re-run added checks 20–22, and #13 changed from "0 rows" to **401**, because anon no longer has any grant.

| # | Check | Expected | Result |
|---|---|---|---|
| 1 | New user → `GET /profile` (trigger-created profile) | 200 | 200 ✅ |
| 2 | A `POST /goals` | 201 | 201 ✅ |
| 3 | B `GET /goals` list excludes A's goal | 200, absent | ✅ |
| 4 | B `GET /goals/{A}` | 404 | 404 ✅ |
| 5 | B `PATCH /goals/{A}` | 404 | 404 ✅ |
| 6 | B `DELETE /goals/{A}` | 404 | 404 ✅ |
| 7 | A's goal unchanged afterwards | 200, same title | ✅ |
| 8 | No token `GET /goals` | 401 | 401 ✅ |
| 9 | REST: A selects own goal | 1 row | 1 ✅ |
| 10 | REST: B selects A's goal | 0 rows | 0 ✅ |
| 11 | REST: B updates A's goal | 0 rows | 0 ✅ |
| 12 | REST: B inserts a goal with `user_id = A` | 403 | 403 ✅ |
| 13 | REST: anonymous selects goals | 0 rows / 401 | 0 ✅ |
| 14–17 | REST: B selects `integration_tokens`, `audit_logs`, `oauth_consumed_states`, `youtube_cache` | 0 rows | 0 ✅ |
| 18 | REST: B selects `profiles` | own row only | 1 (own) ✅ |
| 19 | Storage: B lists A's folder in `user-uploads` | empty / denied | empty ✅ |
| 20 | A uploads a PNG via `POST /files` (bucket limits in force) | 201 | 201 ✅ |
| 21 | B requests a signed URL for A's file | 404 | 404 ✅ |
| 22 | A downloads own file via signed URL, bytes identical | 200 | 200 ✅ |

**Cleanup verified:** the test users and their uploaded objects were deleted. No rows remain for their ids, no storage objects belong to deleted users, and the user count is back to 18.
Note: deleting a user cascades to the `files` rows but **not** to Storage objects. An account-deletion feature must remove `user-uploads/<user_id>/` explicitly.
Other modules: the live integration suites (`tests/integration`, `KAIRON_TEST_ENV=real`) contain isolation tests for goals, profile, resources, weekly targets and analytics, plus `test_rls_hides_other_users_rows`. They were **not re-run in this phase**, because they create users in the shared production database.

## 7. Journey checks

| Journey | Status |
|---|---|
| Registration → profile creation | ✅ verified (trigger, test #1) |
| Login (password) | ✅ verified (Admin-created users, and the team's email session in Phase 2) |
| Profile retrieval | ✅ `GET /profile` 200 |
| Database read/write | ✅ goals create/read through the API |
| Logout | ✅ app sign-out → Welcome (Phase 2) |
| Session persistence after app restart | ⏳ needs a signed-in session on the emulator (Phase 8) |
| Google sign-in | ❌ blocked by K-07 (GCP Android client), Phase 6 |
| Email confirmation / password-reset deep link `com.kairon.kairon://login-callback` | ⏳ **dashboard check needed**: Authentication → URL Configuration → Redirect URLs must contain it (not readable without a management token). The app has no set-new-password screen yet (K-06). |

## 8. Findings and recommendations

| # | Severity | Finding | Action | Status |
|---|---|---|---|---|
| S1 | Medium | Migration history missing 6 applied versions; `db push` would fail | History rows inserted (§3) | ✅ **fixed** 2026-12-08 |
| S2 | Info | Dev and production share one database | **Team decision (2026-12-08): keep one project, no second database.** Run integration suites only with throwaway users that are deleted afterwards | ✅ closed (decision) |
| S3 | Low | `anon`/`authenticated` had full default grants | Migration `20261208000016`: anon revoked, TRUNCATE revoked, defaults changed | ✅ **fixed** 2026-12-08, re-tested 22/22 |
| S4 | Low | Bucket had no size/MIME limit | Same migration: 10 MB + 5 MIME types | ✅ **fixed** 2026-12-08, upload re-tested |
| S5 | Info | Backups/PITR depend on the plan | **Supabase dashboard (team):** check Settings → Billing / Database → Backups. The free plan has daily backups only and no PITR | ⏳ needs team |
| S6 | Medium | Auth redirect allow-list unverified; email-confirmation and password-reset links can't open the app without it | **Supabase dashboard (team):** Authentication → URL Configuration → Redirect URLs: add `com.kairon.kairon://login-callback` | ⏳ needs team |
| S7 | Info | Storage objects are not removed when a user is deleted | Handle it in a future account-deletion endpoint | noted |
