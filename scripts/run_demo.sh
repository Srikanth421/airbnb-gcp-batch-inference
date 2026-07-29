#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 PROJECT_ID BUCKET [REGION]"
  exit 1
fi

PROJECT_ID="$1"
BUCKET="$2"
REGION="${3:-northamerica-northeast2}"
JOB_NAME="${JOB_NAME:-airbnb-batch-inference}"

gcloud run jobs execute "${JOB_NAME}" \
  --project "${PROJECT_ID}" \
  --region "${REGION}" \
  --wait

echo "Prediction objects:"
gcloud storage ls --recursive "gs://${BUCKET}/predictions"
echo "The newest CSV can be opened in the Cloud Storage console."
