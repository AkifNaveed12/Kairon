# Kairon backend

FastAPI modular monolith (planning.md §9–§10). Requires `uv`; secrets live in `backend/.env` (see `.env.example`).

```sh
uv sync                                                    # install (uses uv-managed 64-bit Python 3.12)
uv run uvicorn app.main:app --reload --host 0.0.0.0        # API on :8000; Android emulator reaches it at 10.0.2.2
uv run ruff check . && uv run ruff format --check . && uv run mypy app && uv run pytest   # quality gate
KAIRON_TEST_ENV=real uv run pytest tests/integration       # against the dev Supabase project (creates + deletes test users)
npx supabase db push                                       # apply supabase/migrations to the linked project
```
