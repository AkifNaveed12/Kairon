import json
import logging
from datetime import UTC, datetime

from app.core.context import job_id_var, request_id_var
from app.core.telemetry import sanitize_fields


class JsonFormatter(logging.Formatter):
    """One JSON object per line with request/job correlation and secret-key redaction."""

    def format(self, record: logging.LogRecord) -> str:
        entry = {
            "ts": datetime.fromtimestamp(record.created, UTC).isoformat(),
            "level": record.levelname,
            "logger": record.name,
            "msg": record.getMessage(),
            "request_id": request_id_var.get(),
            "job_id": job_id_var.get(),
        }
        fields = getattr(record, "fields", None)
        if isinstance(fields, dict):
            entry.update(sanitize_fields(fields))
        if record.exc_info:
            entry["exc"] = self.formatException(record.exc_info)
        return json.dumps(entry, default=str)


def configure_logging(level: str) -> None:
    handler = logging.StreamHandler()
    handler.setFormatter(JsonFormatter())
    root = logging.getLogger()
    root.handlers = [handler]
    root.setLevel(level)
    # Our middleware logs requests without query strings; uvicorn's access log would include them.
    logging.getLogger("uvicorn.access").disabled = True
    # httpx logs every outbound URL at INFO, including signed storage tokens and `key=` API keys in query strings.
    logging.getLogger("httpx").setLevel(logging.WARNING)
    logging.getLogger("httpcore").setLevel(logging.WARNING)
