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
JOB_NAME="${JOB_NAME:-airbnb-batch-inference}"
SERVICE_ACCOUNT_NAME="${SERVICE_ACCOUNT_NAME:-airbnb-inference-job}"
IMAGE_TAG="${IMAGE_TAG:-v1}"
MODEL_VERSION="${MODEL_VERSION:-1.0}"
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODEL_PATH="${PROJECT_ROOT}/artifacts/model_pipeline_v1.joblib"
METADATA_PATH="${PROJECT_ROOT}/artifacts/model_metadata_v1.json"

for required_file in "${MODEL_PATH}" "${METADATA_PATH}"; do
  if [[ ! -f "${required_file}" ]]; then
    echo "Missing Colab artifact: ${required_file}"
    exit 1
  fi
done

IMAGE="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPOSITORY}/airbnb-inference:${IMAGE_TAG}"
SERVICE_ACCOUNT="${SERVICE_ACCOUNT_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"
ENV_VARS="PROJECT_ID=${PROJECT_ID},BQ_DATASET=${DATASET},QUERY_URI=gs://${BUCKET}/config/inference_query.sql,OUTPUT_URI=gs://${BUCKET},MODEL_PATH=/app/artifacts/model_pipeline_v1.joblib,MODEL_VERSION=${MODEL_VERSION}"

cd "${PROJECT_ROOT}"
gcloud builds submit --project "${PROJECT_ID}" --tag "${IMAGE}" .

if gcloud run jobs describe "${JOB_NAME}" \
  --project "${PROJECT_ID}" --region "${REGION}" >/dev/null 2>&1; then
  ACTION="update"
else
  ACTION="create"
fi

gcloud run jobs "${ACTION}" "${JOB_NAME}" \
  --project "${PROJECT_ID}" \
  --region "${REGION}" \
  --image "${IMAGE}" \
  --service-account "${SERVICE_ACCOUNT}" \
  --set-env-vars "${ENV_VARS}" \
  --cpu 1 \
  --memory 2Gi \
  --max-retries 1 \
  --task-timeout 15m

echo "Deployment complete."
echo "Image: ${IMAGE}"
echo "Job: ${JOB_NAME}"
