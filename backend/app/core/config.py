from functools import lru_cache
from pathlib import Path

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

ENV_PATH = Path(__file__).resolve().parents[2] / ".env"

_INSECURE_SECRET_KEYS = {
    "",
    "replace-me-in-env-file",
    "change-me-to-a-real-random-secret",
    "dev-only-insecure-secret-key-change-in-production",
    "secret",
    "changeme",
}


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=str(ENV_PATH),
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "NumiIT API"
    environment: str = "development"
    log_level: str = "INFO"

    # Database
    database_url: str = "sqlite:///./numiit.db"
    db_pool_size: int = 10
    db_max_overflow: int = 20
    db_pool_recycle: int = 1800
    db_pool_timeout: int = 30

    # JWT Auth (5-day sliding inactivity window)
    secret_key: str = "dev-only-insecure-secret-key-change-in-production"
    algorithm: str = "HS256"
    access_token_expire_minutes: int = 60 * 24 * 5  # 5 days (7200 min)

    # CORS (comma-separated origins)
    cors_origins: str = "http://localhost:3000,http://localhost:5000,http://127.0.0.1:5000"
    frontend_app_url: str = "http://localhost:5000"

    # Storage & Uploads
    uploads_dir: str = ""
    max_upload_size_mb: int = 15

    # ML Inference (CPU-optimized for 8-vCPU VPS)
    models_dir: str = ""
    ml_cpu_threads: int = 4
    ml_max_concurrent_inferences: int = 2
    ml_warmup_on_startup: bool = False

    # Google SSO (OAuth 2.0)
    google_client_id: str = ""
    google_client_secret: str = ""
    sso_redirect_uri: str = "http://localhost:8000/api/v1/auth/sso/google/callback"

    # Explicit Admin Provisioning (used ONLY by `python -m app.cli.provision_admins`)
    admin_1_email: str = ""
    admin_1_mobile: str = ""
    admin_1_name: str = "Primary Admin"
    admin_1_password: str = ""

    admin_2_email: str = ""
    admin_2_mobile: str = ""
    admin_2_name: str = "Secondary Admin"
    admin_2_password: str = ""

    @field_validator("database_url", mode="before")
    @classmethod
    def format_database_url(cls, v: str) -> str:
        if isinstance(v, str) and v.startswith("postgresql://"):
            return v.replace("postgresql://", "postgresql+psycopg://", 1)
        return v

    @property
    def is_production(self) -> bool:
        return self.environment.strip().lower() == "production"

    @property
    def is_development(self) -> bool:
        return self.environment.strip().lower() == "development"

    @property
    def max_upload_size_bytes(self) -> int:
        return self.max_upload_size_mb * 1024 * 1024

    @property
    def allowed_origins(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def google_sso_configured(self) -> bool:
        return bool(self.google_client_id.strip())


def validate_production_settings(settings: Settings) -> None:
    """Validate mandatory configuration when running in production mode."""
    if not settings.is_production:
        return

    errors: list[str] = []

    if settings.secret_key.strip().lower() in _INSECURE_SECRET_KEYS or len(settings.secret_key.strip()) < 32:
        errors.append("SECRET_KEY must be set to a strong random value (at least 32 characters) in production.")

    if "postgresql" not in settings.database_url:
        errors.append("DATABASE_URL must use PostgreSQL in production.")

    origins = settings.allowed_origins
    if not origins or "*" in origins:
        errors.append("CORS_ORIGINS must specify explicit trusted origins (no wildcard '*') in production.")

    if errors:
        raise RuntimeError("Invalid production configuration:\n- " + "\n- ".join(errors))


@lru_cache
def get_settings() -> Settings:
    return Settings()
