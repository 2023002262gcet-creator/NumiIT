from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from numiit_backend.api.v1.router import api_router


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

    return app


app = create_app()
