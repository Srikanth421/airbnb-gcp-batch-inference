#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 PROJECT_ID BUCKET [REGION] [DATASET]"
  exit 1
fi

PROJECT_ID="$1"
BUCKET="$2"
REGION="${3:-northamerica-northeast2}"
DATASET="${4:-model_demo}"
REPOSITORY="${REPOSITORY:-airbnb-inference}"
SERVICE_ACCOUNT_NAME="${SERVICE_ACCOUNT_NAME:-airbnb-inference-job}"
SERVICE_ACCOUNT="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

gcloud config set project "${PROJECT_ID}"

gcloud services enable \
  run.googleapis.com \
  cloudbuild.googleapis.com \
  artifactregistry.googleapis.com \
  bigquery.googleapis.com \
  storage.googleapis.com \
  iam.googleapis.com \
  --project "${PROJECT_ID}"

if ! gcloud storage buckets describe "gs://${BUCKET}" --project "${PROJECT_ID}" >/dev/null 2>&1; then
  gcloud storage buckets create "gs://${BUCKET}" \
    --project "${PROJECT_ID}" \
    --location "${REGION}" \
    --uniform-bucket-level-access
fi

if ! bq show --project_id="${PROJECT_ID}" "${PROJECT_ID}:${DATASET}" >/dev/null 2>&1; then
  bq mk --project_id="${PROJECT_ID}" --dataset --location="${REGION}" \
    "${PROJECT_ID}:${DATASET}"
fi

bq load \
  --project_id="${PROJECT_ID}" \
  --replace \
  --source_format=CSV \
  --skip_leading_rows=1 \
  "${PROJECT_ID}:${DATASET}.airbnb_inference" \
  "${PROJECT_ROOT}/data/airbnb_inference.csv" \
  "${PROJECT_ROOT}/sql/bigquery_schema.json"

if ! gcloud artifacts repositories describe "${REPOSITORY}" \
  --project "${PROJECT_ID}" --location "${REGION}" >/dev/null 2>&1; then
  gcloud artifacts repositories create "${REPOSITORY}" \
    --project "${PROJECT_ID}" \
    --location "${REGION}" \
    --repository-format docker \
    --description "Airbnb classroom inference containers"
fi

if ! gcloud iam service-accounts describe "${SERVICE_ACCOUNT}" \
  --project "${PROJECT_ID}" >/dev/null 2>&1; then
  gcloud iam service-accounts create "${SERVICE_ACCOUNT_NAME}" \
    --project "${PROJECT_ID}" \
    --display-name "Airbnb inference Cloud Run Job"
fi

gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
  --member "serviceAccount:${SERVICE_ACCOUNT}" \
  --role "roles/bigquery.jobUser" \
  --condition=None
gcloud projects add-iam-policy-binding "${PROJECT_ID}" \
  --member "serviceAccount:${SERVICE_ACCOUNT}" \
  --role "roles/bigquery.dataViewer" \
  --condition=None
gcloud storage buckets add-iam-policy-binding "gs://${BUCKET}" \
  --member "serviceAccount:${SERVICE_ACCOUNT}" \
  --role "roles/storage.objectUser"

gcloud storage cp \
  "${PROJECT_ROOT}/sql/inference_query.sql" \
  "gs://${BUCKET}/config/inference_query.sql"

echo "Setup complete."
echo "BigQuery table: ${PROJECT_ID}.${DATASET}.airbnb_inference"
echo "Query: gs://${BUCKET}/config/inference_query.sql"
echo "Next: add the Colab artifacts and run build_and_deploy_job.sh."
