"""Phase 26 job scaling tests: pools, provider caps, backpressure, leases/heartbeats, poison jobs, and dead-letter."""

import asyncio
from contextlib import asynccontextmanager
from datetime import UTC, datetime, timedelta
from types import SimpleNamespace
from typing import Any
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from app.core import config, telemetry
from app.core.errors import AppError
from app.modules.ai.providers.base import ProviderError
from app.modules.integrations.providers.errors import ProviderUnavailableError, ReauthRequiredError
from app.modules.jobs import domain as jobs_domain
from app.modules.jobs import service as jobs_service
from app.workers import runner


def test_pool_routing_and_cli_parsing() -> None:
    assert jobs_domain.pool_for_job_type("timetable.extract") == "ai"
    assert jobs_domain.pool_for_job_type("roadmap.extract") == "ai"
    assert jobs_domain.pool_for_job_type("notion.import") == "imports"
    assert jobs_domain.pool_for_job_type("calendar.sync") == "sync"
    assert jobs_domain.pool_for_job_type("github.sync") == "sync"
    assert jobs_domain.pool_for_job_type("schedule.generate") == "default"
    assert jobs_domain.pool_for_job_type("unknown.type") == "default"

    assert jobs_domain.provider_for_job_type("roadmap.extract") == "gemini"
    assert jobs_domain.provider_for_job_type("schedule.generate") is None

    assert runner.parse_pools(None) is None
    assert runner.parse_pools("all") is None
    assert runner.parse_pools(" ai , sync , ai ") == ("ai", "sync")
    with pytest.raises(ValueError, match="Unknown worker pool"):
        runner.parse_pools("ai,bogus")


def test_failure_classification_separates_poison_from_retryable() -> None:
    assert jobs_domain.is_permanent_failure(ValueError("bad job type")) is True
    assert jobs_domain.is_permanent_failure(KeyError("import_id")) is True
    assert jobs_domain.is_permanent_failure(ReauthRequiredError("revoked")) is True
    assert jobs_domain.is_permanent_failure(AppError(404, "NOT_FOUND", "missing")) is True
    assert jobs_domain.is_permanent_failure(AppError(429, "RATE_LIMITED", "slow down")) is False
    assert jobs_domain.is_permanent_failure(ProviderError("AI_TIMEOUT", "timeout", status_code=504)) is False
    assert jobs_domain.is_permanent_failure(ProviderUnavailableError("down")) is False


@pytest.mark.asyncio
async def test_enqueue_backpressure_rejects_excess_queue_but_allows_idempotent_replay() -> None:
    telemetry.app_metrics.reset()
    uid = uuid4()
    existing_job = SimpleNamespace(id=uuid4(), user_id=uid, type="roadmap.extract", pool="ai", status="queued")

    class _ScalarResult:
        def __init__(self, scalar_val: Any) -> None:
            self._v = scalar_val

        def scalar_one_or_none(self) -> Any:
            return self._v

        def scalar_one(self) -> Any:
            return self._v

    class _FullDb:
        async def execute(self, *_a: Any, **_k: Any) -> Any:
            return _ScalarResult(5)

        def add(self, _obj: Any) -> None:
            raise AssertionError("Should reject before adding")

        async def flush(self) -> None:
            raise AssertionError("Should reject before flushing")

    with pytest.raises(AppError) as exc:
        await jobs_service.enqueue(_FullDb(), uid, "roadmap.extract", {}, max_queued=5)  # type: ignore[arg-type]
    assert exc.value.status == 503
    assert exc.value.code == "QUEUE_OVERLOADED"
    assert exc.value.headers == {"Retry-After": "30"}
    assert telemetry.app_metrics.snapshot()["jobs"]["backpressure_rejections"]["ai"] == 1

    class _ReplayDb:
        async def execute(self, *_a: Any, **_k: Any) -> Any:
            return _ScalarResult(existing_job)

    replayed = await jobs_service.enqueue(
        _ReplayDb(),  # type: ignore[arg-type]
        uid,
        "roadmap.extract",
        {},
        idempotency_key="same-key",
        max_queued=1,
    )
    assert replayed is existing_job


