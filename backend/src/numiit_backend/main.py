from fastapi import FastAPI

from numiit_backend.api.v1.router import api_router


def create_app() -> FastAPI:
    app = FastAPI(title="NumiIT API", version="0.1.0")
    app.include_router(api_router, prefix="/api/v1")
    return app


app = create_app()
