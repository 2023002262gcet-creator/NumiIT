# NumiIT — AI-Powered Ancient Indian Coin Inscription Recognition
## Enterprise Role-Based Architecture & Mobile Upgrade Guide

Welcome to the updated documentation for **NumiIT**. This guide outlines how to run the application, provides test and administrator credentials, and details the comprehensive architecture upgrades delivered across all 6 phases.

---

## 🔑 Credentials for Test Users & Administrators

NumiIT implements **Role-Based Access Control (RBAC)** separating institutional administrators from research users.

### 1. Institutional Administrator Accounts
The backend automatically provisions two initial administrators upon startup if they do not already exist.

| Account | Email | Mobile Number | Password | Role | Permissions |
|---|---|---|---|---|---|
| **Admin 1** | `admin1@numiit.org` | `+919000000001` | `AdminPass123!` | `admin` | Global scan audit (`/scans/all`), User management & role promotion, Backend server health & diagnostics, Isolated storage metrics |
| **Admin 2** | `admin2@numiit.org` | `+919000000002` | `AdminPass123!` | `admin` | Full administrator privileges, Role modification, System administration |

> **Security Safeguards:** The platform enforces strict safeguards preventing self-demotion of administrative accounts and guarantees that the number of active admins cannot drop below 2.

### 2. Standard Research User Accounts (Mobile OTP)
Standard users register using an international or 10-digit Indian mobile number with two-step cryptographic OTP verification.

| Identifier | Format Example | Default Demo OTP | Role | Permissions |
|---|---|---|---|---|
| **Mobile Number** | `9876543210` or `+919876543210` | Displayed on-screen (e.g. `123456`) | `user` | Personal coin scanning, Private scan history, User profile management |
| **Password** | Min. 6 characters (e.g. `UserPass123!`) | — | — | — |

* **Development Demo Notice:** In development mode, the backend generates an active 6-digit OTP code, logs it to the terminal, and returns it in the API response. The mobile frontend displays a prominent demo alert banner with a **One-Tap Auto-Fill** button for rapid testing.
* **Unified Login:** Returning users can sign in using **either** their registered mobile number or email address with their password.

---

## 🚀 Step-by-Step Guide: How to Run the Project

### Prerequisites
* **Python 3.11+** (for FastAPI backend and ML inference engines).
* **Flutter SDK 3.24+** (Dart 3.5+). Ensure `flutter` is added to your system `PATH`.
* **PostgreSQL** (Optional; SQLite is used automatically as the zero-config fallback database `numiit.db`).

---

### Step 1: Start the FastAPI Backend Server

1. Open a terminal in the project root directory:
   ```bash
   cd backend
   ```
2. Activate your virtual environment:
   ```bash
   # Windows (PowerShell):
   .\.venv\Scripts\activate

   # macOS / Linux:
   source .venv/bin/activate
   ```
3. Install required dependencies (if not already installed):
   ```bash
   pip install -r requirements.txt
   pip install ultralytics torch torchvision
   ```
4. Start the FastAPI server:
   ```bash
   uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
   ```
   *The server starts on `http://localhost:8000`. Leave this terminal open.*
   *Interactive API documentation is accessible at `http://localhost:8000/docs`.*

Alternatively, from the project root you can simply run:
```bash
python run.py backend
```

---

### Step 2: Run the Frontend Application

Open a **new terminal window** in the project root.

#### A. Web Browser (Chrome / Edge)
```bash
cd frontend
flutter pub get
flutter gen-l10n
flutter run -d chrome
```
*Or using the runner script:*
```bash
python run.py frontend chrome
```

#### B. Physical Android Phone (Recommended for Camera Scanning)
1. Enable **Developer Options** and turn on **USB Debugging** on your Android device.
2. Connect your phone to your PC via a USB cable.
3. Verify connection:
   ```bash
   adb devices
   ```
4. Run the app:
   ```bash
   cd frontend
   flutter run
   ```
   *(Select your connected Android phone when prompted).*

#### C. Windows Desktop Native
```bash
cd frontend
flutter run -d windows
```

#### D. Building a Standalone Release APK
To build an Android APK that can be installed on any device without a computer:
```bash
cd frontend
flutter build apk --release
```
The output file will be generated at:
`frontend/build/app/outputs/flutter-apk/app-release.apk`

Install it directly via USB:
```bash
adb install frontend/build/app/outputs/flutter-apk/app-release.apk
```

