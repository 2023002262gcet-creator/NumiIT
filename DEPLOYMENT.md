# NumiIT Production Deployment Guide (Contabo Cloud VPS 8 — Ubuntu 24.04 LTS)

## 1. Required VPS Specifications
- **Provider / Tier:** Contabo Cloud VPS 8 (or equivalent)
- **OS:** Ubuntu 24.04 LTS (64-bit)
- **CPU:** 8 AMD EPYC vCPUs (CPU-only inference, no GPU required)
- **RAM:** 23 GiB
- **Disk:** 100+ GB SSD/NVMe (for Docker images, PyTorch CPU libs, model checkpoints, PostgreSQL, and user uploads)

## 2. Ubuntu 24.04 Initial Server Setup & Swap
```bash
sudo apt-get update && sudo apt-get upgrade -y
sudo apt-get install -y git curl openssl ufw ca-certificates gnupg

# Optional 4 GiB swap file as safety buffer
sudo fallocate -l 4G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab

# Firewall: allow SSH, HTTP, HTTPS, and backend port if exposed directly
sudo ufw allow OpenSSH
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw allow 8000/tcp
sudo ufw --force enable
```

## 3. Install Docker & Docker Compose Plugin
```bash
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker $USER
newgrp docker
```

## 4. Clone Repository & Verify Model Assets
```bash
git clone <YOUR_GITHUB_REPO_URL> /opt/numiit
cd /opt/numiit/backend

# Verify required model checkpoints exist:
ls -lh runs_coins_final/segment/brahmi_coins_identification/initial_19_coins/weights/best.pt
ls -lh runs_characters/segment/brahmi_character_handwritten_identification/handwritten_character/weights/best.pt
ls -lh coins_classification/
```
If any model weights are stored outside Git, copy them into `backend/runs_coins_final/...`, `backend/runs_characters/...`, and `backend/coins_classification/` before building.

## 5. Environment Configuration & Secret Generation
```bash
cd /opt/numiit/backend
cp .env.example .env

# Generate strong random secrets:
openssl rand -hex 32   # Use for SECRET_KEY
openssl rand -hex 24   # Use for POSTGRES_PASSWORD
```
Edit `/opt/numiit/backend/.env` and set:
- `ENVIRONMENT=production`
- `POSTGRES_PASSWORD=<generated-db-password>`
- `DATABASE_URL=postgresql+psycopg://numiit:<generated-db-password>@postgres:5432/numiit`
- `SECRET_KEY=<generated-64-char-hex-secret>`
- `CORS_ORIGINS=https://your-frontend-domain.com`
- `ADMIN_1_EMAIL`, `ADMIN_1_MOBILE`, `ADMIN_1_PASSWORD`
- `ADMIN_2_EMAIL`, `ADMIN_2_MOBILE`, `ADMIN_2_PASSWORD`

Lock down `.env` permissions:
```bash
chmod 600 /opt/numiit/backend/.env
```

## 6. Build & Deploy with Docker Compose
```bash
cd /opt/numiit/backend
docker compose build --no-cache
docker compose up -d
```
`docker-compose.yml` starts:
1. `postgres` (`postgres:16-alpine`) on an internal-only Docker network (`numiit_internal`) with persistent volume `postgres_data` (port 5432 is **not** exposed publicly).
2. `backend` (non-root `appuser`), which runs `alembic upgrade head` and starts Uvicorn with 2 workers on port `8000` with persistent volume `uploads_data`.

## 7. Run Migrations Explicitly (if needed)
```bash
cd /opt/numiit/backend
docker compose exec backend alembic upgrade head
```

## 8. One-Time Administrator Provisioning
Admin accounts are **never** auto-reset on startup. Provision the two initial admins once:
```bash
cd /opt/numiit/backend
docker compose exec backend python -m app.cli.provision_admins
```

## 9. Health Verification & Log Inspection
```bash
# Public health check
curl -i http://localhost:8000/health
curl -i http://localhost:8000/api/v1/health

# Container status & logs
docker compose ps
docker compose logs -f --tail=100 backend
docker compose logs -f --tail=50 postgres
```

## 10. Backup & Restore
### PostgreSQL Backup
```bash
mkdir -p /opt/numiit/backups
docker compose -f /opt/numiit/backend/docker-compose.yml exec -T postgres \
  pg_dump -U numiit numiit | gzip > /opt/numiit/backups/numiit_$(date +%F_%H%M).sql.gz
```
### PostgreSQL Restore
```bash
gunzip -c /opt/numiit/backups/numiit_YYYY-MM-DD_HHMM.sql.gz | \
  docker compose -f /opt/numiit/backend/docker-compose.yml exec -T postgres \
  psql -U numiit -d numiit
```
### Uploads Volume Backup
```bash
docker run --rm -v backend_uploads_data:/data -v /opt/numiit/backups:/backup alpine \
  tar czf /backup/uploads_$(date +%F_%H%M).tar.gz -C /data .
```

## 11. Updating from GitHub
```bash
cd /opt/numiit
git pull origin main
cd backend
docker compose build
docker compose up -d
docker compose exec backend alembic upgrade head
curl -f http://localhost:8000/health
```

## 12. Rollback Procedure
```bash
cd /opt/numiit
git log --oneline -n 5
git checkout <PREVIOUS_COMMIT_SHA>
cd backend
docker compose build
docker compose up -d
# If a database migration must be stepped back:
# docker compose exec backend alembic downgrade -1
```
