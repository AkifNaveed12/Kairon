from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.public_pages import router as public_pages_router
from app.api.v1.health import router as health_router
from app.api.v1.router import api_router
from app.core.config import get_settings
from app.core.errors import install_error_handlers
from app.core.logging import configure_logging
from app.core.middleware import RequestContextMiddleware
from app.core.telemetry import init_sentry


def create_app() -> FastAPI:
    settings = get_settings()  # fails fast on missing secrets
    configure_logging(settings.log_level)
    init_sentry(settings.sentry_dsn, settings.app_env)
    docs = settings.app_env == "development"
    app = FastAPI(
        title="Kairon API",
        version="0.1.0",
        docs_url="/docs" if docs else None,
        redoc_url=None,
        openapi_url="/openapi.json" if docs else None,
    )
    install_error_handlers(app)
    if settings.cors_origins:  # the mobile app needs no CORS; only browser origins on the allow-list
        app.add_middleware(
            CORSMiddleware,
            allow_origins=settings.cors_origins,
            allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
            allow_headers=["Authorization", "Content-Type", "X-Request-ID", "Idempotency-Key", "If-Match"],
        )
    app.add_middleware(RequestContextMiddleware)
    app.include_router(public_pages_router)
    app.include_router(health_router)
    app.include_router(api_router)
    return app


app = create_app()