@pytest.mark.asyncio
async def test_recover_stale_jobs_requeues_and_dead_letters() -> None:
    telemetry.app_metrics.reset()
    now = datetime.now(UTC)
    requeue_job = SimpleNamespace(
        id=uuid4(),
        type="github.sync",
        pool="sync",
        status="running",
        attempts=1,
        max_attempts=3,
        locked_at=now - timedelta(minutes=10),
        locked_by="dead-worker",
        heartbeat_at=now - timedelta(minutes=10),
        lease_expires_at=now - timedelta(minutes=5),
        run_after=now - timedelta(minutes=10),
        error=None,
    )
    poison_job = SimpleNamespace(
        id=uuid4(),
        type="roadmap.extract",
        pool="ai",
        status="running",
        attempts=3,
        max_attempts=3,
        locked_at=now - timedelta(minutes=10),
        locked_by="dead-worker",
        heartbeat_at=now - timedelta(minutes=10),
        lease_expires_at=now - timedelta(minutes=5),
        run_after=now - timedelta(minutes=10),
        error=None,
    )

    class _StaleDb:
        async def execute(self, *_a: Any, **_k: Any) -> Any:
            class _R:
                def scalars(self) -> list[Any]:
                    return [requeue_job, poison_job]

            return _R()

        async def flush(self) -> None:
            return None

    requeued, dead = await jobs_service.recover_stale_jobs(_StaleDb())  # type: ignore[arg-type]
    assert (requeued, dead) == (1, 1)
    assert requeue_job.status == "queued"
    assert requeue_job.locked_by is None and requeue_job.lease_expires_at is None
    assert poison_job.status == "dead"
    assert "WorkerLeaseExpired" in (poison_job.error or "")
    assert telemetry.app_metrics.snapshot()["jobs"]["recovered_leases"] == 2


@pytest.mark.asyncio
async def test_worker_respects_provider_concurrency_cap_and_poison_failure(monkeypatch: pytest.MonkeyPatch) -> None:
    telemetry.app_metrics.reset()
    active_gemini = 0
    peak_gemini = 0
    outcomes: list[tuple[bool, str]] = []

    jobs_queue = [
        SimpleNamespace(id=uuid4(), type="roadmap.extract", pool="ai", attempts=1, max_attempts=3),
        SimpleNamespace(id=uuid4(), type="roadmap.extract", pool="ai", attempts=1, max_attempts=3),
        SimpleNamespace(id=uuid4(), type="roadmap.extract", pool="ai", attempts=1, max_attempts=3),
        SimpleNamespace(id=uuid4(), type="unknown.poison", pool="default", attempts=1, max_attempts=3),
    ]

    claimed_by_id: dict[Any, Any] = {}

    class _FakeDb:
        def __init__(self, row: Any) -> None:
            self._row = row

        async def execute(self, *_a: Any, **_k: Any) -> Any:
            row = self._row

            class _R:
                def scalar_one(self) -> Any:
                    return row

                def scalar_one_or_none(self) -> Any:
                    return row

            return _R()

    async def _claim(_db: Any, _worker_id: str, **_kw: Any) -> Any:
        if not jobs_queue:
            return None
        job = jobs_queue.pop(0)
        claimed_by_id[job.id] = job
        return job

    def _lookup_from_stmt(stmt: Any) -> Any:
        # Match WHERE jobs.id = :id_1 parameter compiled inside SQLAlchemy statement, or fallback cleanly.
        for param in stmt.compile().params.values():
            if param in claimed_by_id:
                return claimed_by_id[param]
        return None

    async def _execute(_db: Any, job: Any, **_kw: Any) -> dict[str, Any]:
        nonlocal active_gemini, peak_gemini
        if job.type == "unknown.poison":
            raise ValueError("Unsupported job type: unknown.poison")
        active_gemini += 1
        peak_gemini = max(peak_gemini, active_gemini)
        await asyncio.sleep(0.03)
        active_gemini -= 1
        return {"ok": True}

    async def _succeed(_db: Any, job: Any, _res: dict[str, Any]) -> None:
        outcomes.append((False, job.type))

    async def _fail(_db: Any, job: Any, _err: str, *, permanent: bool = False) -> None:
        outcomes.append((permanent, job.type))

    monkeypatch.setattr(runner.jobs_service, "claim_next", _claim)
    monkeypatch.setattr(runner, "_execute_job", _execute)
    monkeypatch.setattr(runner.jobs_service, "mark_succeeded", _succeed)
    monkeypatch.setattr(runner.jobs_service, "mark_failed", _fail)

    class _PerTaskSessionMaker:
        @asynccontextmanager
        async def begin(self) -> Any:
            class _LookupDb:
                async def execute(self, stmt: Any, *_a: Any, **_k: Any) -> Any:
                    found = _lookup_from_stmt(stmt)

                    class _R:
                        def scalar_one(self) -> Any:
                            return found

                        def scalar_one_or_none(self) -> Any:
                            return found

                    return _R()

            yield _LookupDb()

    semaphores = runner.build_provider_semaphores({"gemini": 2})
    processed = await runner.process_pool_once(
        _PerTaskSessionMaker(),  # type: ignore[arg-type]
        "pool-worker",
        concurrency=4,
        provider_semaphores=semaphores,
    )
    assert processed == 4
    assert peak_gemini <= 2
    assert (True, "unknown.poison") in outcomes
    snap = telemetry.app_metrics.snapshot()
    assert snap["jobs"]["succeeded"]["roadmap.extract"] == 3
    assert snap["jobs"]["dead"]["unknown.poison"] == 1


