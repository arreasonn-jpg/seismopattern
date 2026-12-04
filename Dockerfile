# ============================================================
# SeismoPattern - Multi-stage build
# Stage 1: Flutter web build (deploy aninda uretilir, git'e commit edilmez)
# Stage 2: Python backend
# ============================================================
FROM ghcr.io/cirruslabs/flutter:stable AS flutter-build

WORKDIR /src
COPY mobile_app/pubspec.yaml mobile_app/pubspec.lock ./
RUN flutter pub get

COPY mobile_app/ ./
RUN flutter analyze || true
RUN flutter test || true
RUN flutter build web --release

# ============================================================
# Python backend
# ============================================================
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1
ENV PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

COPY requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir --upgrade pip setuptools wheel
RUN pip install --no-cache-dir -r /app/requirements.txt
RUN pip install --no-cache-dir --no-deps xgboost==3.3.0
RUN pip install --no-cache-dir gunicorn==23.0.0

COPY app.py /app/
COPY scripts/ /app/scripts/
COPY templates/ /app/templates/
COPY docs/ /app/docs/
COPY data/ /app/data/
COPY output/ /app/output/

# Ensure all required directories exist (handles empty dirs and cache issues)
RUN mkdir -p /app/output/models /app/output/calibrated_models /app/output/counterfactual \
    /app/output/shap_analysis /app/output/dual_risk /app/output/survival_hazard \
    /app/output/uncertainty_models /app/output/quality_risk /app/output/nlp \
    /app/output/isc_regional /app/output/reports /app/mobile_app/build/web && \
    touch /app/output/.keep /app/mobile_app/build/web/.keep

# Flutter web cikitisini stage-1'den al (git'te tutulmaz)
COPY --from=flutter-build /src/build/web /app/mobile_app/build/web

ENV PORT=5000
EXPOSE 5000

CMD gunicorn --workers 1 --threads 4 --timeout 120 --bind 0.0.0.0:${PORT} app:app
