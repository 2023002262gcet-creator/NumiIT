from pathlib import Path

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from numiit_backend.api.v1.router import api_router


REPO_ROOT = Path(__file__).resolve().parents[3]
FRONTEND_WEB_BUILD = REPO_ROOT / "frontend" / "build" / "web"


def create_app() -> FastAPI:
    app = FastAPI(title="NumiIT API", version="0.1.0")
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=False,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    app.include_router(api_router, prefix="/api/v1")

    @app.get("/")
    def root() -> dict[str, str]:
        return {"name": "NumiIT API", "status": "ready"}

    if FRONTEND_WEB_BUILD.exists():
        app.mount("/", StaticFiles(directory=FRONTEND_WEB_BUILD, html=True), name="frontend")

    return app


app = create_app()