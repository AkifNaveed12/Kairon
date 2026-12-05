"""Phase 27 OpenAPI & HTTP auth/error-envelope contract verification across all API modules."""

import re
from uuid import uuid4

from fastapi.testclient import TestClient

from app.main import create_app

PUBLIC_PATHS = {
    "/health",
    "/ready",
    "/api/v1/integrations/google-calendar/callback",
    "/api/v1/integrations/github/callback",
    "/api/v1/integrations/notion/callback",
}

EXPECTED_RESOURCE_PREFIXES = (
    "/api/v1/profile",
    "/api/v1/availability",
    "/api/v1/calendar",
    "/api/v1/goals",
    "/api/v1/roadmaps",
    "/api/v1/resources",
    "/api/v1/weekly-targets",
    "/api/v1/tasks",
    "/api/v1/focus-sessions",
    "/api/v1/progress",
    "/api/v1/jobs",
    "/api/v1/schedule",
    "/api/v1/onboarding",
    "/api/v1/ai",
    "/api/v1/integrations",
    "/api/v1/notifications",
    "/api/v1/personalization",
    "/api/v1/analytics",
    "/api/v1/dashboard",
)


def test_openapi_contract_and_live_auth_enforcement(client: TestClient) -> None:
    app = create_app()
    schema = app.openapi()
    paths = schema["paths"]

    # Every /internal/* operational route stays hidden from public client OpenAPI docs.
    assert not any(p.startswith("/api/v1/internal") for p in paths)

    for prefix in EXPECTED_RESOURCE_PREFIXES:
        assert any(p.startswith(prefix) for p in paths), f"Missing OpenAPI routes for {prefix}"

    operation_ids: set[str] = set()
    checked_protected = 0
    for path, methods in paths.items():
        concrete_path = re.sub(r"\{[^}]+\}", lambda _: str(uuid4()), path)
        for method, op in methods.items():
            if not isinstance(op, dict):
                continue
            op_id = op.get("operationId")
            assert isinstance(op_id, str) and op_id not in operation_ids
            operation_ids.add(op_id)

            if path in PUBLIC_PATHS:
                continue
            resp = client.request(method.upper(), concrete_path)
            assert resp.status_code == 401, (
                f"Protected route {method.upper()} {path} accepted unauthenticated call with {resp.status_code}"
            )
            checked_protected += 1

    assert checked_protected >= 60


def test_standard_error_envelopes_match_api_spec(client: TestClient) -> None:
    health = client.get("/health")
    assert health.status_code == 200 and health.json()["status"] == "ok"

    not_found = client.get("/api/v1/nonexistent-contract-route")
    assert not_found.status_code == 404
    err_404 = not_found.json()["error"]
    assert set(err_404.keys()) >= {"code", "message", "request_id"}
    assert err_404["code"] == "NOT_FOUND"

    unauth = client.get("/api/v1/profile")
    assert unauth.status_code == 401
    err_401 = unauth.json()["error"]
    assert set(err_401.keys()) >= {"code", "message", "request_id"}
    assert unauth.headers.get("X-Request-ID") == err_401["request_id"]
