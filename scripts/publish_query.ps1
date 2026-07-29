param(
    [Parameter(Mandatory = $true)]
    [string]$Bucket
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$QueryPath = Join-Path $ProjectRoot "sql\inference_query.sql"

gcloud storage cp $QueryPath "gs://$Bucket/config/inference_query.sql"
if ($LASTEXITCODE -ne 0) {
    throw "Publishing the inference query failed with exit code $LASTEXITCODE"
}
Write-Host "Published $QueryPath to gs://$Bucket/config/inference_query.sql"
