# Troubleshooting

## `Missing Colab artifact`

Run the notebook and place these exact files in `artifacts/`:

- `model_pipeline_v1.joblib`
- `model_metadata_v1.json`

If `setup_gcp` reports a missing CSV, also place the notebook-generated
`airbnb_inference.csv` in `data/`. Do not substitute the complete
`Airbnb.csv`; it contains the target and rows used for model development.

## Permission denied in BigQuery

Confirm the Cloud Run Job uses
`airbnb-inference-job@PROJECT_ID.iam.gserviceaccount.com`, then inspect its
BigQuery Job User and BigQuery Data Viewer grants. IAM changes may take a few
minutes to propagate.

## Permission denied in Cloud Storage

Confirm Storage Object User is granted to the job service account on the exact
demo bucket, not a similarly named bucket.

## BigQuery location error

The setup defaults the bucket, dataset, and Cloud Run Job to
`northamerica-northeast2`. If you choose another location, pass the same region
consistently to every script.

## Query schema error

The inference query must return all columns listed in `FEATURE_COLUMNS` in
`inference/main.py`, plus `id`. It must not rename them. Extra columns are
ignored by the prediction helper but should normally be omitted.

## Prediction looks too large or small

The target is `log_price`. The output contains both the raw model prediction and
`predicted_price = exp(predicted_log_price)`. Confirm that training used the
same natural logarithm definition as the supplied data.

## Cloud Build cannot find the model

The Docker build context must be the repository root. Use the supplied build
script, which changes to that directory before invoking Cloud Build.

## Rerunning creates another file

That is expected. Each execution writes to a unique timestamp/run-ID path so
results are auditable and prior predictions are not overwritten.
