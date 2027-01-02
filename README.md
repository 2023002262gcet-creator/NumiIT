# NumiIT — User, Admin & Developer Manual

AI-powered ancient Indian coin inscription recognition (**Western Kshatrapas, Brahmi script**) for **Android, iOS, Web, and Desktop**.

> **Important Scope Notice (Read First)**
> - **Single-side coin scanner:** works properly **only on Rudrasena coins** (Western Kshatrapas, Brahmi inscriptions).
> - **Two-sided scanner:** covers other Western Kshatrapa rulers, but several rulers still lack enough sample coins — results for other eras or rulers may be inaccurate or unconfirmed.
> - **Encyclopedia:** other scripts/dynasties are shown for historical reference only.

---

## Quick Links
- [1. User Manual](#1-user-manual) — how to scan coins and read results
- [2. Administrative Manual](#2-administrative-manual) — Admin Console, Contabo deployment & troubleshooting
- [3. Developer / Coder Manual](#3-developer--coder-manual) — start locally, ML pipeline, API & APK builds

---

## 1. User Manual

### Getting Started
1. Install the app (**Android APK**) or open the web build.
2. Create an account with **Email + Password** (optional mobile number) or sign in with **Google**.
3. You stay signed in automatically — the app logs out only if **unused for 5 full days** (or when you tap **Log Out**).

### How to Scan a Coin
1. Tap **Scan** (camera) or **Gallery Import**.
2. Choose a mode:
   - **Coin Recognition (Single-Side):** best for **Rudrasena** reverse legends (clear Brahmi text around the edge).
   - **Brahmi Character Recognition:** detects individual Brahmi letters/glyphs on inscriptions.
   - **Two-Sided Attribution:** upload both **Obverse (portrait)** and **Reverse (legend)** for ruler identification.
3. Wait for the **Analysis** screen to finish (`Preprocess → Classify → OCR`), then tap **View Result / Translate**.

### Tips for Clearer Results
- Place the coin on a **plain dark background**.
- Use **even lighting** with no sharp glare.
- Fill the frame and keep the camera steady/focused on the edge inscription.

### How to Read Results
| Result Shown | What It Means |
|---|---|
| **Verified Ruler Attribution** | Both similarity checks and minimum confidence passed. Check father's name, dynasty, legend, and translation. |
| **No Matching Ruler Confirmed / Unverified** | The image did not pass certainty checks. NumiIT avoids guessing a wrong king. |
| **Candidate Ruler List** | Relative model scores for reference only — **not** a confirmed ruler when marked unverified. *(0% matches are hidden.)* |
| **Detected Script (`Brahmi`)** | Visible script glyphs found on the coin even if a specific king could not be confirmed. |
| **History & Notes** | All scans save automatically. Reopen from **History**, star favorites, add researcher notes, or export CSV/JSON. |

---

## 2. Administrative Manual

### In-App Admin Console
Sign in as an **admin**, then go to **Settings → System Administration → Admin Console**.

| Control | Purpose |
|---|---|
| **Users tab** | View all accounts, change roles (`user` ↔ `admin`), or delete users (+ their stored files). |
| **Scans tab** | View/delete scans across all users (automatically opens paired scans in Two-Sided view). |
| **Diagnostics tab** | Inspect ML library status (`cv2`, `torch`, `ultralytics`, `Levenshtein`), DB counts, storage size, and loaded models. |
| **Confidence Thresholds** | Set live minimum confidence for **Coin** and **Two-Sided** matching (`5%–95%`, recommended default: **`40%`**). Admin-only. |
| **Backend Server Address** | Change the API URL in **Settings** (admin-only) without rebuilding the APK. |

### Production Deployment (Contabo / Docker)
**First-time setup:**
1. Clone the repo:
   ```bash
   git clone https://github.com/2023002262gcet-creator/NumiIT.git
   cd NumiIT/backend
   ```
2. Create `.env` from the template:
   ```bash
   cp .env.example .env
   ```
   Required values in `backend/.env`:
   ```env
   ENVIRONMENT=production
   SECRET_KEY=<strong-random-32+-char-secret>
   DATABASE_URL=postgresql+psycopg://USER:PASS@HOST:5432/numiit
   CORS_ORIGINS=https://your-frontend-domain
   ACCESS_TOKEN_EXPIRE_MINUTES=7200
   ```
3. Run migrations and start containers:
   ```bash
   alembic upgrade head
   docker compose up -d --build
   ```
4. Provision admin accounts once (reads `ADMIN_1_*` / `ADMIN_2_*` from `.env`):
   ```bash
   docker compose exec api python -m app.cli.provision_admins
   ```
5. Verify uptime:
   ```bash
   curl http://<SERVER>:8000/api/v1/health
   # Expected: {"status":"ok"}
   ```

**Updating an existing Contabo server:**
```bash
git pull origin main
cd backend
docker compose up -d --build
alembic upgrade head
```
*(Always use `--build`, not just `restart`, so updated code is loaded.)*

### Pre-Launch Security Checklist
- [ ] Enable **HTTPS** (Caddy/Nginx + Let's Encrypt) in front of port `8000` and rebuild APK with `https://...`.
- [ ] Set a strong random `SECRET_KEY` (32+ chars) and `ACCESS_TOKEN_EXPIRE_MINUTES=7200` (5 days).
- [ ] Confirm **Admin Console** thresholds match your target (default `40%`).
- [ ] Keep `backend/.env` and `backend/uploads/` out of Git (already gitignored).
- [ ] Back up PostgreSQL before running migrations.

### Quick Troubleshooting
| Problem | Fix |
|---|---|
| Users logged out after ~1 hour | Set `ACCESS_TOKEN_EXPIRE_MINUTES=7200` in `backend/.env` and run `docker compose up -d --build`. |
| Saved Two-Sided scans open wrong view | Redeploy backend (`git pull` + `docker compose up -d --build`) so `recognition_output` is served. |
| Status pill shows **Offline** | Check `/api/v1/health`, port `8000` firewall, and Settings → Backend Server Address. |
| Server won't start (`SECRET_KEY`) | Replace the default `SECRET_KEY` in `backend/.env` with a random 32+ char value. |
| `adb` not found / device offline | Add Android `platform-tools` to `PATH`, re-enable USB debugging, run `adb kill-server && adb start-server`. |

---

## 3. Developer / Coder Manual

### Tech Stack
- **Frontend:** Flutter (Dart), Riverpod, Dio, GoRouter, SQLite (`sqflite` / `sqflite_common_ffi` on Desktop)
- **Backend:** FastAPI (Python 3.11), SQLAlchemy 2, Alembic, PostgreSQL (prod) / SQLite (dev)
- **ML:** PyTorch, torchvision (ResNet-18 + ArcFace), Ultralytics YOLO11, OpenCV, Levenshtein
- **Auth:** JWT (`python-jose`, HS256, 5-day sliding refresh) + `bcrypt` + Google SSO

### Start Project Locally
1. **Prerequisites:** Python 3.11+, Flutter SDK, Git (and PostgreSQL for prod parity).
2. **One-time setup:**
   ```bash
   python run.py setup
   cd backend && .\.venv\Scripts\activate  # Mac/Linux: source .venv/bin/activate
   pip install ultralytics torch torchvision
   ```
3. **Start backend (Terminal 1):**
   ```bash
   python run.py backend
   ```
   *(API runs at `http://localhost:8000/api/v1`, docs at `http://localhost:8000/docs`.)*
4. **Start frontend (Terminal 2):**
   ```bash
   cd frontend
   flutter pub get
   flutter run                   # Android / connected device
   # OR: python run.py frontend chrome   (Web, gallery upload only)
   # OR: python run.py frontend windows  (Windows Desktop)
   ```

### Run Tests & Checks
```bash
# Backend
cd backend && python -m pytest -v

# Frontend
cd frontend && flutter analyze && flutter test
```

### Build Release APK
```bash
cd frontend
flutter build apk --release --dart-define=NUMIIT_API_BASE_URL=https://<YOUR_DOMAIN_OR_IP>:8000/api/v1
```
Output: `frontend/build/app/outputs/flutter-apk/app-release.apk`  
USB install: `adb install build/app/outputs/flutter-apk/app-release.apk`

### ML Pipeline Summary (3 Models)
| Mode | Model & Weights | How It Works |
|---|---|---|
| **Coin (`mode=coin`)** | `runs_coins_final/.../weights/best.pt` (YOLO11m-seg) | 4-angle TTA (`0/90/180/270°`), cross-class NMS, circular clockwise sorting, title-stripped legend matching against `KNOWN_LEGENDS`, returns real candidate scores + detected `script`. |
| **Character (`mode=character`)** | `runs_characters/.../weights/best.pt` (YOLO11s-seg) | Detects individual Brahmi glyphs, maps Unicode/IAST/font glyph, returns bounding boxes & confidence. |
| **Two-Sided (`mode=paired`)** | `coins_classification/` (dual-stream ArcFace + ResNet-18: `joint_siamese_224/288`, `legend_model`, `face_model` + `cached_embeddings.pt`) | CLAHE + ring crop, ensemble probabilities (`T=4.0`), cosine/k-NN OOD rejection gate, optional genealogical disambiguation (`use_genealogy`). |

> **Do NOT delete `backend/coins_classification/*.part1` or `*.part2`.** Large `.pth` files are gitignored; fresh clones and Docker builds reassemble `joint_siamese_224.pth` and `joint_siamese_288.pth` from those parts.

### API Endpoints
| Method | Endpoint | Auth | Purpose |
|---|---|---|---|
| `GET` | `/api/v1/health` | Public | Lightweight uptime ping |
| `POST` | `/api/v1/auth/register` | Public | Create `user` account |
| `POST` | `/api/v1/auth/login` | Public | Email/password login → JWT |
| `POST` | `/api/v1/auth/login-mobile` | Public | Mobile/password login → JWT |
| `POST` | `/api/v1/auth/sso/google` | Public | Google ID-token login → JWT |
| `POST` | `/api/v1/auth/refresh` | Bearer | Issue fresh 5-day JWT |
| `POST` | `/api/v1/auth/logout` | Optional Bearer | Revoke valid JWT |
| `GET` | `/api/v1/users/me` | Bearer | Current user profile |
| `POST` | `/api/v1/uploads` | Bearer | Upload & run ML (`mode=coin\|character\|paired`, `use_genealogy`) |
| `POST` | `/api/v1/analyze-character` | Bearer | Dedicated Brahmi character endpoint |
| `GET/POST` | `/api/v1/scans` | Bearer | List / save owned scans (incl. `recognition_output`) |
| `GET/PUT/DELETE` | `/api/v1/scans/{id}` | Bearer | Read / update / delete owned scan |
| `GET` | `/api/v1/scans/files/{uid}/{sid}/{file}` | Bearer | Owner/admin-only image stream (`nosniff`) |
| `GET` | `/api/v1/users` | **Admin** | List all users |
| `PUT` | `/api/v1/users/{id}/role` | **Admin** | Update user role |
| `DELETE` | `/api/v1/users/{id}` | **Admin** | Delete user + files |
| `GET` | `/api/v1/scans/all` | **Admin** | List all scans |
| `GET` | `/api/v1/settings/thresholds` | **Admin** | Read live confidence thresholds |
| `PUT` | `/api/v1/admin/thresholds` | **Admin** | Update live confidence thresholds |
| `GET` | `/api/v1/admin/diagnostics` | **Admin** | Server, DB, storage & model status |

### Folder Structure
```text
NumiIT/
├── backend/
│   ├── alembic/              # DB migrations
│   ├── app/
│   │   ├── api/v1/routes/    # auth, health, scans, uploads, analyze_character, users
│   │   ├── cli/              # provision_admins.py
│   │   ├── core/             # config, security, auth_state, app_settings, storage
│   │   ├── db/               # SQLAlchemy base + session
│   │   ├── models/           # User, Scan, AppSetting, RevokedToken, OAuthState
│   │   ├── schemas/          # Pydantic request/response schemas
│   │   └── services/         # ml_inference, coin_classifier, coin_classifier_paired
│   ├── coins_classification/ # Dual-stream checkpoints + cached embeddings
│   ├── runs_characters/      # Brahmi character YOLO weights (best.pt)
│   ├── runs_coins_final/     # Coin segmentation YOLO weights (best.pt)
│   ├── tests/                # Pytest suite (26/26 passing)
│   └── Dockerfile / docker-compose.yml / .env.example / requirements.txt
├── docs/                     # Technical & architecture reports (incl. PDF)
├── frontend/
│   ├── android/ ios/ linux/ macos/ web/ windows/
│   ├── assets/fonts/kshatrapa.ttf
│   ├── lib/
│   │   ├── core/             # constants, data, database, models, providers, services, utils
│   │   ├── features/         # auth, camera, detection, encyclopedia, history, home, profile, result, settings, splash, statistics
│   │   ├── l10n/             # English, Hindi, Gujarati
│   │   └── shared/           # reusable widgets & cross-platform utils
│   └── test/                 # Flutter widget tests
├── DEPLOYMENT.md / HANDOVER.md / run.py
```

### Platform Parity Note
- **Android / iOS:** Full camera + gallery + SQLite v5 local cache.
- **Web / Desktop:** Gallery upload fallback (no browser camera); Web uses in-memory fallback alongside the backend API.
- **Web builds on Flutter 3.47+:** Upgrade `camera_web` to `0.3.6+` if `dart2js` reports a `@JS` annotation error in `camera_web 0.3.5+3`.

---

*Further reading: [DEPLOYMENT.md](DEPLOYMENT.md) · [HANDOVER.md](HANDOVER.md) · `docs/NumiIT_Architecture_and_ML_Pipeline_Report.pdf`*
