from pathlib import Path

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.api.v1.router import api_router
from app.db.base import Base
from app.db.session import engine
from app.models import User, Scan


REPO_ROOT = Path(__file__).resolve().parents[2]
FRONTEND_WEB_BUILD = REPO_ROOT / "frontend" / "build" / "web"
UPLOADS_DIR = Path(__file__).resolve().parents[1] / "uploads"


def ensure_database_exists() -> None:
    from sqlalchemy import create_engine
    from sqlalchemy.exc import OperationalError
    from app.core.config import get_settings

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


def patch_users_table_columns() -> None:
    from sqlalchemy import text, inspect
    from app.db.session import engine
    
    inspector = inspect(engine)
    if "users" in inspector.get_table_names():
        columns = [c["name"] for c in inspector.get_columns("users")]
        with engine.begin() as conn:
            if "role" not in columns:
                try:
                    conn.execute(text("ALTER TABLE users ADD COLUMN role VARCHAR(50) NOT NULL DEFAULT 'user'"))
                    print("Patched column 'role' in users table.")
                except Exception as e:
                    print(f"Error patching 'role': {e}")
                    
            if "mobile_number" not in columns:
                try:
                    conn.execute(text("ALTER TABLE users ADD COLUMN mobile_number VARCHAR(20)"))
                    print("Patched column 'mobile_number' in users table.")
                except Exception as e:
                    print(f"Error patching 'mobile_number': {e}")

            if "sso_provider" not in columns:
                try:
                    conn.execute(text("ALTER TABLE users ADD COLUMN sso_provider VARCHAR(50)"))
                    print("Patched column 'sso_provider' in users table.")
                except Exception as e:
                    print(f"Error patching 'sso_provider': {e}")
                    
            if "sso_id" not in columns:
                try:
                    conn.execute(text("ALTER TABLE users ADD COLUMN sso_id VARCHAR(255)"))
                    print("Patched column 'sso_id' in users table.")
                except Exception as e:
                    print(f"Error patching 'sso_id': {e}")


def patch_scans_table_columns() -> None:
    from sqlalchemy import text, inspect
    from app.db.session import engine

    inspector = inspect(engine)
    if "scans" in inspector.get_table_names():
        columns = [c["name"] for c in inspector.get_columns("scans")]
        with engine.begin() as conn:
            if "user_id" not in columns:
                try:
                    conn.execute(text("ALTER TABLE scans ADD COLUMN user_id INTEGER REFERENCES users(id)"))
                    print("Patched column 'user_id' in scans table.")
                except Exception as e:
                    print(f"Error patching 'user_id' in scans: {e}")


def provision_initial_admins_and_users() -> None:
    """
    Provision initial administrator accounts only if they do not already exist.
    Never resets existing admin passwords or creates demo user accounts on startup.
    """
    from app.db.session import SessionLocal
    from app.models.user import User
    from app.core.security import hash_password
    from app.core.config import get_settings

    settings = get_settings()
    if settings.secret_key == "REPLACE-ME-IN-ENV-FILE":
        print("WARNING: Using default SECRET_KEY. Set a strong SECRET_KEY in backend/.env before production deployment.")
    if settings.database_url.startswith("sqlite"):
        print("INFO: Using local SQLite database. Configure PostgreSQL DATABASE_URL in backend/.env for production.")

    db = SessionLocal()
    try:
        # 1. Provision Primary Admin (Admin 1) only if missing
        admin1 = db.query(User).filter(User.email == settings.admin_1_email.lower()).first()
        if not admin1:
            admin1 = User(
                email=settings.admin_1_email.lower(),
                mobile_number=settings.admin_1_mobile,
                name=settings.admin_1_name,
                hashed_password=hash_password(settings.admin_1_password),
                role="admin",
            )
            db.add(admin1)
            print(f"Provisioned Admin 1 ({settings.admin_1_email}).")
        elif admin1.role != "admin":
            admin1.role = "admin"

        # 2. Provision Secondary Admin (Admin 2) only if missing
        admin2 = db.query(User).filter(User.email == settings.admin_2_email.lower()).first()
        if not admin2:
            admin2 = User(
                email=settings.admin_2_email.lower(),
                mobile_number=settings.admin_2_mobile,
                name=settings.admin_2_name,
                hashed_password=hash_password(settings.admin_2_password),
                role="admin",
            )
            db.add(admin2)
            print(f"Provisioned Admin 2 ({settings.admin_2_email}).")
        elif admin2.role != "admin":
            admin2.role = "admin"

        db.commit()
    except Exception as e:
        print(f"Error during provisioning: {e}")
        db.rollback()
    finally:
        db.close()


def create_app() -> FastAPI:
    # Auto-create database if not exists
    ensure_database_exists()

    # Auto-create tables on startup
    Base.metadata.create_all(bind=engine)

    # Initialize isolated storage & quarantine unisolated files
    from app.core.storage import init_storage
    init_storage()

    # Run user and scans table patches & provision initial admins
    patch_users_table_columns()
    patch_scans_table_columns()
    provision_initial_admins_and_users()

    # Warm up models in background so inference is instant
    import threading
    def _warmup_models():
        try:
            from app.services.ml_inference import _holder
            _holder._load_paired_models()
            print("Two-sided AI models warmed up and ready.")
        except Exception as err:
            print(f"Model warm-up note: {err}")
    threading.Thread(target=_warmup_models, daemon=True).start()

    app = FastAPI(title="NumiIT API", version="1.0.0")
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=False,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    app.include_router(api_router, prefix="/api/v1")

    @app.get("/health", tags=["health"])
    def health_root() -> dict[str, str]:
        return {"status": "ok"}

    # Uploaded scan files are served exclusively through the authenticated
    # owner-verified endpoint: /api/v1/scans/files/{user_id}/{scan_id}/{filename}

    if FRONTEND_WEB_BUILD.exists():
        app.mount("/", StaticFiles(directory=FRONTEND_WEB_BUILD, html=True), name="frontend")
    else:
        @app.get("/")
        def root() -> dict[str, str]:
            return {"name": "NumiIT API", "status": "ready"}

    return app


app = create_app()