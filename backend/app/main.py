from contextlib import asynccontextmanager
import logging
from pathlib import Path
import re
import threading
import time
import uuid

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from sqlalchemy import inspect

from app.api.v1.router import api_router
from app.core.config import get_settings, validate_production_settings
from app.core.storage import init_storage
from app.db.session import check_database_health, engine

REPO_ROOT = Path(__file__).resolve().parents[2]
FRONTEND_WEB_BUILD = REPO_ROOT / "frontend" / "build" / "web"


def _configure_logging(level_name: str) -> None:
    level = getattr(logging, level_name.upper(), logging.INFO)
    logging.basicConfig(
        level=level,
        format="%(asctime)s %(levelname)s [%(name)s] %(message)s",
    )


logger = logging.getLogger("numiit.app")


def _verify_migrations_applied() -> None:
    """Ensure required schema tables and Alembic version exist in production."""
    inspector = inspect(engine)
    tables = set(inspector.get_table_names())
    required = {"alembic_version", "users", "scans", "revoked_tokens", "oauth_states", "app_settings"}
    missing = required - tables
    if missing:
        raise RuntimeError(
            f"Database schema incomplete (missing tables: {', '.join(sorted(missing))}). "
            "Run 'alembic upgrade head' before starting the application."
        )


@asynccontextmanager
async def lifespan(app: FastAPI):
    settings = get_settings()
    _configure_logging(settings.log_level)
    validate_production_settings(settings)
    init_storage()

    db_ok, db_msg = check_database_health()
    if not db_ok:
        raise RuntimeError(f"Database connection failed on startup: {db_msg}")

    if settings.is_production:
        _verify_migrations_applied()

    if settings.ml_warmup_on_startup:
        def _warmup():
            try:
                from app.services.ml_inference import _holder

                _holder._load_paired_models()
                logger.info("Paired ML models warmed up.")
            except Exception as exc:
                logger.warning("ML warm-up skipped/failed: %s", exc)

        threading.Thread(target=_warmup, daemon=True).start()

    logger.info("NumiIT API started (environment=%s)", settings.environment)
    yield
    logger.info("NumiIT API shutting down.")
    engine.dispose()


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(title=settings.app_name, version="1.0.0", lifespan=lifespan)

    origins = settings.allowed_origins
    allow_creds = bool(origins) and "*" not in origins
    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_credentials=allow_creds,
        allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "X-Request-ID"],
    )

    @app.middleware("http")
    async def request_context_middleware(request: Request, call_next):
        raw_request_id = request.headers.get("X-Request-ID") or ""
        safe_request_id = raw_request_id.strip()
        if not safe_request_id or len(safe_request_id) > 64 or not re.fullmatch(r"[A-Za-z0-9._-]+", safe_request_id):
            request_id = str(uuid.uuid4())
        else:
            request_id = safe_request_id
        request.state.request_id = request_id
        start = time.perf_counter()
        response = await call_next(request)
        elapsed_ms = (time.perf_counter() - start) * 1000.0
        response.headers["X-Request-ID"] = request_id
        logger.info(
            "request_id=%s method=%s path=%s status=%d duration_ms=%.1f",
            request_id,
            request.method,
            request.url.path,
            response.status_code,
            elapsed_ms,
        )
        return response

    @app.exception_handler(Exception)
    async def unhandled_exception_handler(request: Request, exc: Exception):
        request_id = getattr(request.state, "request_id", "unknown")
        logger.exception("Unhandled error request_id=%s path=%s", request_id, request.url.path)
        return JSONResponse(
            status_code=500,
            content={"detail": "Internal server error", "request_id": request_id},
        )

    app.include_router(api_router, prefix="/api/v1")

    @app.get("/health", tags=["health"])
    def health_root():
        db_ok, _ = check_database_health()
        if not db_ok:
            return JSONResponse(status_code=503, content={"status": "degraded"})
        return {"status": "ok"}

    if FRONTEND_WEB_BUILD.exists():
        app.mount("/", StaticFiles(directory=FRONTEND_WEB_BUILD, html=True), name="frontend")
    else:
        @app.get("/")
        def root() -> dict[str, str]:
            return {"name": "NumiIT API", "status": "ready"}

    return app


app = create_app()
