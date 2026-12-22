"""Production smoke verification (Phase 29, planning.md §44).

Verifies `/health`, `/ready`, unauthenticated auth guard, optional internal metrics/job stats,
and optional authenticated profile/task/schedule smoke checks against a deployed Kairon API.
"""

from __future__ import annotations

import argparse
import sys
from datetime import UTC, datetime, timedelta
from typing import Any

import httpx


def _require(cond: bool, message: str) -> None:
    if not cond:
        raise RuntimeError(message)


def run_smoke(
    base_url: str,
    *,
    bearer_token: str | None = None,
    internal_token: str | None = None,
    timeout_seconds: float = 10.0,
    transport: httpx.BaseTransport | None = None,
) -> dict[str, Any]:
    """Run smoke probes and return summary JSON; raises `RuntimeError` on any failed check."""
    root = base_url.rstrip("/")
    results: dict[str, Any] = {"checks": []}
    with httpx.Client(base_url=root, timeout=timeout_seconds, transport=transport) as client:
        health = client.get("/health")
        _require(
            health.status_code == 200 and health.json().get("status") == "ok", f"/health failed: {health.status_code}"
        )
        results["checks"].append("health")

        ready = client.get("/ready")
        _require(ready.status_code == 200, f"/ready failed: {ready.status_code}")
        results["checks"].append("ready")

        guard = client.get("/api/v1/profile")
        _require(guard.status_code == 401, f"auth guard failed: expected 401, got {guard.status_code}")
        results["checks"].append("auth_guard")

        if internal_token:
            ih = {"Authorization": f"Bearer {internal_token}"}
            metrics = client.get("/api/v1/internal/metrics", headers=ih)
            _require(metrics.status_code == 200, f"/internal/metrics failed: {metrics.status_code}")
            stats = client.get("/api/v1/internal/jobs/stats", headers=ih)
            _require(stats.status_code == 200, f"/internal/jobs/stats failed: {stats.status_code}")
            results["checks"].extend(["internal_metrics", "internal_job_stats"])

        if bearer_token:
            ah = {"Authorization": f"Bearer {bearer_token}"}
            profile = client.get("/api/v1/profile", headers=ah)
            _require(profile.status_code == 200, f"GET /api/v1/profile failed: {profile.status_code}")
            tasks = client.get("/api/v1/tasks", headers=ah)
            _require(tasks.status_code == 200, f"GET /api/v1/tasks failed: {tasks.status_code}")
            now = datetime.now(UTC)
            window = {"start": now.isoformat(), "end": (now + timedelta(days=7)).isoformat()}
            sched = client.get("/api/v1/schedule", headers=ah, params=window)
            _require(sched.status_code == 200, f"GET /api/v1/schedule failed: {sched.status_code}")
            results["checks"].extend(["profile", "tasks", "schedule"])

    return results


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Kairon production deployment smoke checks")
    parser.add_argument("--base-url", required=True, help="API origin (e.g. https://api.kairon.example)")
    parser.add_argument(
        "--token", default=None, help="Optional Supabase user access token for auth/task/schedule smoke"
    )
    parser.add_argument("--internal-token", default=None, help="Optional INTERNAL_API_TOKEN for metrics/job stats")
    parser.add_argument("--timeout", type=float, default=10.0, help="Per-request timeout seconds")
    args = parser.parse_args(argv)
    try:
        summary = run_smoke(
            args.base_url,
            bearer_token=args.token,
            internal_token=args.internal_token,
            timeout_seconds=args.timeout,
        )
    except Exception as exc:
        print(f"SMOKE_FAILED: {exc}", file=sys.stderr)
        return 1
    print(f"SMOKE_OK: {', '.join(summary['checks'])}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
