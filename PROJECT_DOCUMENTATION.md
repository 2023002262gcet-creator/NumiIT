# NumiIT Project Documentation

## 1. Project Overview

NumiIT is an AI-powered application designed to recognize and interpret inscriptions on ancient Indian coins. The platform combines image capture, machine learning inference, and a mobile-first user experience to help users identify scripts, transliterations, translations, and historical context of coin inscriptions.

The project is split into two main components:

- Frontend: Flutter application for Android, iOS, web, and desktop
- Backend: FastAPI based API for authentication, uploads, scan processing, and system administration

This project is intended for research, education, and historical archaeology workflows involving coin analysis.

---

## 2. Objectives

The main goals of the project are to:

- allow users to upload or capture images of ancient Indian coins
- run AI-based classification and inscription recognition
- detect script families such as Brahmi, Kharoshthi, Persian, and others
- transliterate inscriptions into readable text
- provide English translation support
- manage user-specific scan history and permissions
- support role-based access for administrators and standard users
- provide secure and isolated data handling for multiple users

---

## 3. System Features

### 3.1 Core Features

- Coin image upload from camera or gallery
- Script detection and recognition
- Inscription extraction and text recognition
- Translation support
- User authentication and authorization
- Scan history management
- Admin dashboard and diagnostics
- Multi-user isolation and secure file storage
- Role-based access control (RBAC)

### 3.2 Security and Access Features

- JWT-based authentication
- Password hashing using bcrypt
- OTP-based mobile registration and login
- Admin-only access for system diagnostics and user management
- User data isolation by ID and restricted file access
- Quarantine for legacy and unstructured files
- Role-based route protection in frontend

---

## 4. Technology Stack

| Layer | Technology |
|---|---|
| Frontend | Flutter (Dart) |
| Backend | FastAPI (Python) |
| Database | PostgreSQL / SQLite fallback |
| ORM | SQLAlchemy |
| Migrations | Alembic |
| Authentication | JWT + password hashing + OTP |
| State Management | Riverpod |
| API Client | Dio |
| ML / AI | PyTorch, Ultralytics, custom inference pipelines |
| Deployment | Docker-ready, local run scripts |

---

## 5. High-Level Architecture

```text
+-------------------------+
|      Mobile / Web       |
|      Flutter App        |
|  - Auth                 |
|  - Camera / Upload      |
|  - Scan History         |
|  - Admin Console        |
+-----------+-------------+
            |
            | HTTPS / REST API
            v
+-------------------------+
|    FastAPI Backend      |
|  - Auth Routes          |
|  - Upload API           |
|  - Scan API             |
|  - User Management      |
|  - Diagnostics          |
+-----------+-------------+
            |
            | SQL / ORM
            v
+-------------------------+
|  Database + Storage     |
|  - SQLite/PostgreSQL    |
|  - User uploads         |
|  - Scan artifacts       |
|  - Legacy quarantine    |
+-------------------------+
            |
            v
+-------------------------+
|  AI Recognition Engine  |
|  - Coin classification   |
|  - Character detection   |
|  - OCR / transliteration |
+-------------------------+
```

---

## 6. Repository Structure

```text
NumiIT/
├── backend/
│   ├── app/
│   │   ├── api/
│   │   │   ├── deps.py
│   │   │   └── v1/
│   │   │       ├── auth.py
│   │   │       ├── health.py
│   │   │       ├── scans.py
│   │   │       ├── uploads.py
│   │   │       └── users.py
│   │   ├── core/
│   │   │   ├── config.py
│   │   │   ├── otp.py
│   │   │   ├── security.py
│   │   │   └── storage.py
│   │   ├── models/
│   │   ├── schemas/
│   │   └── main.py
│   ├── alembic/
│   ├── uploads/
│   ├── requirements.txt
│   ├── Dockerfile
│   ├── README.md
│   └── .env.example
├── frontend/
│   ├── lib/
│   ├── android/
│   ├── ios/
│   ├── web/
│   ├── pubspec.yaml
│   ├── README.md
│   └── RUN.md
├── README.md
├── NEW_README.md
├── run.py
├── Dockerfile
├── .env.example
├── vercel.sh
└── PROJECT_DOCUMENTATION.md
```

---

## 7. Backend Architecture

The backend is organized around a modular FastAPI application.

### 7.1 Main Backend Responsibilities

