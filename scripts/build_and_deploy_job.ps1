param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectId,

    [Parameter(Mandatory = $true)]
    [string]$Bucket,

    [string]$Region = "northamerica-northeast2",
    [string]$Dataset = "model_demo",
    [string]$Repository = "airbnb-inference",
    [string]$JobName = "airbnb-batch-inference",
    [string]$ServiceAccountName = "airbnb-inference-job",
    [string]$ImageTag = "v1",
    [string]$ModelVersion = "1.0"
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$ModelPath = Join-Path $ProjectRoot "artifacts\model_pipeline_v1.joblib"
$MetadataPath = Join-Path $ProjectRoot "artifacts\model_metadata_v1.json"

function Assert-LastExitCode([string]$Action) {
    if ($LASTEXITCODE -ne 0) {
        throw "$Action failed with exit code $LASTEXITCODE"
    }
}

foreach ($Path in @($ModelPath, $MetadataPath)) {
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Missing Colab artifact: $Path"
    }
}

$Image = "$Region-docker.pkg.dev/$ProjectId/$Repository/airbnb-inference:$ImageTag"
$ServiceAccount = "$ServiceAccountName@$ProjectId.iam.gserviceaccount.com"
$EnvVars = "PROJECT_ID=$ProjectId,BQ_DATASET=$Dataset,QUERY_URI=gs://$Bucket/config/inference_query.sql,OUTPUT_URI=gs://$Bucket,MODEL_PATH=/app/artifacts/model_pipeline_v1.joblib,MODEL_VERSION=$ModelVersion"

Push-Location $ProjectRoot
try {
    Write-Host "Building $Image with Cloud Build"
    gcloud builds submit --project $ProjectId --tag $Image .
    Assert-LastExitCode "Cloud Build"

    gcloud run jobs describe $JobName --project $ProjectId --region $Region 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "Updating Cloud Run Job $JobName"
        gcloud run jobs update $JobName `
            --project $ProjectId `
            --region $Region `
            --image $Image `
            --service-account $ServiceAccount `
            --set-env-vars $EnvVars `
            --cpu 1 `
            --memory 2Gi `
            --max-retries 1 `
            --task-timeout 15m
        Assert-LastExitCode "Updating the Cloud Run Job"
    }
    else {
        Write-Host "Creating Cloud Run Job $JobName"
        gcloud run jobs create $JobName `
            --project $ProjectId `
            --region $Region `
            --image $Image `
            --service-account $ServiceAccount `
            --set-env-vars $EnvVars `
            --cpu 1 `
            --memory 2Gi `
            --max-retries 1 `
            --task-timeout 15m
        Assert-LastExitCode "Creating the Cloud Run Job"
    }
}
finally {
    Pop-Location
}

Write-Host ""
Write-Host "Deployment complete."
Write-Host "Image: $Image"
Write-Host "Job:   $JobName"
Write-Host "Next: .\scripts\run_demo.ps1 -ProjectId $ProjectId -Bucket $Bucket"
