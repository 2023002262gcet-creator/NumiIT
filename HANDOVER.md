# NumiIT — Company Handover Document

## 1. Project Overview
**NumiIT** is an AI-powered ancient Indian coin inscription recognition and epigraphical analysis platform focused on Western Kshatrapa coinage and Brahmi script analysis.

## 2. Architecture & Technology Stack
- **Frontend:** Flutter (Dart), Riverpod (`flutter_riverpod`), GoRouter (`go_router`), Dio (`dio`), `flutter_secure_storage`, `sqflite`.
- **Backend:** Python 3.11, FastAPI, Uvicorn, Pydantic v2 (`pydantic-settings`).
- **ML Inference:** CPU-optimized PyTorch, Ultralytics YOLOv11 (`best.pt`), OpenCV, ArcFace / JointSiamese (`joint_siamese_224`, `joint_siamese_288`, `legend_model`, `face_model`).
- **Database & Migrations:** PostgreSQL 16 (production), SQLAlchemy 2, Alembic.
- **Deployment:** Docker & Docker Compose (`backend/docker-compose.yml`).

## 3. Application Modules
- **Frontend (`frontend/lib/features/`):** `auth`, `camera`, `detection`, `encyclopedia`, `history`, `home`, `profile`, `result`, `settings`, `splash`, `statistics`.
- **Backend (`backend/app/api/v1/routes/`):**
  - `health.py`: `/health`, `/api/v1/health`, `/api/v1/admin/diagnostics`, `/api/v1/settings/thresholds`, `/api/v1/admin/thresholds`.
  - `auth.py`: `/api/v1/auth/register`, `/login`, `/login-mobile`, `/logout`, `/sso/google`, `/sso/google/login`, `/sso/google/callback`.
  - `users.py`: `/api/v1/users/me`, `/users`, `/users/{id}/role`, `/users/{id}`.
  - `uploads.py` & `analyze_character.py`: `/api/v1/uploads`, `/api/v1/uploads/paired`, `/api/v1/analyze-character`.
  - `scans.py`: `/api/v1/scans`, `/scans/all`, `/scans/{id}`, `/scans/files/{user_id}/{scan_id}/{filename}`.

## 4. Authentication & Authorization Flow
- **Registration:** Single-step `POST /api/v1/auth/register` (name, email, password min 8 chars, optional `mobile_number` normalized to E.164). Always assigns `role="user"`. Prototype OTP verification has been removed.
- **Login:** Email + password (`POST /api/v1/auth/login`) or normalized mobile + password (`POST /api/v1/auth/login-mobile`).
- **Sessions:** Stateless JWT Bearer tokens (`Authorization: Bearer <token>`) with `jti` and expiration; logout (`POST /api/v1/auth/logout`) persists revoked tokens in PostgreSQL (`revoked_tokens` table) across all workers.
- **Roles:** Strictly `user` and `admin`. Two initial admins are provisioned explicitly via `python -m app.cli.provision_admins`.

## 5. ML Inference Workflow
1. **Coin & Character Detection:** Ultralytics YOLO segmentation (`runs_coins_final/.../best.pt`, `runs_characters/.../best.pt`) with radial sorting and Levenshtein legend alignment.
2. **Two-Sided Paired Classification (Method 1):** Dual-resolution (`224x224` & `288x288`) JointSiamese + specialist ArcFace models + cached k-NN exemplars + genealogical disambiguation (`backend/coins_classification/`).
3. **Anti-Hallucination Thresholds:** Default confidence thresholds are **30% (`0.30`)** for coin and paired modes (configurable by admins between 5% and 95% in `app_settings`); scans below threshold return explicit `"No King Found"` / `"no_brahmi_found"` alerts.

## 6. Database Structure (`alembic/`)
- `users`: User accounts, unique `email`, unique `mobile_number`, `hashed_password` (bcrypt), `role`.
- `scans`: User-owned scan records (`user_id` FK → `users.id` ON DELETE CASCADE), paths, confidence, `regions_json`.
- `revoked_tokens`: Persistent JWT revocation list across workers.
- `oauth_states`: One-time cryptographic OAuth state tokens.
- `app_settings`: Dynamic admin-configurable thresholds.

## 7. Deployment Architecture (Contabo VPS)
- `backend/docker-compose.yml` runs `numiit-postgres` (`postgres:16-alpine` on internal-only network `numiit_internal`, persistent volume `postgres_data`) and `numiit-backend` (non-root `appuser`, port `8000`, persistent volume `uploads_data`).
- Full step-by-step setup, secret generation, backup/restore, update, and rollback commands are in [DEPLOYMENT.md](DEPLOYMENT.md).

## 8. Setup Instructions
- **Backend (Local):** `cd backend && cp .env.example .env && alembic upgrade head && python -m app.cli.provision_admins && uvicorn app.main:app --reload`
- **Frontend (Local):** `python run.py frontend chrome` (reads `NUMIIT_API_BASE_URL` from root `.env`).
- **Tests:** `cd backend && python -m pytest -v` (requires `pytest` installed in the active Python environment) and `cd frontend && flutter test`.

## 9. Known Limitations & Maintenance Notes
1. **Single-View Classifier Weight Missing:** `backend/coins_classification/best_model.pth` is not in the repository; use Method 1 paired classification (`mode=paired`) or YOLO coin/character modes (`mode=coin`, `mode=character`).
2. **Google SSO:** Disabled (`503`) unless `GOOGLE_CLIENT_ID` (and `GOOGLE_CLIENT_SECRET` for web OAuth) are configured in `backend/.env`.
3. **No SMS Gateway:** Prototype OTP flow was removed; users register directly with email/password (+ optional mobile number for mobile login).
4. **CORS:** Update `CORS_ORIGINS` in `backend/.env` on the VPS to match the deployed frontend domain (and `http://localhost:5000` only if testing locally).
5. **Backups:** Schedule regular `pg_dump` and `uploads_data` volume backups as documented in [DEPLOYMENT.md](DEPLOYMENT.md).