- User authentication and session management
- OTP verification for mobile registration
- File upload handling
- Coin scan processing and result persistence
- Data access restrictions per user
- System diagnostics and health checks
- Admin management of users and permissions

### 7.2 Key Backend Modules

- app/main.py: application entry point
- app/api/v1/routes/auth.py: signup, login, OTP handling
- app/api/v1/routes/uploads.py: upload and image ingestion
- app/api/v1/routes/scans.py: listing and retrieving scans
- app/api/v1/routes/users.py: user and admin operations
- app/api/v1/routes/health.py: public and admin diagnostics endpoints
- app/core/security.py: JWT and password logic
- app/core/storage.py: upload isolation and quarantine logic
- app/core/otp.py: OTP generation and verification logic
- app/models: database models for users, scans, and relationships

### 7.3 Database Design

The application uses a relational database with support for:

- users
- scan records
- ownership relationships between users and scans
- role-based authorization metadata
- uploaded file storage references

The design supports multi-user separation, preventing a user from accessing another user’s scan files or metadata.

---

## 8. Frontend Architecture

The frontend is built with Flutter and follows a feature-based structure.

### 8.1 Main Frontend Modules

- lib/app.dart: route setup and app shell
- lib/core/services: API, auth, storage, and network helpers
- lib/core/providers: state management providers
- lib/features/auth: login, registration, OTP flow
- lib/features/camera: image capture and upload interfaces
- lib/features/detection: recognition and result presentation
- lib/features/history: previous scans and saved records
- lib/features/profile: user profile and admin dashboard
- lib/features/settings: user preferences and admin/system settings
- lib/shared/widgets: reusable UI components

### 8.2 Frontend Behavior

- Authenticated users are redirected away from login pages
- Admin users receive special dashboard access and system actions
- Non-admin users are limited to their own records and profile settings
- Secure storage is used to persist session tokens and app state

---

## 9. Authentication and User Roles

NumiIT includes a role-based access model with two primary categories:

- Standard users
- Institutional administrators

### 9.1 Demo Admin Accounts

The project includes default admin bootstrap accounts.

| Account | Email | Mobile | Password | Role |
|---|---|---|---|---|
| Admin 1 | admin1@numiit.org | +919000000001 | AdminPass123! | admin |
| Admin 2 | admin2@numiit.org | +919000000002 | AdminPass123! | admin |

These default accounts are provisioned automatically at backend startup if they are not already present.

### 9.2 Standard User Accounts

Users can register and log in using:

- mobile number
- email + password
- OTP verification for mobile registration flows

---

## 10. How the App Works

### 10.1 User Workflow

1. User opens the app and signs in or registers.
2. User captures or uploads a coin image.
3. Backend stores the file in a user-isolated folder.
4. AI pipeline analyzes the image and identifies the script and inscriptions.
5. Backend returns recognized text and metadata.
6. User can view results and save scan records.
7. Historical scans are retained for that user in a private history view.

### 10.2 Admin Workflow

1. Admin logs in with institutional credentials.
2. Admin can review platform users.
3. Admin can inspect diagnostics and storage metrics.
4. Admin can manage role assignments and system configuration.
5. Admin can access global scan data across users when allowed.

---

## 11. Setup Instructions

## 11.1 Prerequisites

Before running the project, install the following:

- Python 3.11+
- Flutter SDK 3.24+
- PostgreSQL (optional; SQLite fallback works by default)
- Android Studio (for Android development)
- Xcode (for iOS builds on macOS)

---

## 11.2 Backend Setup

### Option A: Run from project root

