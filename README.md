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

## Prerequisites & Setup (Do this first!)

Before running the app, you need to set up the environment.

### 1. Base Requirements
* **Python 3.11+**: Required for the FastAPI backend and AI model.
* **Flutter SDK**: Required for building and running the mobile/web frontend.
* **PostgreSQL**: Required for the database.

### 2. Database Setup
Ensure the PostgreSQL service is running on `localhost:5432` with a database named `numiit`.
* **On Windows**: Start it via Services (`services.msc`) or command line: `net start postgresql-x64-15` (version number may vary).
* **Create the database**:
  ```bash
  psql -U postgres -c "CREATE DATABASE numiit;"
  ```

### 3. One-Time Installation
Run the setup script to automatically create the Python virtual environment and install base dependencies.
```bash
python run.py setup
```

### 4. Machine Learning Dependencies
The ML dependencies (PyTorch, Ultralytics) are large and must be installed manually into the backend's virtual environment for the AI models to work properly.
```bash
cd backend
.\.venv\Scripts\activate  # (or source .venv/bin/activate on Mac/Linux)
pip install ultralytics torch torchvision
cd ..
```

## How to Run NumiIT (Choose your platform)

### 1. Locally Running on Device (Windows / Web)
Great for quick development and testing directly on your computer.

1. **Start the Backend Server:**
   ```bash
   python run.py backend
   ```
2. **Start the Frontend (in a new terminal):**
   - For **Web**: `python run.py frontend chrome` 
     *(Note: If you face Cross-Origin (CORS) issues in Chrome, ensure your backend is running at the correct IP/Port defined in your environment configs).*
   - For **Windows Desktop**: `python run.py frontend windows`

### 2. GitHub Codespaces Run
When running in cloud environments like Codespaces, the easiest way is to use the web build.

1. **Build the Web Frontend:**
   ```bash
   python run.py build-web
   ```
2. **Start the Backend Server:**
   ```bash
   python run.py backend
   ```
3. **Access the App:** The FastAPI server automatically serves the Flutter web build. Simply forward port `8000` in Codespaces and click the provided browser link.

### 3. Android Device Run (Native Android via Antigravity IDE)
If you opened this repository inside the Antigravity IDE, you can build and run the native Android application directly onto your physical phone from within the IDE!

1. **Connect your Android phone**:
   - **Via USB Cable**: Connect your phone to your computer via a data USB cable.
   - **Via Wireless (Wi-Fi Debugging)**: Ensure both PC and phone are on the same Wi-Fi network. Pair your device in Android Studio or via terminal (`adb pair <IP>:<PORT>`) and connect via `adb connect <IP>:<PORT>`.
2. Enable **USB Debugging** (or Wireless Debugging) in your phone's Developer Options and allow the connection prompt on your phone screen.
3. **The Magic Way:** Simply ask the Antigravity AI assistant: *"Run this project natively on my Android"*. It will automatically compile the native Android app and launch it on your connected device.
4. **The Manual Way (via Antigravity Terminal):**
   - Open the **integrated terminal** in Antigravity.
   - Start the backend server: `python run.py backend`
   - Open a second terminal tab and start the native Android build: `python run.py frontend android`
     *(If the app fails to connect to the backend over Wi-Fi, force the backend IP using `python run.py frontend android --ip <YOUR_PC_IP>`)*.

### 4. MacBook and iPhone Run (Native iOS via Antigravity IDE)
If you cloned this repository inside the Antigravity IDE on a MacBook, you can build and run the native iOS application directly onto your physical iPhone from within the IDE!

1. Connect your iPhone to your MacBook via USB and trust the computer.
2. **The Magic Way:** Simply ask the Antigravity AI assistant: *"Run this project natively on my iPhone"*. It will automatically compile the native iOS app and launch it on your connected device.
3. **The Manual Way (via Antigravity Terminal):**
   - Open the **integrated terminal** in Antigravity.
   - Start the backend server: `python run.py backend`
   - Open a second terminal tab and start the native iOS build: `python run.py frontend ios`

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

## Database Configuration

Edit `backend/.env` to change the PostgreSQL connection:

```env
DATABASE_URL=postgresql+psycopg://postgres:postgres@localhost:5432/numiit
SECRET_KEY=your-secret-key-here
```
