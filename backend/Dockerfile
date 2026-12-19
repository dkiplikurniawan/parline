# ParLine backend image: the FastAPI service, the batch jobs (simulated data + forecasting)
# and the Streamlit dashboard share it. Build from the repository root:
#   docker build -f backend/Dockerfile -t parline-backend .
FROM python:3.15-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# LightGBM needs the OpenMP runtime. forecasting.py stops with install guidance without it.
RUN apt-get update \
    && apt-get install -y --no-install-recommends libgomp1 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /srv/parline
COPY backend/requirements.txt backend/requirements.txt
RUN pip install -r backend/requirements.txt

COPY backend/ backend/
COPY dashboard/ dashboard/
COPY .streamlit/ .streamlit/

RUN useradd --create-home --uid 10001 parline \
    && mkdir -p /data \
    && chown parline:parline /data
USER parline

ENV PARLINE_DB_PATH=/data/parline.duckdb \
    PARLINE_ARTIFACTS_DIR=/data/artifacts
WORKDIR /srv/parline/backend
EXPOSE 8000 8501
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
