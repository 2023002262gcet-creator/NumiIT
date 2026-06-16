# NumiIT

This repository now includes a backend scaffold that matches the structure you described for the application server layer.

## Backend Stack

- Python 3.11
- FastAPI
- Uvicorn
- Pydantic v2
- python-multipart
- PostgreSQL
- SQLAlchemy 2
- Alembic
- JWT with python-jose
- Passlib for password hashing

## Backend Structure

- `backend/src/numiit_backend/main.py` defines the FastAPI application entry point.
- `backend/src/numiit_backend/api/v1/routes/` holds versioned route modules for health, auth, users, uploads, and scans.
- `backend/src/numiit_backend/core/` contains settings and security helpers.
- `backend/src/numiit_backend/db/` contains the SQLAlchemy base and database session wiring.
- `backend/alembic/` contains migration scaffolding.

## Next Step

The scaffold is ready for business logic, database models, and real authentication flows. Add your coin-recognition endpoints and persistence models inside the `backend/src/numiit_backend/` package.