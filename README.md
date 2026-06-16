# NumiIT

NumiIT is now wired as one workspace with a Flutter frontend and a FastAPI backend.

## Workspace Structure

- `backend/` contains the Python API service.
- `frontend/` contains the Flutter app.
- `scripts/` contains root-level helper scripts for running project services.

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

## Run From The Workspace Root

Install backend dependencies once:

```powershell
.\scripts\setup-backend.ps1
```

Start the API:

```powershell
.\scripts\dev-backend.ps1
```

The API will run at `http://127.0.0.1:8000`.

Health check:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/api/v1/health
```

## Frontend Merge Behavior

API routes stay under `/api/v1`. When a Flutter web build exists at `frontend/build/web`, FastAPI serves it from `/` automatically.

Build the Flutter web frontend from the workspace root:

```powershell
.\scripts\build-frontend-web.ps1
```

Then start the backend and open `http://127.0.0.1:8000`.

## Merge Progress

1. Root workspace scripts are in place.
2. Backend can serve the Flutter web build when it exists.
3. Next step: connect Flutter screens/services to the backend API endpoints.

## Step 2: Frontend API Health Check

The Flutter app now has a small API client in `frontend/lib/core/services/api_service.dart`.

It calls:

```text
GET /api/v1/health
```

The Settings screen watches `backendHealthProvider` and shows whether the backend is reachable. When the Flutter web app is served by FastAPI, the default API base URL `/api/v1` works automatically.

For separate Flutter development servers or mobile devices, pass the backend URL explicitly:

```powershell
flutter run -d chrome --dart-define=NUMIIT_API_BASE_URL=http://127.0.0.1:8000/api/v1
```

For Android emulator, use:

```powershell
flutter run --dart-define=NUMIIT_API_BASE_URL=http://10.0.2.2:8000/api/v1
```
