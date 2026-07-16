FROM python:3.10-slim

WORKDIR /app

# Install system dependencies required for OpenCV, PostgreSQL, and basic compilation
RUN apt-get update && apt-get install -y \
    libgl1 \
    libglib2.0-0 \
    libsm6 \
    libxext6 \
    libxrender1 \
    libgomp1 \
    libpq-dev \
    gcc \
    && rm -rf /var/lib/apt/lists/*

# Copy backend requirements and install them
COPY backend/requirements.txt .
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt

# Copy the entire workspace (including ML models at the root and backend folder)
COPY . .

# Set working directory to backend folder for running uvicorn and alembic migrations
WORKDIR /app/backend

# Ensure backend folder is in PYTHONPATH so app imports resolve
ENV PYTHONPATH=/app/backend

# Expose standard FastAPI port and Hugging Face default port
EXPOSE 8000
EXPOSE 7860

# Run migrations and start the application dynamically on the cloud port (defaults to 8000)
CMD ["sh", "-c", "alembic upgrade head && uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000}"]
