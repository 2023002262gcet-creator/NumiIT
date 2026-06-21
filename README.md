# NumiIT

AI-powered ancient Indian coin inscription recognition. Scan a coin → detect the script (Brahmi, Kharoshthi, Persian, etc.) → identify the dynasty and era.

## Tech Stack

| Layer    | Technology                                      |
| -------- | ----------------------------------------------- |
| Frontend | Flutter (Dart) — Android, iOS, Web, Desktop     |
| Backend  | FastAPI (Python 3.11) — REST API                 |
| Database | PostgreSQL + SQLAlchemy 2 + Alembic              |
| Auth     | JWT (python-jose) + bcrypt password hashing      |
| State    | Riverpod (Flutter) + Dio HTTP client             |

## Project Structure

```
NumiIT/
├── backend/          # FastAPI service
│   ├── src/numiit_backend/
│   │   ├── api/v1/routes/   # health, auth, users, uploads, scans
│   │   ├── core/            # config, security
│   │   ├── db/              # SQLAlchemy base + session
│   │   ├── models/          # User, Scan ORM models
│   │   ├── schemas/         # Pydantic request/response schemas
│   │   └── main.py          # FastAPI app entry point
│   └── .env                 # environment config
├── frontend/         # Flutter app
│   ├── lib/
│   │   ├── core/            # services, providers, models, database
│   │   ├── features/        # auth, camera, detection, history, etc.
│   │   └── shared/          # reusable widgets
│   ├── android/             # Android platform config
│   └── ios/                 # iOS platform config
└── run.py            # Cross-platform project runner
```

## Quick Start

### Prerequisites

- **Python 3.11+**
- **PostgreSQL** running on `localhost:5432` with a database called `numiit`
- **Flutter SDK** on your PATH
- **Android Studio** (for Android device testing)

### 1. Create the PostgreSQL database

```bash
# Using psql
psql -U postgres -c "CREATE DATABASE numiit;"
```

### 2. One-time setup

```bash
python run.py setup
```

This creates the Python virtual environment, installs backend dependencies, and runs `flutter pub get`.

### 3. Start the backend

```bash
python run.py backend
```

The server starts on `http://0.0.0.0:8000` (accessible from your phone on the same WiFi).

The terminal will print your laptop's network IP — you'll need it for phone testing.

### 4. Run the Flutter app

**On Chrome (web):**
```bash
python run.py frontend chrome
```

**On Android phone (USB debugging enabled, same WiFi):**
```bash
python run.py frontend android
```

**On Android with a specific laptop IP:**
```bash
python run.py frontend android --ip 192.168.1.100
```

**On iOS device:**
```bash
python run.py frontend ios
```

### 5. Build web (optional)

```bash
python run.py build-web
```

Then start the backend and open `http://127.0.0.1:8000` — FastAPI serves the Flutter web build automatically.

## API Endpoints

| Method | Endpoint                | Auth     | Description            |
| ------ | ----------------------- | -------- | ---------------------- |
| GET    | `/api/v1/health`        | —        | Health check           |
| POST   | `/api/v1/auth/register` | —        | Create account         |
| POST   | `/api/v1/auth/login`    | —        | Login → JWT token      |
| GET    | `/api/v1/users/me`      | Bearer   | Current user profile   |
| POST   | `/api/v1/uploads`       | Optional | Upload coin image      |
| GET    | `/api/v1/scans`         | Optional | List scan history      |
| POST   | `/api/v1/scans`         | Optional | Save a scan            |
| GET    | `/api/v1/scans/{id}`    | Optional | Get scan by ID         |
| PUT    | `/api/v1/scans/{id}`    | Bearer   | Update scan            |
| DELETE | `/api/v1/scans/{id}`    | Bearer   | Delete scan            |

## Android / iOS Physical Device Setup

1. Connect your phone to the **same WiFi** as your laptop
2. Start the backend: `python run.py backend` — note the Network IP printed
3. Run: `python run.py frontend android --ip <YOUR_LAPTOP_IP>`
4. The app will connect to your laptop's backend over WiFi

For Android emulator, the default `10.0.2.2` mapping is used automatically.

## Database Configuration

Edit `backend/.env` to change the PostgreSQL connection:

```env
DATABASE_URL=postgresql+psycopg://postgres:postgres@localhost:5432/numiit
SECRET_KEY=your-secret-key-here
```
