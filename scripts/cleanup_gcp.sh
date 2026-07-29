#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 PROJECT_ID BUCKET [REGION] [--delete-data]"
  exit 1
fi

PROJECT_ID="$1"
BUCKET="$2"
REGION="${3:-northamerica-northeast2}"
DELETE_DATA="${4:-}"
DATASET="${DATASET:-model_demo}"
REPOSITORY="${REPOSITORY:-airbnb-inference}"
JOB_NAME="${JOB_NAME:-airbnb-batch-inference}"

gcloud run jobs delete "${JOB_NAME}" \
  --project "${PROJECT_ID}" \
  --region "${REGION}" \
  --quiet

if [[ "${DELETE_DATA}" == "--delete-data" ]]; then
  echo "Deleting the demo image repository, BigQuery dataset, and bucket."
  gcloud artifacts repositories delete "${REPOSITORY}" \
    --project "${PROJECT_ID}" \
    --location "${REGION}" \
    --quiet
  bq rm --project_id="${PROJECT_ID}" --recursive --force \
    "${PROJECT_ID}:${DATASET}"
  gcloud storage rm --recursive "gs://${BUCKET}/**"
  gcloud storage buckets delete "gs://${BUCKET}"
else
  echo "Data was retained. Pass --delete-data to remove the repository, dataset, and bucket."
fi