def test_internal_dead_letter_and_stats_endpoints(
    client: TestClient,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setenv("INTERNAL_API_TOKEN", "ops-secret-26")
    config.get_settings.cache_clear()
    now = datetime.now(UTC)
    dead_id = uuid4()
    dead_row = SimpleNamespace(
        id=dead_id,
        user_id=uuid4(),
        type="roadmap.extract",
        pool="ai",
        status="dead",
        stage=None,
        result=None,
        error="ValueError: bad schema",
        attempts=3,
        max_attempts=3,
        created_at=now,
        updated_at=now,
    )

    async def _fake_stats(_db: Any) -> tuple[dict[str, dict[str, int]], int]:
        return {"ai": {"queued": 2, "dead": 1}}, 0

    async def _fake_dead(_db: Any, **_kw: Any) -> list[Any]:
        return [dead_row]

    async def _fake_requeue(_db: Any, jid: Any) -> Any:
        assert jid == dead_id
        dead_row.status = "queued"
        dead_row.attempts = 0
        dead_row.error = None
        return dead_row

    monkeypatch.setattr(jobs_service, "job_queue_stats", _fake_stats)
    monkeypatch.setattr(jobs_service, "list_dead_jobs", _fake_dead)
    monkeypatch.setattr(jobs_service, "requeue_dead_job", _fake_requeue)

    try:
        unauth = client.get("/api/v1/internal/jobs/dead")
        assert unauth.status_code == 401

        headers = {"Authorization": "Bearer ops-secret-26"}
        stats_res = client.get("/api/v1/internal/jobs/stats", headers=headers)
        assert stats_res.status_code == 200
        assert stats_res.json() == {"by_pool": {"ai": {"queued": 2, "dead": 1}}, "expired_leases": 0}

        dead_res = client.get("/api/v1/internal/jobs/dead", headers=headers)
        assert dead_res.status_code == 200
        assert len(dead_res.json()) == 1 and dead_res.json()[0]["id"] == str(dead_id)

        req_res = client.post(f"/api/v1/internal/jobs/{dead_id}/requeue", headers=headers)
        assert req_res.status_code == 200
        assert req_res.json()["status"] == "queued"
        assert req_res.json()["attempts"] == 0
    finally:
        config.get_settings.cache_clear()
