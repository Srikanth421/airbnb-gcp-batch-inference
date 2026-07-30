param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectId,

    [Parameter(Mandatory = $true)]
    [string]$Bucket,

    [string]$Region = "northamerica-northeast2",
    [string]$Dataset = "model_demo",
    [string]$Repository = "airbnb-inference",
    [string]$ServiceAccountName = "airbnb-inference-job"
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$CsvPath = Join-Path $ProjectRoot "data\airbnb_inference.csv"
$SchemaPath = Join-Path $ProjectRoot "sql\bigquery_schema.json"
$QueryPath = Join-Path $ProjectRoot "sql\inference_query.sql"
$ServiceAccount = "$ServiceAccountName@$ProjectId.iam.gserviceaccount.com"

function Assert-LastExitCode([string]$Action) {
    if ($LASTEXITCODE -ne 0) {
        throw "$Action failed with exit code $LASTEXITCODE"
    }
}

foreach ($Path in @($CsvPath, $SchemaPath, $QueryPath)) {
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Required file not found: $Path"
    }
}

Write-Host "Using GCP project $ProjectId in $Region"
gcloud config set project $ProjectId
Assert-LastExitCode "Setting the gcloud project"

Write-Host "Enabling required Google Cloud APIs"
gcloud services enable `
    run.googleapis.com `
    cloudbuild.googleapis.com `
    artifactregistry.googleapis.com `
    bigquery.googleapis.com `
    storage.googleapis.com `
    iam.googleapis.com `
    --project $ProjectId
Assert-LastExitCode "Enabling Google Cloud APIs"

Write-Host "Creating the Cloud Storage bucket when needed"
gcloud storage buckets describe "gs://$Bucket" --project $ProjectId 2>$null
if ($LASTEXITCODE -ne 0) {
    gcloud storage buckets create "gs://$Bucket" `
        --project $ProjectId `
        --location $Region `
        --uniform-bucket-level-access
    Assert-LastExitCode "Creating the Cloud Storage bucket"
}

Write-Host "Creating the BigQuery dataset when needed"
bq show --project_id=$ProjectId "$ProjectId`:$Dataset" 2>$null
if ($LASTEXITCODE -ne 0) {
    bq mk --project_id=$ProjectId --dataset --location=$Region "$ProjectId`:$Dataset"
    Assert-LastExitCode "Creating the BigQuery dataset"
}

Write-Host "Loading the label-free scoring batch into $ProjectId.$Dataset.airbnb_inference"
bq load `
    --project_id=$ProjectId `
    --replace `
    --source_format=CSV `
    --skip_leading_rows=1 `
    "$ProjectId`:$Dataset.airbnb_inference" `
    $CsvPath `
    $SchemaPath
Assert-LastExitCode "Loading the BigQuery table"

Write-Host "Creating the Artifact Registry repository when needed"
gcloud artifacts repositories describe $Repository `
    --project $ProjectId `
    --location $Region 2>$null
if ($LASTEXITCODE -ne 0) {
    gcloud artifacts repositories create $Repository `
        --project $ProjectId `
        --location $Region `
        --repository-format docker `
        --description "Airbnb classroom inference containers"
    Assert-LastExitCode "Creating the Artifact Registry repository"
}

Write-Host "Creating the Cloud Run Job service account when needed"
gcloud iam service-accounts describe $ServiceAccount --project $ProjectId 2>$null
if ($LASTEXITCODE -ne 0) {
    gcloud iam service-accounts create $ServiceAccountName `
        --project $ProjectId `
        --display-name "Airbnb inference Cloud Run Job"
    Assert-LastExitCode "Creating the service account"
}

Write-Host "Granting least-privilege access for BigQuery and this demo bucket"
gcloud projects add-iam-policy-binding $ProjectId `
    --member "serviceAccount:$ServiceAccount" `
    --role "roles/bigquery.jobUser" `
    --condition=None
Assert-LastExitCode "Granting BigQuery Job User"
gcloud projects add-iam-policy-binding $ProjectId `
    --member "serviceAccount:$ServiceAccount" `
    --role "roles/bigquery.dataViewer" `
    --condition=None
Assert-LastExitCode "Granting BigQuery Data Viewer"
gcloud storage buckets add-iam-policy-binding "gs://$Bucket" `
    --member "serviceAccount:$ServiceAccount" `
    --role "roles/storage.objectUser"
Assert-LastExitCode "Granting Storage Object User"

Write-Host "Publishing the editable inference query"
gcloud storage cp $QueryPath "gs://$Bucket/config/inference_query.sql"
Assert-LastExitCode "Publishing the inference query"

Write-Host ""
Write-Host "Setup complete."
Write-Host "BigQuery table: $ProjectId.$Dataset.airbnb_inference"
Write-Host "Query:          gs://$Bucket/config/inference_query.sql"
Write-Host "Service account: $ServiceAccount"
Write-Host "Next: place the Colab artifacts in artifacts\ and run scripts\build_and_deploy_job.ps1."