---

## 🏛️ Comprehensive Breakdown of the 6 Upgrade Phases

The codebase has undergone an end-to-end upgrade implementing role-based authentication, user data isolation, storage hygiene, and security safeguards across 6 systematic phases:

```
┌────────────────────────────────────────────────────────────────────────┐
│                        NumiIT Upgrade Roadmap                          │
└────────────────────────────────────────────────────────────────────────┘
  Phase 1: Database Schema Expansion, Storage Isolation & Admin Setup
     │
  Phase 2: Mobile Authentication Engine, Cryptographic OTP & Safe Health API
     │
  Phase 3: Frontend Secure Storage, Session Persistence & Auth Services
     │
  Phase 4: Mobile Application Registration & Sign-In UI Overhaul
     │
  Phase 5: Navigation Guards, Route Protection & Role-Based UI
     │
  Phase 6: Multi-User Isolation Verification, Quarantine Hygiene & Regressions
```

---

### 🔹 Phase 1: Database Schema Expansion, Storage Isolation & Admin Provisioning
* **Database Schema Migration**: Added `mobile_number` (`VARCHAR(20)`, unique, indexed) to the `users` table and `user_id` foreign key referencing `users.id` on the `scans` table. Included dynamic startup self-patching for existing SQLite and PostgreSQL tables.
* **Initial Administrator Provisioning**: Automated provisioning of two initial institutional admins (`admin1@numiit.org` and `admin2@numiit.org`) on application startup.
* **User-Isolated Storage Hierarchy**: Built a structured storage model where all scan files, thumbnails, and model outputs are stored under:
  ```
  backend/uploads/users/{user_id}/scans/{scan_id}/
  ```
* **Legacy Quarantine**: Automated quarantine routine that relocates legacy loose files in `uploads/` into `backend/uploads/legacy_quarantine/`, preventing direct access.
* **Scan Ownership Enforcement**: Removed placeholder scan leaks (`Scan.id <= 3`). Enforced strict ownership checks on listing, detail queries, file streaming (`/files/{user_id}/{scan_id}/{filename}`), and scan deletion.
* **Admin Role Safeguards**: Added validation in user update endpoints preventing admins from self-demoting or reducing the total admin count below two.

---

### 🔹 Phase 2: Mobile Authentication Engine, Cryptographic OTP & Safe Health API
* **E.164 Phone Normalization**: Implemented `normalize_mobile` supporting standard 10-digit Indian numbers (`9876543210` → `+919876543210`) as well as international formats.
* **Cryptographic 6-Digit OTP Generator**:
  - Secure random 6-digit OTP generation with a 5-minute Time-To-Live (TTL).
  - 60-second cooldown rate-limiting preventing OTP dispatch spam (`HTTP 429 Too Many Requests`).
  - Strict 3-attempt lockout per OTP session with replay protection.
  - Signed, short-lived verification tokens issued upon successful OTP verification.
* **Session Revocation Blacklist**: Built an in-memory token revocation service (`POST /api/v1/auth/logout`) that immediately invalidates tokens.
* **Safe Health API Splitting**:
  - `GET /api/v1/health`: Lightweight public ping returning `{"status": "ok"}` with zero internal paths, storage metrics, or credential leaks.
  - `GET /api/v1/admin/diagnostics`: Dedicated administrator-only diagnostics endpoint exposing system environment, storage statistics, and ML model statuses.

---

### 🔹 Phase 3: Frontend Secure Storage, Session Persistence & Auth Services
* **Secure Storage Integration**: Added `flutter_secure_storage: ^9.2.2` with platform-specific fallbacks (`SecureStorageService`).
* **JWT Interceptor (`DioClient`)**: Configured an automatic Dio interceptor that injects the persisted JWT Bearer token into every outgoing API request.
* **Mobile Authentication API Client**: Extended `ApiService` with dedicated methods: `sendOtp()`, `verifyOtp()`, `registerWithMobile()`, `loginWithMobile()`, `logout()`, and `getAdminDiagnostics()`.
* **State Management (`AuthProvider`)**: Enhanced `AuthState` with `internalUserId`, `mobileNumber`, `verificationToken`, and `role`. Integrated startup session validation against `GET /api/v1/users/me` to ensure revoked or expired tokens are cleaned up automatically.

---

