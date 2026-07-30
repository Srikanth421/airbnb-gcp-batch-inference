# Airbnb Rental Price — GCP Batch Inference Demo

A forkable teaching project that shows the full lifecycle of a tabular machine-learning model:

1. create deterministic training, validation, and held-out test partitions;
2. select a model on validation data and evaluate test data once;
3. serialize the complete fitted pipeline with `joblib`;
4. load a label-free scoring batch into BigQuery;
5. edit the SQL that selects rows from that batch;
6. execute a containerized Cloud Run Job;
7. write versioned prediction files to Cloud Storage;
8. inspect the execution in Cloud Logging.

This project intentionally uses **batch inference**, not Streamlit and not an online prediction API.

## Architecture

```text
Airbnb.csv
   │
   ├── Colab training notebook
   │      ├── 70% training
   │      ├── 15% validation
   │      └── 15% held-out test
   │             ├── airbnb_test_labels.csv (kept local)
   │             └── airbnb_inference.csv (features only)
   │
   ├── artifacts/model_pipeline_v1.joblib
   │
   └── BigQuery: airbnb_inference
             │
             ├── SQL query template in Cloud Storage
             ▼
       Cloud Run Job
       ├── load model pipeline
       ├── query selected records
       ├── validate feature schema
       ├── predict log_price
       └── reverse log target with exp()
             │
             ▼
       Cloud Storage
       predictions/<run_id>/predictions.csv
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the detailed request and permission flow.

## Repository map

```text
.
├── data/
│   ├── Airbnb.csv
│   └── airbnb_inference.csv (generated and ignored)
├── notebooks/
│   └── 01_train_airbnb_model_colab.ipynb
├── artifacts/
│   └── README.md
├── inference/
│   ├── main.py
│   └── requirements.txt
├── sql/
│   ├── bigquery_schema.json
│   └── inference_query.sql
├── scripts/
│   ├── setup_gcp.ps1 / setup_gcp.sh
│   ├── publish_query.ps1 / publish_query.sh
│   ├── build_and_deploy_job.ps1 / build_and_deploy_job.sh
│   ├── run_demo.ps1 / run_demo.sh
│   └── cleanup_gcp.ps1 / cleanup_gcp.sh
├── tests/
│   └── test_inference.py
├── Dockerfile
└── docs/
```

## Student path

### Part A — train in Colab

1. Open `notebooks/01_train_airbnb_model_colab.ipynb` in Colab.
2. Upload `data/Airbnb.csv` when prompted.
3. Run all cells.
4. Review validation metrics used for model selection and the single held-out
   test evaluation.
5. Download:
   - `model_pipeline_v1.joblib`
   - `model_metadata_v1.json`
   - `airbnb_inference.csv`
   - `airbnb_test_labels.csv`
6. Place the model files in `artifacts/` and `airbnb_inference.csv` in `data/`.
   Keep `airbnb_test_labels.csv` local; it is not an inference input.

The saved object is the **complete pipeline**: imputation, scaling, categorical encoding, and the fitted regressor.
The exported inference CSV contains the held-out test IDs and features, but no
`log_price`.

### Part B — prepare GCP

Choose PowerShell on Windows or Bash in Cloud Shell/Linux.

```powershell
./scripts/setup_gcp.ps1 -ProjectId "YOUR_PROJECT_ID" -Bucket "YOUR_UNIQUE_BUCKET"
```

```bash
./scripts/setup_gcp.sh YOUR_PROJECT_ID YOUR_UNIQUE_BUCKET
```

The setup:

- enables the required Google Cloud APIs;
- creates a BigQuery dataset and loads the label-free
  `data/airbnb_inference.csv`;
- creates the Cloud Storage output bucket;
- creates an Artifact Registry repository;
- creates a least-purpose service account for the inference job;
- publishes the SQL template.

### Part C — deploy the inference job

```powershell
./scripts/build_and_deploy_job.ps1 -ProjectId "YOUR_PROJECT_ID" -Bucket "YOUR_UNIQUE_BUCKET"
```

```bash
./scripts/build_and_deploy_job.sh YOUR_PROJECT_ID YOUR_UNIQUE_BUCKET
```

### Part D — edit SQL and run inference

Edit [`sql/inference_query.sql`](sql/inference_query.sql). Change the `WHERE`, `ORDER BY`, or `LIMIT` clauses while keeping the required feature columns.

Publish the updated query:

```powershell
./scripts/publish_query.ps1 -Bucket "YOUR_UNIQUE_BUCKET"
```

Execute the already-deployed Cloud Run Job:

```powershell
./scripts/run_demo.ps1 -ProjectId "YOUR_PROJECT_ID" -Bucket "YOUR_UNIQUE_BUCKET"
```

The script waits for completion and then lists the generated prediction files.

## What happens when you trigger the inference pipeline

Running `run_demo.ps1` or `run_demo.sh` starts one finite Cloud Run Job
execution. The deployed container does not train the model and does not expose
a web server.

```text
Command line
    |
    v
