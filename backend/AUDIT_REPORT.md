# NumiIT Backend Production Readiness Audit Report

**Target Environment:** Contabo Cloud VPS 8 (Ubuntu 24.04 LTS, 8 AMD EPYC vCPUs, 23 GiB RAM, CPU-only, PostgreSQL, Docker Compose)

## 1. Critical Security Vulnerabilities Identified
1. **Hardcoded Password Backdoor (`backend/app/core/security.py`)**: `verify_password()` contains a hardcoded backdoor checking `["AdminPass123!", "Admin1#NumiIT2026"]`.
2. **Query-String Token Auth (`backend/app/api/deps.py`)**: `get_current_user` and `get_current_user_optional` accept `?token=...` in query strings, exposing JWTs in logs and browser history.
3. **Silent Auth Downgrade (`backend/app/api/deps.py`)**: `get_current_user_optional()` silently returns `None` (guest) when an invalid, expired, or revoked JWT is supplied.
4. **Insecure Google OAuth (`backend/app/api/v1/routes/auth.py`)**:
   - Uses static `state=passthrough` and never validates `state` on callback.
   - `verify_google_id_token()` does not validate `aud` against `GOOGLE_CLIENT_ID` or `email_verified`.
   - Allows Google SSO endpoints to execute even when `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET` are unconfigured.
   - Callback HTML injects `access_token` directly into inline `<script>` without escaping.
5. **Startup Admin Password Reset & Seeding (`backend/app/main.py`)**: `provision_initial_admins_and_users()` runs on every startup, overwrites admin passwords/mobile numbers, and seeds demo accounts in all environments. Actual admin-like passwords are also present in `backend/.env.example` and `backend/app/core/config.py`.
6. **Publicly Exposed Uploads (`backend/app/main.py`, `backend/app/api/v1/routes/analyze_character.py`)**:
   - `app.mount("/uploads", StaticFiles(...))` exposes all user-uploaded images publicly without authentication.
   - `POST /api/v1/analyze-character` has no authentication, writes directly to `backend/uploads/`, and returns `/uploads/...`.
   - `POST /api/v1/uploads` falls back to `user_id = 1` for unauthenticated requests.
7. **Wildcard CORS (`backend/app/main.py`)**: `allow_origins=["*"]` in all environments.

## 2. Database & Migration Gaps
1. **No Alembic Migrations**: `backend/alembic/versions/` does not exist.
2. **Alembic Config Issues**: `backend/alembic.ini` has `prepend_sys_path = src` instead of `.`; `backend/alembic/env.py` does not import `app.models` (`User`, `Scan`, etc.).
3. **Startup DDL Patches (`backend/app/main.py`)**: `ensure_database_exists()`, `Base.metadata.create_all()`, `patch_users_table_columns()`, and `patch_scans_table_columns()` run on every startup.
4. **Pooling**: `backend/app/db/session.py` lacks explicit PostgreSQL pool sizing (`pool_size`, `max_overflow`, `pool_recycle`).

## 3. OTP & Session Management Gaps
1. **Process-Local State (`backend/app/core/otp.py`)**: OTP records and revoked JWTs are stored in Python `dict`s in memory, which fails across multiple Uvicorn workers and container restarts.
2. **OTP Leakage**: `send_otp()` unconditionally `print()`s the OTP code to stdout.

## 4. ML Inference & Diagnostics Gaps
1. **Thread Safety & Concurrency (`backend/app/services/ml_inference.py`)**: `_ModelHolder` lacks locks for thread-safe lazy initialization and lacks CPU concurrency limits / `torch.set_num_threads` tuning for 8 vCPUs.
2. **Truthful Health/Diagnostics (`backend/app/api/v1/routes/health.py`)**: Hardcodes `"models_loaded": True` and `"Operational"` without verifying checkpoints or load state.
3. **Missing Single-View Classifier Checkpoint**: `backend/coins_classification/best_model.pth` is not present in the repository (only paired Method 1 checkpoints `joint_siamese_224.pth.part1/2`, `joint_siamese_288.pth.part1/2`, `legend_model.pth`, `face_model.pth`, `cached_embeddings.pt`, and YOLO weights `runs_coins_final/.../best.pt`, `runs_characters/.../best.pt` exist).
4. **Error Masking**: `infer_character()` exception handler still returns a fake `regions` bounding box instead of an explicit error/service-unavailable response.

## 5. Docker, Dependencies & CI/CD Gaps
1. **Python Version Mismatch**: `backend/Dockerfile` uses `python:3.10-slim` while `backend/pyproject.toml` requires `>=3.11`.
2. **Broken `.dockerignore`**: `backend/.dockerignore` excludes `alembic/versions/` and `alembic.ini`, breaking container migrations.
3. **CUDA Wheels on Linux**: `backend/requirements.txt` installs unpinned `torch`/`torchvision` from default PyPI (which pulls multi-GB CUDA libraries on Linux) and duplicates `opencv-python-headless`.
4. **Missing Infrastructure**: No `docker-compose.yml`, no non-root container user, no Docker `HEALTHCHECK`, no GitHub Actions CI workflow, and no `DEPLOYMENT.md`.

## 6. Frontend Compatibility Notes
- Flutter client (`frontend/lib/core/services/api_service.dart`, `ml_service.dart`, `scan_repository.dart`, `dio_client.dart`) expects `/api/v1` endpoints:
  - `GET /api/v1/health`, `GET /api/v1/admin/diagnostics`
  - `POST /api/v1/auth/login`, `/register`, `/logout`, `/otp/send`, `/otp/verify`, `/register-mobile`, `/login-mobile`, `/sso/google`
  - `GET /api/v1/users/me`, `GET /api/v1/users`, `PUT /api/v1/users/{id}/role`, `DELETE /api/v1/users/{id}`
  - `POST /api/v1/uploads`, `POST /api/v1/uploads/paired`, `POST /api/v1/analyze-character`
  - `GET/POST /api/v1/scans`, `GET /api/v1/scans/all`, `GET/PUT/DELETE /api/v1/scans/{id}`, `DELETE /api/v1/scans`, `GET /api/v1/scans/files/{user_id}/{scan_id}/{filename}`
- Note: `scan_image.dart` and `paired_scan_provider.dart` currently append `?token=<jwt>` to `/scans/files/...` URLs; removing query-string token auth is a security requirement and must be documented with a compatibility strategy.
