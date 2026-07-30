# Architecture

This project demonstrates a production-style batch inference path without a web
application.

```text
Training (Colab)
Airbnb.csv -> 70% train / 15% validation / 15% test
                  |                         |
                  |                         +-> test labels (kept local)
                  |                         +-> label-free inference CSV -> BigQuery
                  v
        preprocessing + regression pipeline -> joblib + metadata -> Docker image

Inference query in GCS -> Cloud Run Job -> BigQuery features -> predictions -> GCS CSV
```

## Components

| Component | Responsibility |
|---|---|
| Colab notebook | Splits data, selects on validation, evaluates test once, serializes the pipeline, and exports a label-free scoring batch. |
| BigQuery | Stores only held-out inference IDs and features; it has no target column. |
| Cloud Storage `config/` | Stores the editable SQL query used by the next execution. |
| Artifact Registry | Stores the immutable inference container image. |
| Cloud Run Job | Runs one finite inference task and exits. |
| Cloud Storage `predictions/` | Stores timestamped CSV outputs for review or downstream processing. |

## Why a Cloud Run Job

The workload is finite: read a selected batch, score it, store the result, and
exit. A job makes the execution, logs, status, retry behavior, identity, and
resource limits visible in the Google Cloud console. No HTTP server or
Streamlit application is required.

## Separation of training and inference

Training and inference deliberately use different runtimes:

- Colab is convenient for interactive exploration and model training.
- Candidate models see training data; validation selects the winner; test
  labels are used once for final evaluation.
- The selected model is refit on training + validation data, never test data.
- Only held-out test features are exported to the classroom inference table.
- The container is deterministic and contains only what production inference
  needs.
- The serialized scikit-learn pipeline contains preprocessing and the
  estimator, preventing training-serving feature transformations from drifting.

## Query update path

`sql/inference_query.sql` is copied to
`gs://BUCKET/config/inference_query.sql`. The Cloud Run Job reads that object at
the start of every execution. Change `WHERE` or `LIMIT`, publish the query, and
rerun the existing job; the image does not need to be rebuilt.

Only the documented `{{PROJECT_ID}}` and `{{BQ_DATASET}}` placeholders are
substituted. Project and dataset identifiers are validated before use.

## Output contract

Every output row contains:

- `id`
- `predicted_log_price`
- `predicted_price`, calculated with `exp(predicted_log_price)`
- `model_version`
- `scored_at_utc`
- `run_id`

Outputs use a unique object path and a generation precondition, so a retry
cannot silently overwrite a previous file.

## Security model

The job runs as a dedicated service account. It receives:

- BigQuery Job User, to submit the query;
- BigQuery Data Viewer, to read the demo table;
- Storage Object User on the single demo bucket, to read the SQL file and
  create result objects.

For a shared production project, grant BigQuery data access at the dataset
level rather than the project level.
