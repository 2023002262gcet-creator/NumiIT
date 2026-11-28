# NumiIT Backend

FastAPI production backend for ancient Indian coin inscription recognition and epigraphical analysis.

## Architecture
- **Framework:** FastAPI + Uvicorn (Python 3.11)
- **Database:** PostgreSQL 16 + SQLAlchemy 2 + Alembic migrations
- **Auth:** JWT Bearer tokens, bcrypt password hashing, DB-backed OTP & token revocation
- **Storage:** User-isolated storage (`uploads/users/{user_id}/scans/{scan_id}/`) served only via authenticated owner/admin endpoints
- **ML Inference:** CPU-optimized PyTorch + Ultralytics YOLO with thread-safe singleton loading and concurrency limits

## Local Development
```bash
cd backend
cp .env.example .env
# Edit .env for local SQLite or PostgreSQL
alembic upgrade head
python -m app.cli.provision_admins
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

## Running Tests
```bash
cd backend
pytest -v
```

## Production Deployment
See [DEPLOYMENT.md](../DEPLOYMENT.md) for full Contabo Ubuntu 24.04 LTS Docker Compose instructions.
