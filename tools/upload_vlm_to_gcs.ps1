# Upload VLM GGUF weights to a public Google Cloud Storage bucket.
#
# Prerequisites (one-time):
#   1. Install Google Cloud SDK: https://cloud.google.com/sdk/docs/install
#   2. gcloud auth login
#   3. gcloud config set project YOUR_PROJECT_ID
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File tools\upload_vlm_to_gcs.ps1 `
#     -BucketName "my-project-food-tracker-vlm" `
#     -ProjectId "my-gcp-project"
#
# Optional: -SkipDownload if files already exist in vlm_serve\

param(
    [Parameter(Mandatory = $true)]
    [string]$BucketName,

    [Parameter(Mandatory = $true)]
    [string]$ProjectId,

    [string]$Region = "us-central1",
    [switch]$SkipDownload,
    [bool]$MakeBucketPublic = $true
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$ServeDir = Join-Path $ProjectRoot "vlm_serve"
$DownloadScript = Join-Path $ProjectRoot "tools\download_vlm_models.ps1"

function Require-Gcloud {
    if (-not (Get-Command gcloud -ErrorAction SilentlyContinue)) {
        throw @"
Google Cloud SDK (gcloud) is not installed.
Install from: https://cloud.google.com/sdk/docs/install
Then run: gcloud auth login
"@
    }
}

Require-Gcloud

Write-Host "[gcp] Using project $ProjectId"
gcloud config set project $ProjectId | Out-Null

if (-not $SkipDownload) {
    Write-Host "[download] Ensuring local copies in vlm_serve\ ..."
    & powershell -NoProfile -ExecutionPolicy Bypass -File $DownloadScript
}

$GgufLocal = Join-Path $ServeDir "qwen2-vl-2b-instruct-q4_k_m.gguf"
$MmprojLocal = Join-Path $ServeDir "qwen2-vl-2b-instruct-mmproj-f16.gguf"

if (-not (Test-Path $GgufLocal)) {
    $GgufLocal = Join-Path $ServeDir "Qwen2-VL-2B-Instruct-Q4_K_M.gguf"
}
if (-not (Test-Path $MmprojLocal)) {
    $MmprojLocal = Join-Path $ServeDir "mmproj-Qwen2-VL-2B-Instruct-f16.gguf"
}

if (-not (Test-Path $GgufLocal) -or -not (Test-Path $MmprojLocal)) {
    throw "Missing local model files in $ServeDir. Run tools\download_vlm_models.ps1 first."
}

$GgufRemoteName = "qwen2-vl-2b-instruct-q4_k_m.gguf"
$MmprojRemoteName = "qwen2-vl-2b-instruct-mmproj-f16.gguf"

$BucketUri = "gs://$BucketName"

Write-Host "[gcp] Ensuring bucket $BucketUri exists ($Region) ..."
$bucketExists = gcloud storage buckets describe $BucketUri 2>$null
if (-not $bucketExists) {
    gcloud storage buckets create $BucketUri `
        --project=$ProjectId `
        --location=$Region `
        --uniform-bucket-level-access
    Write-Host "[ok] Created bucket."
} else {
    Write-Host "[ok] Bucket already exists."
}

Write-Host "[upload] $GgufLocal -> $BucketUri/$GgufRemoteName"
gcloud storage cp $GgufLocal "$BucketUri/$GgufRemoteName"

Write-Host "[upload] $MmprojLocal -> $BucketUri/$MmprojRemoteName"
gcloud storage cp $MmprojLocal "$BucketUri/$MmprojRemoteName"

if ($MakeBucketPublic) {
    Write-Host "[acl] Granting public read on bucket objects (allUsers:objectViewer) ..."
    gcloud storage buckets add-iam-policy-binding $BucketUri `
        --member=allUsers `
        --role=roles/storage.objectViewer
}

Write-Host ""
Write-Host "Upload complete. Update lib/services/model_download_config.dart:"
Write-Host "  const String gcsBucketName = '$BucketName';"
Write-Host "  const bool useGoogleCloudStorage = true;"
Write-Host ""
Write-Host "Public URLs (after bucket is readable):"
Write-Host "  https://storage.googleapis.com/$BucketName/$GgufRemoteName"
Write-Host "  https://storage.googleapis.com/$BucketName/$MmprojRemoteName"
Write-Host ""
Write-Host "Rebuild the APK: flutter build apk --release"
