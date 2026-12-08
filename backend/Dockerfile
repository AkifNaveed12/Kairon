# One image, two processes (B12): API (`uvicorn app.main:app ...`) and worker (`python -m app.workers.runner`).
FROM python:3.12-slim

COPY --from=ghcr.io/astral-sh/uv:0.11 /uv /usr/local/bin/uv
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PYTHON_DOWNLOADS=never UV_PYTHON_PREFERENCE=only-system \
    PATH="/app/.venv/bin:$PATH" PYTHONUNBUFFERED=1

WORKDIR /app
COPY pyproject.toml uv.lock .python-version ./
RUN uv sync --frozen --no-dev --no-install-project
COPY app ./app

RUN useradd --system --uid 10001 kairon
USER kairon
EXPOSE 8000
# Hosts like Render inject $PORT; locally it defaults to 8000. `exec` keeps uvicorn as PID 1 so SIGTERM stops it cleanly.
# --forwarded-allow-ips: trust X-Forwarded-Proto/For from the platform's load balancer (the container is not
# reachable directly), so redirects and logs see the real https scheme.
CMD ["sh", "-c", "exec uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --proxy-headers --forwarded-allow-ips='*'"]
