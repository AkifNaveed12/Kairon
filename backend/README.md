# Kairon backend

FastAPI modular monolith (planning.md §9–§10). Requires `uv`; secrets live in `backend/.env` (see `.env.example`).

```sh
uv sync                                                    # install (uses uv-managed 64-bit Python 3.12)
uv run uvicorn app.main:app --reload --host 0.0.0.0        # API on :8000; Android emulator reaches it at 10.0.2.2
uv run python -m app.workers.runner --pool all             # background worker (or `--pool ai`, `--pool sync`, etc.)
uv run ruff check . && uv run ruff format --check . && uv run mypy app && uv run pytest   # quality gate
KAIRON_TEST_ENV=real uv run pytest tests/integration       # against the dev Supabase project (creates + deletes test users)
uv run python scripts/smoke_check.py --base-url http://127.0.0.1:8000  # Phase 29 deployment smoke check
npx supabase db push                                       # apply supabase/migrations to the linked project
```
