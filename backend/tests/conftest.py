import os
import tempfile
from pathlib import Path

# Configure isolated test environment BEFORE importing app modules
_TEST_TMP_DIR = Path(tempfile.mkdtemp(prefix="numiit_test_"))
_TEST_DB_PATH = _TEST_TMP_DIR / "test_numiit.db"
_TEST_UPLOADS_DIR = _TEST_TMP_DIR / "uploads"

os.environ["ENVIRONMENT"] = "development"
os.environ["DATABASE_URL"] = f"sqlite:///{_TEST_DB_PATH.as_posix()}"
os.environ["SECRET_KEY"] = "test-secret-key-for-automated-suite-32chars"
os.environ["UPLOADS_DIR"] = str(_TEST_UPLOADS_DIR)
os.environ["MAX_UPLOAD_SIZE_MB"] = "1"
os.environ["ML_WARMUP_ON_STARTUP"] = "false"
os.environ["ADMIN_1_EMAIL"] = "admin1@example.com"
os.environ["ADMIN_1_MOBILE"] = "+919000000001"
os.environ["ADMIN_1_NAME"] = "Admin One"
os.environ["ADMIN_1_PASSWORD"] = "StrongAdminPass1!"
os.environ["ADMIN_2_EMAIL"] = "admin2@example.com"
os.environ["ADMIN_2_MOBILE"] = "+919000000002"
os.environ["ADMIN_2_NAME"] = "Admin Two"
os.environ["ADMIN_2_PASSWORD"] = "StrongAdminPass2!"

import pytest
from alembic import command
from alembic.config import Config
from fastapi.testclient import TestClient

from app.core.config import get_settings

get_settings.cache_clear()

from app.cli.provision_admins import provision_admins  # noqa: E402
from app.main import app  # noqa: E402


@pytest.fixture(scope="session", autouse=True)
def setup_test_database():
    """Run Alembic migrations on an isolated SQLite test DB and provision test admins."""
    backend_dir = Path(__file__).resolve().parents[1]
    alembic_cfg = Config(str(backend_dir / "alembic.ini"))
    alembic_cfg.set_main_option("script_location", str(backend_dir / "alembic"))
    alembic_cfg.set_main_option("sqlalchemy.url", os.environ["DATABASE_URL"])
    command.upgrade(alembic_cfg, "head")

    rc = provision_admins()
    assert rc == 0, "Admin provisioning failed in test setup"
    yield


@pytest.fixture(scope="session")
def client():
    with TestClient(app) as c:
        yield c
