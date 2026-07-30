# Student lab

## Goal

Train a rental-price model, package the complete pipeline, deploy it as a
Cloud Run Job, select an inference batch with SQL, and store predictions in
Cloud Storage.

## Prerequisites

- a Google account with access to a billing-enabled Google Cloud project;
- permission to enable services and create IAM bindings;
- Google Cloud CLI (`gcloud` and `bq`);
- a fork or clone of this repository.

Use a personal sandbox project. Do not use a company production project.

## Part 1: train in Colab

1. Open `notebooks/01_train_airbnb_model_colab.ipynb` in Colab.
2. Run every cell.
3. Upload `data/Airbnb.csv` when prompted.
4. Review validation RMSE and the held-out test metrics.
5. Download:
   - `model_pipeline_v1.joblib`
   - `model_metadata_v1.json`
   - `airbnb_inference.csv`
   - `airbnb_test_labels.csv`
6. Put both model files in `artifacts/`.
7. Put `airbnb_inference.csv` in `data/`.
8. Keep `airbnb_test_labels.csv` local. Do not upload it to the inference
   table.

The notebook uses a deterministic 70% training, 15% validation, and 15% test
split. Candidate selection uses validation data only. The selected estimator is
refit on training + validation, then evaluated once on test data. The model and
generated split files are intentionally not committed; every student creates
their own.

## Part 2: prepare Google Cloud

Authenticate:

```bash
gcloud auth login
gcloud auth application-default login
```

Choose:

```bash
export PROJECT_ID="your-project-id"
export BUCKET="your-globally-unique-bucket-name"
```

Windows PowerShell:

```powershell
$ProjectId = "your-project-id"
$Bucket = "your-globally-unique-bucket-name"
```

Run setup:

```bash
./scripts/setup_gcp.sh "$PROJECT_ID" "$BUCKET"
```

PowerShell:

```powershell
.\scripts\setup_gcp.ps1 -ProjectId $ProjectId -Bucket $Bucket
```

The setup script loads only `data/airbnb_inference.csv` into
`model_demo.airbnb_inference`. That table contains IDs and model features but
does not contain `log_price`.

## Part 3: build and deploy

```bash
./scripts/build_and_deploy_job.sh "$PROJECT_ID" "$BUCKET"
```

PowerShell:

```powershell
.\scripts\build_and_deploy_job.ps1 `
  -ProjectId $ProjectId `
  -Bucket $Bucket
```

Cloud Build uploads the current source, builds the image, and pushes it to
Artifact Registry. The script then creates or updates the Cloud Run Job.

## Part 4: run inference

Change the `WHERE` clause or `LIMIT` in `sql/inference_query.sql`, then publish:

```bash
./scripts/publish_query.sh "$BUCKET"
./scripts/run_demo.sh "$PROJECT_ID" "$BUCKET"
```

PowerShell:

```powershell
.\scripts\publish_query.ps1 -Bucket $Bucket
.\scripts\run_demo.ps1 -ProjectId $ProjectId -Bucket $Bucket
```

Inspect the newest object under `gs://BUCKET/predictions/`.

## Part 5: explain the system

Be ready to answer:

1. Why must preprocessing be inside the serialized pipeline?
2. Why does a batch task fit Cloud Run Jobs better than a Cloud Run service?
3. Which identity reads BigQuery and writes Cloud Storage?
4. Why can the inference selection change without rebuilding the image?
5. How would you schedule this job or trigger it after new data arrives?

## Cleanup

Delete the job but retain data:

```powershell
.\scripts\cleanup_gcp.ps1 -ProjectId $ProjectId -Bucket $Bucket
```

Delete all demo resources:

```powershell
.\scripts\cleanup_gcp.ps1 `
  -ProjectId $ProjectId `
  -Bucket $Bucket `
  -DeleteData
```

Read the warning carefully. `-DeleteData` permanently removes the demo
Artifact Registry repository, BigQuery dataset, and bucket contents.
