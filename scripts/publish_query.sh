#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 BUCKET"
  exit 1
fi

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
gcloud storage cp \
  "${PROJECT_ROOT}/sql/inference_query.sql" \
  "gs://$1/config/inference_query.sql"
echo "Published the inference query to gs://$1/config/inference_query.sql"
