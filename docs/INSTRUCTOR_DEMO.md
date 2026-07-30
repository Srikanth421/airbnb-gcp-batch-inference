# Instructor demo: 12–15 minutes

Complete `setup_gcp` and `build_and_deploy_job` before class. During class, you
only edit the query, run the job, and inspect the managed resources.

## Before class

1. Run the Colab notebook, place the two model files in `artifacts/`, and place
   `airbnb_inference.csv` in `data/`. Keep `airbnb_test_labels.csv` local.
2. Authenticate: `gcloud auth login` and `gcloud auth application-default login`.
3. Select a billing-enabled project and create a globally unique bucket name.
4. Run the setup and deployment scripts from the repository root.
5. Execute the job once as a smoke test.
6. Delete or retain that test output, then leave the Cloud Console tabs open:
   BigQuery, Cloud Run Jobs, Cloud Storage, Artifact Registry, and Logs.

## Live sequence

### Minute 0–2: establish the production boundary

Show `artifacts/model_pipeline_v1.joblib`. Explain that it includes
preprocessing plus the trained estimator. Training happened in Colab; the
production runtime does not retrain.

### Minute 2–4: inspect the data

Open BigQuery and preview `model_demo.airbnb_inference`. Point out that
`log_price` is absent from the table—not merely omitted by the query. The
held-out labels remain local and separate from production inference.

### Minute 4–6: choose the inference batch

Edit `sql/inference_query.sql`, for example:

```sql
WHERE room_type = 'Entire home/apt'
  AND accommodates >= 4
  AND bedrooms IS NOT NULL
ORDER BY id
LIMIT 25
```

Publish it:

```powershell
.\scripts\publish_query.ps1 -Bucket YOUR_BUCKET
```

### Minute 6–10: execute production inference

```powershell
.\scripts\run_demo.ps1 `
  -ProjectId YOUR_PROJECT_ID `
  -Bucket YOUR_BUCKET
```

While it runs, open Cloud Run > Jobs > `airbnb-batch-inference` and show:

- the container image;
- the dedicated service account;
- environment configuration;
- execution status and logs.

### Minute 10–13: inspect the result

Open Cloud Storage > `predictions/` and download or preview the newest CSV.
Connect the columns to the code:

- source property ID;
- prediction on the trained log scale;
- `exp()` converted dollar-scale prediction;
- model version and lineage fields.

### Minute 13–15: prove repeatability

Change the SQL filter or limit, republish, and execute again. A new output object
appears without retraining or rebuilding the container.

## What students should learn

1. A model file alone is not deployment.
2. The container fixes the runtime and dependencies.
3. Managed identity controls data access.
4. Batch inputs can be selected independently from the image.
5. Production inference produces durable outputs, logs, and execution metadata.

## Timing risks

Do not build the image or enable APIs during the 15-minute demonstration.
Cloud Build and first-time IAM/API propagation are variable. The live portion
is reliable when the job has already completed once in the same project.
