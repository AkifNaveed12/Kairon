import json
import logging
from datetime import UTC, datetime

from app.core.context import request_id_var


class JsonFormatter(logging.Formatter):
    """One JSON object per line. Callers must never pass tokens, headers or bodies in `extra`."""

    def format(self, record: logging.LogRecord) -> str:
        entry = {
            "ts": datetime.fromtimestamp(record.created, UTC).isoformat(),
            "level": record.levelname,
            "logger": record.name,
            "msg": record.getMessage(),
            "request_id": request_id_var.get(),
        }
        entry.update(getattr(record, "fields", {}))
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
