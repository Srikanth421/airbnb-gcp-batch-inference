param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectId,

    [Parameter(Mandatory = $true)]
    [string]$Bucket,

    [string]$Region = "northamerica-northeast2",
    [string]$JobName = "airbnb-batch-inference"
)

$ErrorActionPreference = "Stop"

Write-Host "Executing Cloud Run Job $JobName and waiting for completion"
gcloud run jobs execute $JobName `
    --project $ProjectId `
    --region $Region `
    --wait
if ($LASTEXITCODE -ne 0) {
    throw "Cloud Run Job execution failed with exit code $LASTEXITCODE"
}

Write-Host ""
Write-Host "Prediction objects:"
gcloud storage ls --recursive "gs://$Bucket/predictions"
if ($LASTEXITCODE -ne 0) {
    throw "Listing prediction objects failed with exit code $LASTEXITCODE"
}

Write-Host ""
Write-Host "The newest CSV can be opened in the Cloud Storage console."
Write-Host "Logs: gcloud run jobs executions list --job $JobName --project $ProjectId --region $Region"
