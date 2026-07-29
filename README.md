# Airbnb Rental Price — GCP Batch Inference Demo

A forkable teaching project that shows the full lifecycle of a tabular machine-learning model:

1. train and evaluate a preprocessing + regression pipeline in Google Colab;
2. serialize the complete fitted pipeline with `joblib`;
3. load Airbnb feature records into BigQuery;
4. edit the SQL that selects a scoring batch;
5. execute a containerized Cloud Run Job;
6. write versioned prediction files to Cloud Storage;
7. inspect the execution in Cloud Logging.

This project intentionally uses **batch inference**, not Streamlit and not an online prediction API.

## Architecture

```text
Airbnb.csv
   │
   ├── Colab training notebook
   │      └── artifacts/model_pipeline_v1.joblib
   │
   └── BigQuery: airbnb_raw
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
│   └── Airbnb.csv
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
4. Review train/test metrics for Random Forest and tuned XGBoost.
5. Download:
   - `model_pipeline_v1.joblib`
   - `model_metadata_v1.json`
6. Place both files in `artifacts/`.

The saved object is the **complete pipeline**: imputation, scaling, categorical encoding, and the fitted regressor.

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
- creates a BigQuery dataset and loads `Airbnb.csv`;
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
