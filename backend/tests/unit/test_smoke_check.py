"""Phase 29 production smoke-check script tests."""

from typing import Any

import httpx
import pytest

from scripts.smoke_check import run_smoke


def _mock_transport(*, ready_status: int = 200) -> httpx.MockTransport:
    def handler(request: httpx.Request) -> httpx.Response:
        path = request.url.path
        auth = request.headers.get("authorization", "")
        if path == "/health":
            return httpx.Response(200, json={"status": "ok"})
        if path == "/ready":
            return httpx.Response(ready_status, json={"status": "ready" if ready_status == 200 else "unavailable"})
        if path.startswith("/api/v1/internal/"):
            if auth != "Bearer ops":
                return httpx.Response(401, json={"error": {"code": "AUTH_INVALID"}})
            return httpx.Response(200, json={"ok": True})
        if path in {"/api/v1/profile", "/api/v1/tasks", "/api/v1/schedule"}:
            if auth != "Bearer user-jwt":
                return httpx.Response(401, json={"error": {"code": "AUTH_MISSING"}})
            return httpx.Response(200, json={"items": []})
        return httpx.Response(404, json={"error": {"code": "NOT_FOUND"}})

    return httpx.MockTransport(handler)


def test_smoke_check_passes_public_internal_and_auth_probes() -> None:
    out: dict[str, Any] = run_smoke(
        "https://api.kairon.example",
        bearer_token="user-jwt",
        internal_token="ops",
        transport=_mock_transport(),
    )
    assert out["checks"] == [
        "health",
        "ready",
        "auth_guard",
        "internal_metrics",
        "internal_job_stats",
        "profile",
        "tasks",
        "schedule",
    ]


def test_smoke_check_fails_when_ready_unavailable() -> None:
    with pytest.raises(RuntimeError, match="/ready failed: 503"):
        run_smoke("https://api.kairon.example", transport=_mock_transport(ready_status=503))
