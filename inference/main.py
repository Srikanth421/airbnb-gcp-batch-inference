"""Batch inference entrypoint for the Airbnb teaching project.

The job:
1. reads a controlled SQL template from Cloud Storage;
2. queries feature rows from BigQuery;
3. loads a complete serialized scikit-learn/XGBoost pipeline;
4. predicts log_price and reverses the log transform;
5. uploads a versioned CSV file to Cloud Storage.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import tempfile
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np
import pandas as pd


FEATURE_COLUMNS = [
    "room_type",
    "accommodates",
    "bathrooms",
    "cancellation_policy",
    "cleaning_fee",
    "instant_bookable",
    "review_scores_rating",
    "bedrooms",
    "beds",
]
ID_COLUMN = "id"
REQUIRED_QUERY_COLUMNS = [ID_COLUMN, *FEATURE_COLUMNS]
IDENTIFIER_PATTERN = re.compile(r"^[A-Za-z][A-Za-z0-9_-]{0,127}$")


def parse_gs_uri(uri: str) -> tuple[str, str]:
    """Return bucket and object/prefix from a gs:// URI."""
    if not uri.startswith("gs://"):
        raise ValueError(f"Expected a gs:// URI, received: {uri!r}")
    remainder = uri[5:]
    bucket, separator, object_name = remainder.partition("/")
    if not bucket:
        raise ValueError("Cloud Storage URI is missing a bucket name")
    if not separator:
        object_name = ""
    return bucket, object_name.rstrip("/")


def validate_identifier(value: str, label: str) -> str:
    """Allow only conservative BigQuery project and dataset identifiers."""
    if not IDENTIFIER_PATTERN.fullmatch(value):
        raise ValueError(f"Invalid {label}: {value!r}")
    return value


def render_query(template: str, project_id: str, dataset: str) -> str:
    """Substitute only validated resource identifiers into controlled SQL."""
    safe_project = validate_identifier(project_id, "project ID")
    safe_dataset = validate_identifier(dataset, "dataset")
    rendered = template.replace("{{PROJECT_ID}}", safe_project)
    rendered = rendered.replace("{{BQ_DATASET}}", safe_dataset)
    if "{{" in rendered or "}}" in rendered:
        raise ValueError("SQL template contains an unresolved placeholder")
    return rendered


def validate_input_frame(frame: pd.DataFrame) -> None:
    """Fail early when SQL output does not match the model contract."""
    missing = [column for column in REQUIRED_QUERY_COLUMNS if column not in frame.columns]
    if missing:
        raise ValueError(
            "Inference query is missing required columns: " + ", ".join(missing)
        )
    if frame.empty:
        raise ValueError("Inference query returned zero rows")
    if frame[ID_COLUMN].isna().any():
        raise ValueError("Inference input contains a null id")


def make_predictions(
    frame: pd.DataFrame,
    model: Any,
    model_version: str,
    run_id: str,
    scored_at: datetime | None = None,
) -> pd.DataFrame:
    """Score a valid frame and return the publishable output schema."""
    validate_input_frame(frame)
    features = frame.loc[:, FEATURE_COLUMNS].copy()
    predicted_log_price = np.asarray(model.predict(features), dtype=float)
    if len(predicted_log_price) != len(frame):
        raise ValueError("Model returned a different number of predictions than input rows")
    if not np.isfinite(predicted_log_price).all():
        raise ValueError("Model returned a non-finite prediction")

    timestamp = scored_at or datetime.now(timezone.utc)
    output = pd.DataFrame(
        {
            ID_COLUMN: frame[ID_COLUMN].values,
            "predicted_log_price": predicted_log_price,
            "predicted_price": np.exp(predicted_log_price),
            "model_version": model_version,
            "scored_at_utc": timestamp.isoformat(),
            "run_id": run_id,
        }
    )
    return output


def download_text(uri: str) -> str:
    from google.cloud import storage

    bucket_name, object_name = parse_gs_uri(uri)
    if not object_name:
        raise ValueError("Query URI must identify a Cloud Storage object")
    client = storage.Client()
    return client.bucket(bucket_name).blob(object_name).download_as_text()


def query_bigquery(sql: str, project_id: str) -> pd.DataFrame:
    from google.cloud import bigquery

    client = bigquery.Client(project=project_id)
    rows = client.query(sql).result()
    records = [dict(row.items()) for row in rows]
    return pd.DataFrame.from_records(records)


def load_model(path: str) -> Any:
    import joblib

    model_path = Path(path)
    if not model_path.is_file():
        raise FileNotFoundError(f"Model artifact not found: {model_path}")
    return joblib.load(model_path)


def upload_file(local_path: str, destination_uri: str) -> None:
    from google.cloud import storage

    bucket_name, object_name = parse_gs_uri(destination_uri)
    if not object_name:
        raise ValueError("Destination URI must include an object name")
    client = storage.Client()
    blob = client.bucket(bucket_name).blob(object_name)
    blob.upload_from_filename(local_path, if_generation_match=0)


def required_env(name: str) -> str:
    value = os.getenv(name, "").strip()
    if not value:
        raise ValueError(f"Required environment variable is missing: {name}")
    return value


def main() -> None:
    project_id = required_env("PROJECT_ID")
    dataset = required_env("BQ_DATASET")
    query_uri = required_env("QUERY_URI")
    output_prefix_uri = required_env("OUTPUT_URI")
    model_path = os.getenv("MODEL_PATH", "/app/artifacts/model_pipeline_v1.joblib")
    model_version = os.getenv("MODEL_VERSION", "1.0")

    started_at = datetime.now(timezone.utc)
    run_id = f"{started_at.strftime('%Y%m%dT%H%M%SZ')}-{uuid.uuid4().hex[:8]}"

    print(json.dumps({"event": "job_started", "run_id": run_id}))
    query_template = download_text(query_uri)
    sql = render_query(query_template, project_id, dataset)
    query_hash = hashlib.sha256(sql.encode("utf-8")).hexdigest()[:12]
    print(json.dumps({"event": "query_loaded", "query_sha256": query_hash}))

    frame = query_bigquery(sql, project_id)
    print(json.dumps({"event": "rows_loaded", "row_count": len(frame)}))

    model = load_model(model_path)
    print(json.dumps({"event": "model_loaded", "model_version": model_version}))
    predictions = make_predictions(frame, model, model_version, run_id, started_at)

    output_name = f"predictions/{run_id}/predictions.csv"
    output_uri = output_prefix_uri.rstrip("/") + "/" + output_name
    with tempfile.TemporaryDirectory() as temp_dir:
        local_output = Path(temp_dir) / "predictions.csv"
        predictions.to_csv(local_output, index=False)
        upload_file(str(local_output), output_uri)

    duration_seconds = (datetime.now(timezone.utc) - started_at).total_seconds()
    print(
        json.dumps(
            {
                "event": "job_completed",
                "run_id": run_id,
                "row_count": len(predictions),
                "output_uri": output_uri,
                "model_version": model_version,
                "query_sha256": query_hash,
                "duration_seconds": round(duration_seconds, 3),
            }
        )
    )


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(
            json.dumps(
                {
                    "event": "job_failed",
                    "error_type": type(exc).__name__,
                    "error": str(exc),
                }
            )
        )
        raise
