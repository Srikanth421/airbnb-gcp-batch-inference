param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectId,

    [Parameter(Mandatory = $true)]
    [string]$Bucket,

    [string]$Region = "northamerica-northeast2",
    [string]$Dataset = "model_demo",
    [string]$Repository = "airbnb-inference",
    [string]$JobName = "airbnb-batch-inference",

    [switch]$DeleteData
)

$ErrorActionPreference = "Stop"

Write-Host "Deleting Cloud Run Job $JobName"
gcloud run jobs delete $JobName `
    --project $ProjectId `
    --region $Region `
    --quiet
if ($LASTEXITCODE -ne 0) {
    throw "Deleting the Cloud Run Job failed with exit code $LASTEXITCODE"
}

if ($DeleteData) {
    Write-Warning "DeleteData was supplied. The demo image repository, BigQuery dataset, and bucket will be deleted."
    gcloud artifacts repositories delete $Repository `
        --project $ProjectId `
        --location $Region `
        --quiet
    if ($LASTEXITCODE -ne 0) {
        throw "Deleting Artifact Registry failed with exit code $LASTEXITCODE"
    }
    bq rm --project_id=$ProjectId --recursive --force "$ProjectId`:$Dataset"
    if ($LASTEXITCODE -ne 0) {
        throw "Deleting the BigQuery dataset failed with exit code $LASTEXITCODE"
    }
    gcloud storage rm --recursive "gs://$Bucket/**"
    if ($LASTEXITCODE -ne 0) {
        throw "Deleting Cloud Storage objects failed with exit code $LASTEXITCODE"
    }
    gcloud storage buckets delete "gs://$Bucket"
    if ($LASTEXITCODE -ne 0) {
        throw "Deleting the Cloud Storage bucket failed with exit code $LASTEXITCODE"
    }
}
else {
    Write-Host "Data was retained. Add -DeleteData to also remove the demo repository, dataset, and bucket."
}
