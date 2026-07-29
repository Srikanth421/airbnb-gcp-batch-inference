FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

COPY inference/requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir --upgrade pip \
    && pip install --no-cache-dir -r /app/requirements.txt

COPY inference/main.py /app/main.py
COPY artifacts/model_pipeline_v1.joblib /app/artifacts/model_pipeline_v1.joblib
COPY artifacts/model_metadata_v1.json /app/artifacts/model_metadata_v1.json

RUN useradd --create-home --uid 10001 appuser \
    && chown -R appuser:appuser /app
USER appuser

ENTRYPOINT ["python", "/app/main.py"]
