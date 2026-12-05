"""Lightweight telemetry, bounded latency metrics, and optional Sentry wiring without secret leakage."""

import importlib
import logging
from collections import deque
from typing import Any

log = logging.getLogger("app.telemetry")

_SENSITIVE_KEYS = ("authorization", "cookie", "token", "secret", "password", "apikey", "api_key")


def sanitize_fields(fields: dict[str, Any]) -> dict[str, Any]:
    """Redact sensitive field values before logging or sending events externally."""
    out: dict[str, Any] = {}
    for k, v in fields.items():
        if any(s in k.lower() for s in _SENSITIVE_KEYS):
            out[k] = "[REDACTED]"
        else:
            out[k] = v
    return out


def redact_sentry_event(event: dict[str, Any], _hint: dict[str, Any] | None = None) -> dict[str, Any]:
    """Strip request headers, cookies, query strings, and auth context before Sentry upload."""
    req = event.get("request")
    if isinstance(req, dict):
        req.pop("headers", None)
        req.pop("cookies", None)
        req.pop("query_string", None)
        req.pop("data", None)
    extra = event.get("extra")
    if isinstance(extra, dict):
        event["extra"] = sanitize_fields(extra)
    return event


class MetricsRegistry:
    """In-process bounded counters and sliding-window latency summaries for API, scheduler, jobs, and providers."""

    def __init__(self, *, window_size: int = 500) -> None:
        self._window_size = window_size
        self.reset()

    def reset(self) -> None:
        self._http_total = 0
        self._http_4xx = 0
        self._http_5xx = 0
        self._http_ms: deque[float] = deque(maxlen=self._window_size)
        self._scheduler_runs = 0
        self._scheduler_ms: deque[float] = deque(maxlen=self._window_size)
        self._jobs_succeeded: dict[str, int] = {}
        self._jobs_failed: dict[str, int] = {}
        self._jobs_dead: dict[str, int] = {}
        self._jobs_recovered: int = 0
        self._jobs_backpressure: dict[str, int] = {}
        self._provider_failures: dict[str, int] = {}

    def record_http(self, status: int, duration_ms: float) -> None:
        self._http_total += 1
        if 400 <= status < 500:
            self._http_4xx += 1
        elif status >= 500:
            self._http_5xx += 1
        self._http_ms.append(round(duration_ms, 2))

    def record_scheduler(self, duration_ms: float) -> None:
        self._scheduler_runs += 1
        self._scheduler_ms.append(round(duration_ms, 2))

    def record_job(self, job_type: str, *, succeeded: bool, dead: bool = False) -> None:
        target = self._jobs_succeeded if succeeded else self._jobs_failed
        target[job_type] = target.get(job_type, 0) + 1
        if dead:
            self._jobs_dead[job_type] = self._jobs_dead.get(job_type, 0) + 1

    def record_job_recovery(self, count: int) -> None:
        self._jobs_recovered += count

    def record_job_backpressure(self, pool: str) -> None:
        self._jobs_backpressure[pool] = self._jobs_backpressure.get(pool, 0) + 1

    def record_provider_failure(self, provider: str, code: str) -> None:
        key = f"{provider}:{code}"
        self._provider_failures[key] = self._provider_failures.get(key, 0) + 1

    @staticmethod
    def _percentile(values: deque[float], q: float) -> float:
        if not values:
            return 0.0
        ordered = sorted(values)
        idx = min(len(ordered) - 1, max(0, int(round((len(ordered) - 1) * q))))
        return round(ordered[idx], 2)

    def snapshot(self) -> dict[str, Any]:
        err_rate = round((self._http_5xx / self._http_total), 4) if self._http_total else 0.0
        return {
            "http": {
                "total": self._http_total,
                "errors_4xx": self._http_4xx,
                "errors_5xx": self._http_5xx,
                "error_rate_5xx": err_rate,
                "p50_ms": self._percentile(self._http_ms, 0.50),
                "p95_ms": self._percentile(self._http_ms, 0.95),
            },
            "scheduler": {
                "runs": self._scheduler_runs,
                "p50_ms": self._percentile(self._scheduler_ms, 0.50),
                "p95_ms": self._percentile(self._scheduler_ms, 0.95),
            },
            "jobs": {
                "succeeded": dict(self._jobs_succeeded),
                "failed": dict(self._jobs_failed),
                "dead": dict(self._jobs_dead),
                "recovered_leases": self._jobs_recovered,
                "backpressure_rejections": dict(self._jobs_backpressure),
            },
            "providers": {
                "failures": dict(self._provider_failures),
            },
        }


app_metrics = MetricsRegistry()


def init_sentry(dsn: str, environment: str) -> bool:
    """Initialize optional Sentry SDK safely with PII redaction if configured and installed."""
    if not dsn.strip():
        return False
    try:
        sentry_sdk = importlib.import_module("sentry_sdk")
    except ImportError:
        log.info("SENTRY_DSN set but sentry_sdk package is not installed; skipping remote crash capture")
        return False
    sentry_sdk.init(
        dsn=dsn,
        environment=environment,
        send_default_pii=False,
        before_send=redact_sentry_event,
        traces_sample_rate=0.05,
    )
    return True
