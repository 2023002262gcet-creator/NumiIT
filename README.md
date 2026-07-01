# NumiIT

**AI‑powered ancient Indian coin inscription recognition**

NumiIT lets you scan ancient Indian coins, detects the script (Brahmi, Kharoshthi, Persian, etc.), transliterates the inscription, and provides an English translation, identifying the dynasty and era. The app works natively on Android, iOS, Windows, and the Web.

---

## 📦 Tech Stack

| Layer    | Technology                                      |
| -------- | ----------------------------------------------- |
| Frontend | Flutter (Dart) — Android, iOS, Web, Desktop     |
| Backend  | FastAPI (Python 3.11) — REST API                 |
| Database | PostgreSQL + SQLAlchemy 2 + Alembic              |
| Auth     | JWT (python-jose) + bcrypt password hashing      |
| State    | Riverpod (Flutter) + Dio HTTP client             |

---

## 🛠 Prerequisites

Before running the app, you need to set up the development environment.

| Platform | Requirement |
|----------|-------------|
| **Windows** | 1. Administrator rights<br>2. PowerShell or CMD<br>3. Stable internet connection |
| **macOS** (for iOS) | 1. macOS 12+<br>2. Xcode 15+ (App Store)<br>3. Ruby (for CocoaPods) |

### 1. Install Base Requirements
* **Python 3.11+**: Required for the FastAPI backend and AI model.
* **Flutter SDK**: Required for building and running the mobile/web frontend.
  - Download the stable Flutter SDK: [Windows](https://flutter.dev/docs/get-started/install/windows) / [macOS](https://flutter.dev/docs/get-started/install/macos).
  - Extract and add `flutter/bin` to your **PATH**.
  - Verify your installation by running `flutter doctor` in a new terminal and resolving any issues.
  - Accept Android licenses: `flutter doctor --android-licenses`
* **PostgreSQL**: Required for the backend database.

### 2. Database Setup (PostgreSQL)
Ensure the PostgreSQL service is running on `localhost:5432` with a database named `numiit`.
* **On Windows**: Start it via Services (`services.msc`) or command line: `net start postgresql-x64-15` (version number may vary).
* **Create the database**:
  ```bash
  psql -U postgres -c "CREATE DATABASE numiit;"
  ```

---

## ⚙️ Project Setup

### 1. One-Time Installation
Run the included python setup script to automatically create the Python virtual environment and install base dependencies, or run the standard Flutter setup commands.

**The Automated Way:**
```bash
python run.py setup
```
**The Manual Way:**
```bash
# Install Dart/Flutter dependencies
flutter pub get
# Generate localisation files (the project uses flutter_gen for l10n)
flutter gen-l10n
```

### 2. Machine Learning Dependencies
The ML dependencies (PyTorch, Ultralytics) are large and must be installed manually into the backend's virtual environment for the AI models to work properly.
```bash
cd backend
.\.venv\Scripts\activate  # (or source .venv/bin/activate on Mac/Linux)
pip install ultralytics torch torchvision
cd ..
```

---

## 📱 Device Setup

### Set up Android development environment
1. Install **Android Studio** and ensure the **Command‑line tools** and **Android SDK 33+** are installed.
2. Open **Settings → About phone** on your device, tap **Build number** 7 times to enable Developer Options.
3. In **Developer options**, turn on **USB debugging** and (optionally) **Wireless debugging**.

### Set up iOS development environment (macOS only)
1. Install **Xcode** from the App Store.
2. Install CocoaPods: `sudo gem install cocoapods`
3. Enable **Developer mode** on your iPhone (Settings → Privacy & Security → Developer Mode).
4. Connect via USB to trust the Mac.

---

## 🚀 Running the App

### 1. Start the Backend Server
First, you must start the FastAPI backend service:
```bash
python run.py backend
```

### 2. Start the Frontend (Choose Your Platform)

**A. Locally on Windows / Web**
- **Web**: `python run.py frontend chrome` 
  *(Note: The camera is not available in the browser; the UI falls back to Pick from Gallery).*
- **Windows Desktop**: `python run.py frontend windows`

**B. Android Device (Native)**
Connect your phone via USB or Pair via Wi-Fi (`adb pair <IP>:<PORT>` and `adb connect <IP>:<PORT>`).
```bash
flutter run
# Or specify device: flutter run -d <device-id>
```
*(If using the **Antigravity IDE**, open the terminal, start the backend, and run `python run.py frontend android`).*

**C. iPhone / iOS Device (Native via macOS)**
Ensure your iPhone is connected via USB or Network.
```bash
flutter run -d <ios-device-id>
```
*(If using the **Antigravity IDE** on a Mac, open the terminal, start the backend, and run `python run.py frontend ios`).*

**D. GitHub Codespaces**
1. Build Web Frontend: `python run.py build-web`
2. Start Backend: `python run.py backend`
3. The FastAPI server automatically serves the Flutter web build on port 8000.

---

## 📦 Building a Release Package

**Android APK:**
```bash
flutter build apk --release
```
The APK will be at `build/app/outputs/flutter-apk/app-release.apk`. Transfer it to the phone and install (enable *Install unknown apps* if needed).

**iOS (macOS):**
```bash
flutter build ios --release
```
Open the generated Xcode workspace and archive for the App Store or Ad‑hoc distribution.

---

## 🛠 Common Troubleshooting

- **`adb: command not found`** – make sure the Android SDK platform‑tools are in your PATH (`<android‑sdk>/platform-tools`).
- **Device shows as `offline`** – toggle *USB debugging* off/on, or restart adb:
  ```bash
  adb kill-server && adb start-server
  ```
- **Wireless connection fails** – ensure both PC and phone are on the **same Wi‑Fi network** and that no VPN/firewall blocks port **5555**. If the app fails to connect to the backend over Wi-Fi, force the backend IP using `python run.py frontend android --ip <YOUR_PC_IP>`.
- **Flutter doctor shows missing Xcode** – install Xcode and run `sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer`.
- **Dependency version conflicts** – run `flutter pub outdated` and update the packages with `flutter pub upgrade`.
- **Cross-Origin (CORS) issues (Web)** – ensure your backend is running at the correct IP/Port defined in your environment configs.

---

## 📂 Project Structure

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

---

## 🔌 API Endpoints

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

---

## 🗄️ Database Configuration

Edit `backend/.env` to change the PostgreSQL connection:

```env
DATABASE_URL=postgresql+psycopg://postgres:postgres@localhost:5432/numiit
SECRET_KEY=your-secret-key-here
```

---

## 🔐 Permissions (after `flutter create`)

**Android** (`android/app/src/main/AndroidManifest.xml`):
```xml
<uses-permission android:name="android.permission.CAMERA" />
<uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
```

**iOS** (`ios/Runner/Info.plist`):
```xml
<key>NSCameraUsageDescription</key>
<string>NumiIT needs camera access to scan coin inscriptions</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>NumiIT needs photo library access to import coin images</string>
```

---
*Version 1.0.0 – NumiIT*
