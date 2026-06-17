from pathlib import Path

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from numiit_backend.api.v1.router import api_router
from numiit_backend.db.base import Base
from numiit_backend.db.session import engine
from numiit_backend.models import User, Scan


REPO_ROOT = Path(__file__).resolve().parents[3]
FRONTEND_WEB_BUILD = REPO_ROOT / "frontend" / "build" / "web"
UPLOADS_DIR = REPO_ROOT / "backend" / "uploads"


def ensure_database_exists() -> None:
    from sqlalchemy import create_engine
    from sqlalchemy.exc import OperationalError
    from numiit_backend.core.config import get_settings

    settings = get_settings()
    db_url = settings.database_url

    if "postgresql" in db_url:
        try:
            temp_engine = create_engine(db_url)
            with temp_engine.connect() as conn:
                pass
            temp_engine.dispose()
            return
        except OperationalError as e:
            if "does not exist" in str(e):
                try:
                    base_url, db_name = db_url.rsplit("/", 1)
                    # Strip query parameters if any (e.g. ?sslmode=...)
                    clean_db_name = db_name.split("?")[0]
                    postgres_url = f"{base_url}/postgres"

                    sys_engine = create_engine(postgres_url, isolation_level="AUTOCOMMIT")
                    with sys_engine.connect() as conn:
                        from sqlalchemy import text
                        conn.execute(text(f"CREATE DATABASE {clean_db_name}"))
                    sys_engine.dispose()
                    print(f"Database '{clean_db_name}' created successfully on PostgreSQL.")
                except Exception as create_err:
                    print(f"Could not auto-create database: {create_err}")
            else:
                print(f"Database connection error: {e}")


def create_app() -> FastAPI:
    # Auto-create database if not exists
    ensure_database_exists()

    # Auto-create tables on startup
    Base.metadata.create_all(bind=engine)

    # Seed mock database scans if empty
    from numiit_backend.db.session import SessionLocal
    from numiit_backend.models.scan import Scan
    import json

    db = SessionLocal()
    try:
        if db.query(Scan).count() == 0:
            scans = [
                Scan(
                    id=1,
                    user_email="guest",
                    image_path="https://images.unsplash.com/photo-1621972750749-0fbb1abb7736?w=400",
                    thumbnail_path="https://images.unsplash.com/photo-1621972750749-0fbb1abb7736?w=200",
                    primary_script="Brahmi",
                    primary_confidence=0.94,
                    notes="Silver Karshapana showing five punch marks including sun and six-arm symbol from Mauryan Empire.",
                    is_saved=True,
                    is_starred=True,
                    regions_json=json.dumps([
                        {
                            "regionIndex": 0,
                            "boundingBox": {"left": 0.1, "top": 0.1, "width": 0.8, "height": 0.8},
                            "scriptName": "Brahmi",
                            "originalText": "𑀤𑀾𑀠𑀫𑀺𑀢𑀺",
                            "transliteration": "Dṛḍhamiti",
                            "translation": "Firm in devotion / Strong friend",
                            "dynastyContext": "Mauryan Dynasty (Ashoka the Great, c. 268–232 BCE)",
                            "confidence": 0.94,
                            "glyphCount": 4
                        }
                    ])
                ),
                Scan(
                    id=2,
                    user_email="guest",
                    image_path="https://images.unsplash.com/photo-1599420186946-7b6fb4e297f0?w=400",
                    thumbnail_path="https://images.unsplash.com/photo-1599420186946-7b6fb4e297f0?w=200",
                    primary_script="Kharoshthi",
                    primary_confidence=0.86,
                    notes="Bilingual silver drachm of Indo-Greek King Menander I Soter.",
                    is_saved=True,
                    is_starred=False,
                    regions_json=json.dumps([
                        {
                            "regionIndex": 0,
                            "boundingBox": {"left": 0.15, "top": 0.15, "width": 0.7, "height": 0.7},
                            "scriptName": "Kharoshthi",
                            "originalText": "𐨨𐨂𐨢𐨿𐨪𐨌 𐨣𐨨𐨆 𐨨𐨅𐨣𐨡𐨿𐨪𐨯𐨿𐨩",
                            "transliteration": "Maharajasa tratarasa Menadrasa",
                            "translation": "Of King Menander the Savior",
                            "dynastyContext": "Indo-Greek Kingdom (Menander I, c. 165–130 BCE)",
                            "confidence": 0.86,
                            "glyphCount": 8
                        }
                    ])
                ),
                Scan(
                    id=3,
                    user_email="guest",
                    image_path="https://images.unsplash.com/photo-1508962914676-134849a727f0?w=400",
                    thumbnail_path="https://images.unsplash.com/photo-1508962914676-134849a727f0?w=200",
                    primary_script="Persian",
                    primary_confidence=0.79,
                    notes="Copper Dam minted at Urdu Zafar Qarin in the reign of Akbar the Great.",
                    is_saved=True,
                    is_starred=True,
                    regions_json=json.dumps([
                        {
                            "regionIndex": 0,
                            "boundingBox": {"left": 0.2, "top": 0.2, "width": 0.6, "height": 0.6},
                            "scriptName": "Persian",
                            "originalText": "فلس اکبر شاهی ضرب اردو ظفر قرین",
                            "transliteration": "Fals Akbar Shahi Zarb Urdu Zafar Qarin",
                            "translation": "Copper coin of Shah Akbar, struck at the Camp associated with Victory",
                            "dynastyContext": "Mughal Empire (Jalal-ud-din Muhammad Akbar, c. 1556–1605 CE)",
                            "confidence": 0.79,
                            "glyphCount": 12
                        }
                    ])
                )
            ]
            db.add_all(scans)
            db.commit()
    except Exception as e:
        print(f"Error seeding database: {e}")
    finally:
        db.close()

    # Ensure uploads directory exists
    UPLOADS_DIR.mkdir(parents=True, exist_ok=True)

    app = FastAPI(title="NumiIT API", version="0.1.0")
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=False,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    app.include_router(api_router, prefix="/api/v1")

    # Serve uploads
    app.mount("/uploads", StaticFiles(directory=UPLOADS_DIR), name="uploads")

    if FRONTEND_WEB_BUILD.exists():
        app.mount("/", StaticFiles(directory=FRONTEND_WEB_BUILD, html=True), name="frontend")
    else:
        @app.get("/")
        def root() -> dict[str, str]:
            return {"name": "NumiIT API", "status": "ready"}

    return app


app = create_app()