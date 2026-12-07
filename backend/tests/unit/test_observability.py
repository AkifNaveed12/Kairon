"""Phase 25 observability & failure-drill tests: correlation ids, redaction, metrics, and outage drills."""

import json
import logging
from contextlib import asynccontextmanager
from typing import Any
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from app.api.v1 import health
from app.core import config, context, telemetry
from app.core import logging as app_logging
from app.modules.ai.providers.base import ProviderError
from app.modules.ai.providers.router import ModelRouter
from app.workers import runner


def test_structured_logs_correlate_request_and_job_ids_and_redact_secrets() -> None:
    fmt = app_logging.JsonFormatter()
    r_tok = context.request_id_var.set("req-12345")
    j_tok = context.job_id_var.set("job-99999")
    try:
        rec = logging.LogRecord("test.logger", logging.INFO, __file__, 1, "event", (), None)
        rec.fields = {  # type: ignore[attr-defined]
            "authorization": "Bearer topsecret",
            "api_key": "gsk_leak",
            "path": "/api/v1/tasks",
        }
        parsed = json.loads(fmt.format(rec))
    finally:
        context.job_id_var.reset(j_tok)
        context.request_id_var.reset(r_tok)

    assert parsed["request_id"] == "req-12345"
    assert parsed["job_id"] == "job-99999"
    assert parsed["authorization"] == "[REDACTED]"
    assert parsed["api_key"] == "[REDACTED]"
    assert parsed["path"] == "/api/v1/tasks"

    scrubbed = telemetry.redact_sentry_event(
        {
            "request": {"headers": {"Authorization": "Bearer secret"}, "cookies": {"s": "1"}, "query_string": "k=1"},
            "extra": {"secret_token": "abc", "stage": "plan"},
        }
    )
    assert "headers" not in scrubbed["request"] and "cookies" not in scrubbed["request"]
    assert scrubbed["extra"]["secret_token"] == "[REDACTED]"
    assert scrubbed["extra"]["stage"] == "plan"


def test_failure_drill_db_down_ready_and_internal_metrics_protection(
    client: TestClient, monkeypatch: pytest.MonkeyPatch
) -> None:
    telemetry.app_metrics.reset()

    class _DownEngine:
        @asynccontextmanager
        async def connect(self) -> Any:
            raise ConnectionRefusedError("postgres://user:supersecret@db.internal:5432/kairon")
            yield  # pragma: no cover

    monkeypatch.setattr("app.api.v1.health.get_engine", _DownEngine)
    monkeypatch.setitem(health._ready_state, "checked_at", float("-inf"))
    ready_res = client.get("/ready")
    assert ready_res.status_code == 503
    assert ready_res.json()["error"]["code"] == "DEPENDENCY_UNAVAILABLE"
    assert "supersecret" not in ready_res.text

    # Internal metrics endpoint stays 404 without token, 401 with bad token, and 200 with valid token.
    monkeypatch.setattr(config.get_settings(), "internal_api_token", "obs-secret-token")
    assert client.get("/api/v1/internal/metrics", headers={"Authorization": "Bearer wrong"}).status_code == 401
    m_res = client.get("/api/v1/internal/metrics", headers={"Authorization": "Bearer obs-secret-token"})
    assert m_res.status_code == 200
    snap = m_res.json()
    assert snap["http"]["errors_5xx"] >= 1


async def test_failure_drill_worker_crash_and_provider_timeout_record_metrics(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    telemetry.app_metrics.reset()

    class _FailingProvider:
        async def generate_structured(self, **_kwargs: Any) -> Any:
            raise ProviderError("AI_TIMEOUT", "Provider timed out", status_code=504)

    router = ModelRouter(
        stt_provider=None,
        primary_llm=_FailingProvider(),  # type: ignore[arg-type]
        fallback_llm=None,
        fast_model="m1",
        fallback_model="m2",
    )
    with pytest.raises(ProviderError):
        await router.parse_structured(system_prompt="s", user_data="u")

    # Worker job failure drill: marks failed and records job failure counter without crashing runner.
    marked: list[str] = []

    class _Job:
        id = uuid4()
        type = "schedule.generate"
        payload: dict[str, Any] = {}
        user_id = uuid4()

    class _FakeDb:
        async def execute(self, *_a: Any, **_k: Any) -> Any:
            class _R:
                def scalar_one(self) -> _Job:
                    return _Job()

                def scalar_one_or_none(self) -> _Job:
                    return _Job()

            return _R()

    class _FakeSessionMaker:
        @asynccontextmanager
        async def begin(self) -> Any:
            yield _FakeDb()

    async def _claim(*_a: Any, **_k: Any) -> _Job:
        return _Job()

    async def _set_stage(*_a: Any, **_k: Any) -> None:
        return None

    async def _boom(*_a: Any, **_k: Any) -> dict[str, Any]:
        raise RuntimeError("simulated worker crash")

    async def _mark_failed(_db: Any, _row: Any, err: str) -> None:
        marked.append(err)

    monkeypatch.setattr(runner.jobs_service, "claim_next", _claim)
    monkeypatch.setattr(runner.jobs_service, "set_stage", _set_stage)
    monkeypatch.setattr(runner, "_execute_job", _boom)
    monkeypatch.setattr(runner.jobs_service, "mark_failed", _mark_failed)

    handled = await runner.process_one(_FakeSessionMaker(), "worker-drill")  # type: ignore[arg-type]
    assert handled is True
    assert len(marked) == 1 and "simulated worker crash" in marked[0]
    snap = telemetry.app_metrics.snapshot()
    assert snap["providers"]["failures"]["ai_llm:AI_TIMEOUT"] == 1
    assert snap["jobs"]["failed"]["schedule.generate"] == 1


def test_ready_probe_flood_hits_the_database_once_per_window(
    client: TestClient, monkeypatch: pytest.MonkeyPatch
) -> None:
    calls = 0

    class _CountingEngine:
        @asynccontextmanager
        async def connect(self) -> Any:
            nonlocal calls
            calls += 1

            class _Conn:
                async def execute(self, *_: Any) -> None:
                    return None

            yield _Conn()

    monkeypatch.setattr("app.api.v1.health.get_engine", _CountingEngine)
    monkeypatch.setitem(health._ready_state, "checked_at", float("-inf"))
    assert all(client.get("/ready").status_code == 200 for _ in range(50))
    assert calls == 1