```bash
cd backend
python -m venv .venv
source .venv/bin/activate   # Linux/macOS
# or .\.venv\Scripts\activate   # Windows PowerShell
pip install -r requirements.txt
pip install ultralytics torch torchvision
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

### Option B: Use existing project runner

```bash
python run.py backend
```

The backend API can be accessed at:

- http://localhost:8000
- Swagger docs: http://localhost:8000/docs

---

## 11.3 Frontend Setup

From the project root:

```bash
cd frontend
flutter pub get
flutter gen-l10n
```

Run the app:

```bash
flutter run -d chrome
```

Or on Android device:

```bash
flutter run
```

---

## 11.4 Docker Support

The repository includes a Dockerfile for containerized deployment, suitable for local or cloud infrastructure. The Docker setup is intended to simplify backend deployment and provide a consistent runtime environment.

---

## 12. Environment Configuration

The backend expects environment configuration values, usually loaded from `.env` and/or `.env.example`.

Example environment variables may include:

- database URL
- secret key
- JWT settings
- upload storage paths
- ML model configuration
- debug toggles

Sample pattern:

```env
DATABASE_URL=postgresql+psycopg://postgres:postgres@localhost:5432/numiit
SECRET_KEY=your-secret-key-here
```

If PostgreSQL is not configured, the project can fall back to SQLite for local development.

---

## 13. API Overview

The backend exposes REST endpoints for user accounts, uploads, scans, and diagnostics.

### Core Routes

| Method | Endpoint | Access | Description |
|---|---|---|---|
| GET | /api/v1/health | Public | Health check |
| POST | /api/v1/auth/otp/send | Public | Send OTP |
| POST | /api/v1/auth/otp/verify | Public | Verify OTP |
| POST | /api/v1/auth/register-mobile | Public | Register with mobile |
| POST | /api/v1/auth/login-mobile | Public | Login with mobile |
| POST | /api/v1/auth/login | Public | Login with email |
| POST | /api/v1/auth/logout | Authenticated | Logout and revoke session |
| GET | /api/v1/users/me | Authenticated | Current user profile |
| GET | /api/v1/users/ | Admin | Browse all users |
| PUT | /api/v1/users/{id}/role | Admin | Change roles |
| DELETE | /api/v1/users/{id} | Admin | Delete user |
| POST | /api/v1/uploads | Authenticated | Upload image |
| GET | /api/v1/scans | Authenticated | List user scans |
| POST | /api/v1/scans | Authenticated | Save scan result |
| GET | /api/v1/scans/{id} | Owner/Admin | Fetch one scan |
| DELETE | /api/v1/scans/{id} | Owner/Admin | Delete scan |
| GET | /api/v1/scans/all | Admin | Global scan audit |
| GET | /api/v1/admin/diagnostics | Admin | System diagnostics |

---

## 14. Storage Model

The backend uses per-user storage paths to protect files from cross-user access.

Example path:

```text
backend/uploads/users/{user_id}/scans/{scan_id}/
```

This structure helps ensure:

- user-owned images are separated from other users
- file access is permission-checked
- legacy uploads can be quarantined safely
- file streaming is restricted by ownership and authorization

---

## 15. Security Model

NumiIT includes several protections:

- JWT-based auth with token validation
- bcrypt password hashing
- OTP verification flow with expiry and cooldown
- strict admin safeguards to prevent self-demotion
- user-specific scan ownership enforcement
- protected file access by user ID and scan ID
- admin-only diagnostics and system configuration actions
- route guards in the frontend to prevent unauthorized navigation

---

## 16. Deployment Notes

### Local Development

Use the project runner or uvicorn directly.

### Production Considerations

- configure a production database
- set environment variables securely
- enable HTTPS and reverse proxy (e.g. Nginx)
- secure secret management
- store uploaded user files in persistent storage
- run ML model inference in a reliable service environment
- configure strong CORS and API gateway rules if exposed externally

---

## 17. Troubleshooting

### Common Issues

- Flutter not detected: add Flutter to PATH
- adb not found: install Android SDK platform tools
- backend not starting: verify Python version and installed packages
- database connection errors: verify PostgreSQL or SQLite config
- permissions denied: ensure user has valid auth token and role
- camera unavailable in browser: use gallery upload on web

### Useful commands

```bash
flutter doctor
adb devices
python run.py backend
cd frontend && flutter run -d chrome
```

---

## 18. Recommended Future Enhancements

- add CI/CD pipeline with automated tests
- add full production deployment templates for Docker Compose/Kubernetes
- support multilingual OCR and translations
- improve model explainability for archaeology researchers
- add audit logs for all admin actions
- expand reporting and export features for coin datasets
- add automated backup and restore for upload storage

---

## 19. Conclusion

NumiIT is a comprehensive AI-powered solution for digitizing and interpreting ancient Indian coin inscriptions. Its architecture combines modern frontend development, secure backend services, and machine learning-based recognition in a system designed for research and institutional use.

This project is suitable for:

- academic research
- museum digitization projects
- coin study and classification workflows
- interdisciplinary AI and archaeology applications

---

## 20. Quick Start Summary

```bash
# backend
cd backend
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload

# frontend
cd frontend
flutter pub get
flutter gen-l10n
flutter run -d chrome
```

For more detailed instructions, refer to the repository README files and the updated project guide in `NEW_README.md`.

---

Version: 1.0.0
Project: NumiIT