Cloud Run Job execution
    |
    +--> read the current SQL file from Cloud Storage
    +--> query the selected feature rows from BigQuery
    +--> load the fitted joblib pipeline from the container
    +--> validate, preprocess, and predict
    +--> convert log-price predictions with exp()
    +--> write a versioned CSV to Cloud Storage
    +--> record status and structured logs
```

### Step 1 — Cloud Run creates an execution

The command:

```powershell
gcloud run jobs execute airbnb-batch-inference `
  --project YOUR_PROJECT_ID `
  --region northamerica-northeast2 `
  --wait
```

creates a new execution of the already-deployed job. `--wait` keeps the terminal
attached until the execution succeeds or fails. Cloud Run records the execution
separately, so repeated classroom runs have independent status and logs.

### Step 2 — Cloud Run starts the inference container

Cloud Run pulls the image from Artifact Registry and starts one task with the
configured CPU, memory, environment variables, and dedicated service account.
The image contains:

- Python and the pinned inference dependencies;
- `inference/main.py`;
- the fitted `model_pipeline_v1.joblib`;
- model metadata.

The service account—not the student's personal credentials—is used when the
running container accesses BigQuery and Cloud Storage.

### Step 3 — The job reads the current query

The container downloads:

```text
gs://YOUR_BUCKET/config/inference_query.sql
```

It substitutes the validated `PROJECT_ID` and `BQ_DATASET` placeholders. Because
the query is read at execution time, you can change the scoring population and
run the same deployed image again without rebuilding it.

### Step 4 — BigQuery selects the inference batch

The rendered query reads the required property features from
`model_demo.airbnb_inference`. Its `WHERE`, `ORDER BY`, and `LIMIT` clauses determine
which properties are scored.

The job then verifies that:

- the query returned at least one row;
- every required feature column is present;
- every row has a property `id`.

The BigQuery inference table has no `log_price` column. The labels remain in a
separate local file and cannot accidentally enter the model input.

### Step 5 — The serialized pipeline scores the rows

The job loads the fitted pipeline from the container. For every selected row,
the pipeline applies the same numerical imputation, scaling, categorical
imputation, and one-hot encoding learned during training, followed by the
selected regression model.

The model returns `predicted_log_price`. The job calculates:

```python
predicted_price = exp(predicted_log_price)
```

to reverse the target transformation.

### Step 6 — A prediction artifact is created

The result contains:

- source property `id`;
- `predicted_log_price`;
- converted `predicted_price`;
- model version;
- UTC scoring time;
- unique run ID.

The job writes the CSV to a new object:

```text
gs://YOUR_BUCKET/predictions/<timestamp>-<run-id>/predictions.csv
```

The upload uses a no-overwrite precondition. A run cannot silently replace a
previous prediction file.

### Step 7 — The execution finishes with observable evidence

Structured log events identify when the job:

1. starts;
2. loads the query;
3. receives the BigQuery rows;
4. loads the model;
5. writes the output; and
6. completes or fails.

During the demonstration, students can connect the command-line action to four
managed resources in the Google Cloud console:

| Console view | What students can observe |
|---|---|
| Cloud Run > Jobs | Job configuration and every execution |
| Cloud Logging | Row count, model version, query hash, output URI, and errors |
| BigQuery | Source table, query job, schema, and selected data |
| Cloud Storage | Editable query file and durable prediction CSVs |

## Output schema

Every output file includes:

- `id`
- `predicted_log_price`
- `predicted_price`
- `model_version`
- `scored_at_utc`
- `run_id`

`predicted_price` is calculated with `exp(predicted_log_price)` because the training target is `log_price`.

## Classroom demo

Use [docs/INSTRUCTOR_DEMO.md](docs/INSTRUCTOR_DEMO.md) for a 12–15 minute live demonstration.
See [docs/COSTS.md](docs/COSTS.md) for the billable components, free-tier
considerations, and cleanup strategy.

## Important teaching boundaries

- Training is local/Colab and periodic.
- Inference runs in GCP and does not retrain.
- SQL controls **which rows** are scored.
- The serialized pipeline controls **how rows** are transformed and scored.
- Cloud Run Jobs provide managed execution, retries, logs, and execution history.
- Cloud Storage preserves a versioned prediction artifact.

## Production-minded safeguards

- The SQL template is controlled by the project, not accepted from an untrusted user.
- BigQuery identifiers are validated before template substitution.
- The job fails clearly when required columns are missing.
- Output paths contain unique run IDs and do not silently overwrite prior runs.
- Model version and scoring timestamp are included with every prediction.
- The job runs as a dedicated service account.
- No service-account key file is created or committed.

## Disclaimer

This repository is an educational demonstration and is not affiliated with or endorsed by Airbnb. The example predicts a historical dataset target and should not be used for real pricing decisions.