### 🔹 Phase 4: Mobile Application Registration & Sign-In UI Overhaul
* **Unified Sign-In Interface ([auth_screen.dart](file:///d:/College/NumiIT/frontend/lib/features/auth/auth_screen.dart))**:
  - Single unified input accepting either Mobile Number or Email.
  - Real-time input detection (routes to `loginWithMobile` or standard `login`).
  - Secure password field with show/hide toggle.
  - **Removed Guest Bypass**: Completely removed unauthenticated "Continue as Guest" links, guaranteeing that the camera, recognition pipeline, and scan history remain inaccessible without valid credentials.
* **Two-Step Mobile Registration**:
  - **Step 1 (Details)**: Full Name, Mobile Number (`+91` format), Optional Email, Password, and Confirm Password.
  - **Step 2 (OTP Interface)**: Partially masked destination number (`+91 98*****210`), 6-digit OTP entry with letter spacing, 60-second countdown timer with disabled resend button during cooldown, and a development banner with a **One-Tap Auto-Fill** button.

---

### 🔹 Phase 5: Navigation Guards, Route Protection & Role-Based UI
* **GoRouter Route Guards ([app.dart](file:///d:/College/NumiIT/frontend/lib/app.dart))**:
  - Attached `AuthRouterListenable` to GoRouter `refreshListenable`.
  - Redirects any unauthenticated attempt to access `/camera`, `/history`, `/detection`, `/result`, `/settings`, or `/profile` straight to `/login`.
  - Automatically redirects authenticated users away from `/login` to `/home`.
  - Added role protection preventing ordinary users from accessing `/admin-dashboard`.
* **Navigation Drawer ([app_drawer.dart](file:///d:/College/NumiIT/frontend/lib/shared/widgets/app_drawer.dart))**:
  - Displays avatar with user initials, masked mobile number or email, and visual role badges (`Admin` with security shield vs `Researcher / User` with scholar icon).
  - Conditionally renders an **Admin Console** link exclusively for administrators.
  - Prominent **Log Out** button that invalidates the session on the server, purges secure storage, and navigates to `/login`.
* **Header Telemetry Guard ([app_header.dart](file:///d:/College/NumiIT/frontend/lib/shared/widgets/app_header.dart))**:
  - Restricted the backend connectivity status indicator (`Online` / `Offline`) strictly to Admin users (`if (auth.isAdmin)`).
* **Settings Screen Role-Based Access Control ([settings_screen.dart](file:///d:/College/NumiIT/frontend/lib/features/settings/settings_screen.dart))**:
  - **Ordinary User View**: Profile card with role tag, language selector, theme controls, local scan storage, app version, and research credits. **Zero** server IP inputs, **zero** latency monitors, and **zero** health check controls.
  - **Admin View**: All user settings plus a dedicated **System Administration** section: server IP configuration dialog, live server status indicator with manual test refresh, ML model metadata, CSV/JSON scan exports, and Admin Console shortcut.
* **Admin Console Diagnostics ([admin_dashboard_screen.dart](file:///d:/College/NumiIT/frontend/lib/features/profile/admin_dashboard_screen.dart))**:
  - Added a dedicated 3rd tab: **Diagnostics**, providing real-time insight into database counts, user-isolated folder sizes, quarantined files, and ML model statuses.

---

### 🔹 Phase 6: Multi-User Isolation Verification, Quarantine Hygiene & Regressions
* **Automated Multi-User Isolation Tests**:
  - Verified User A's uploaded scans and file paths are strictly invisible to User B.
  - Verified cross-user scan detail queries, file streaming, and deletion requests return `403 Forbidden` / `404 Not Found`.
  - Verified Admin global query (`GET /api/v1/scans/all`) can view scans across all users.
* **Full Test Suite & Health**:
  - Backend automated unit and integration tests: **19/19 passing**.
  - Flutter static analysis: **0 compilation errors** across the mobile and web application.
  - ML inference pipelines (`runs_coins_final`, `runs_characters`, `coins_classification`) remain 100% operational with backward compatibility.

---

## 🔌 API Route Reference

| Method | Endpoint | Access Level | Description |
|---|---|---|---|
| `GET` | `/api/v1/health` | Public | Lightweight health ping (`{"status": "ok"}`) |
| `POST` | `/api/v1/auth/otp/send` | Public | Dispatch demo 6-digit OTP with 60s cooldown |
| `POST` | `/api/v1/auth/otp/verify` | Public | Verify OTP code & receive verification token |
| `POST` | `/api/v1/auth/register-mobile` | Public | Complete user registration with verified mobile token |
| `POST` | `/api/v1/auth/login-mobile` | Public | Sign in using mobile number and password |
| `POST` | `/api/v1/auth/login` | Public | Sign in using email address and password |
| `POST` | `/api/v1/auth/logout` | Authenticated | Revoke JWT session token |
| `GET` | `/api/v1/users/me` | Authenticated | Retrieve current user profile and role |
| `GET` | `/api/v1/users/` | Admin Only | List all registered users across the platform |
| `PUT` | `/api/v1/users/{id}/role` | Admin Only | Promote or demote user roles (with admin safeguards) |
| `DELETE` | `/api/v1/users/{id}` | Admin Only | Permanently delete a user account |
| `POST` | `/api/v1/uploads` | Authenticated | Upload coin image to user-isolated folder & trigger ML |
| `GET` | `/api/v1/scans` | Authenticated | Retrieve isolated scans belonging to the calling user |
| `POST` | `/api/v1/scans` | Authenticated | Save coin scan results and inscription metadata |
| `GET` | `/api/v1/scans/{id}` | Owner or Admin | Retrieve single scan details |
| `DELETE` | `/api/v1/scans/{id}` | Owner or Admin | Delete scan record and clean up associated files |
| `GET` | `/api/v1/scans/all` | Admin Only | Global scan audit list across all platform users |
| `GET` | `/api/v1/scans/files/{u_id}/{s_id}/{file}` | Owner or Admin | Stream isolated scan images with path traversal protection |
| `GET` | `/api/v1/admin/diagnostics` | Admin Only | Full system telemetry, storage breakdown & ML health |

---

## 📂 Project Directory Structure

```text
NumiIT/
├── backend/
│   ├── app/
│   │   ├── api/
│   │   │   ├── deps.py               # Auth dependency injection & token verification
│   │   │   └── v1/routes/
│   │   │       ├── auth.py           # Mobile OTP & password authentication routes
│   │   │       ├── health.py         # Public ping & Admin diagnostics endpoints
│   │   │       ├── scans.py          # Isolated scan CRUD & owner-verified file streaming
│   │   │       ├── uploads.py        # Isolated file upload & ML pipeline dispatch
│   │   │       └── users.py          # User management & admin role controls
│   │   ├── core/
│   │   │   ├── config.py             # Provisioning configuration & secrets
│   │   │   ├── otp.py                # Cryptographic OTP service & blacklist
│   │   │   ├── security.py           # JWT generation & bcrypt hashing
│   │   │   └── storage.py            # User storage isolation & quarantine manager
│   │   ├── models/                   # SQLAlchemy ORM models (User, Scan)
│   │   ├── schemas/                  # Pydantic validation schemas
│   │   └── main.py                   # FastAPI initialization & schema auto-patching
│   ├── uploads/
│   │   ├── users/                    # Isolated user storage (uploads/users/{id}/scans/{id}/)
│   │   └── legacy_quarantine/        # Quarantined unisolated legacy scan files
│   └── requirements.txt
├── frontend/
│   ├── lib/
│   │   ├── app.dart                  # GoRouter auth guards & AppLayoutShell
│   │   ├── core/
│   │   │   ├── providers/            # Riverpod providers (authProvider, settingsProvider)
│   │   │   └── services/             # SecureStorageService, DioClient, ApiService
│   │   ├── features/
│   │   │   ├── auth/                 # Overhauled mobile-first AuthScreen
│   │   │   ├── camera/               # Coin capture & overlay grid
│   │   │   ├── detection/            # Inscription detection & paired views
│   │   │   ├── history/              # Isolated scan history list
│   │   │   ├── profile/              # ProfileScreen & AdminDashboardScreen
│   │   │   └── settings/             # Role-conditioned SettingsScreen
│   │   └── shared/widgets/           # AppHeader (Admin pill) & AppNavigationDrawer (Role badge)
│   └── pubspec.yaml                  # Flutter dependencies (flutter_secure_storage, riverpod, dio)
├── .gitignore                        # Git ignore rules (uploads runtime, test suites, build outputs)
├── run.py                            # Unified CLI runner for backend and frontend
├── README.md                         # Original repository README
└── NEW_README.md                     # New comprehensive upgrade guide & credentials
```

---

*NumiIT Version 2.0.0 – Enterprise Role-Based Architecture & Mobile Upgrade.*
