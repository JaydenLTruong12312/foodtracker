# Hosts Qwen2-VL GGUF files for phone download over Wi-Fi.
# Filenames must match lib/services/model_download_config.dart.

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$ServeDir = Join-Path $ProjectRoot "vlm_serve"
$Port = 8080
$Dart = Join-Path $env:USERPROFILE "flutter\bin\cache\dart-sdk\bin\dart.exe"
if (-not (Test-Path $Dart)) {
    $Dart = "dart"
}

$GgufTarget = Join-Path $ServeDir "qwen2-vl-2b-instruct-q4_k_m.gguf"
$MmprojTarget = Join-Path $ServeDir "qwen2-vl-2b-instruct-mmproj-f16.gguf"

$GgufSourceUrl = "https://hf.co/ggml-org/Qwen2-VL-2B-Instruct-GGUF/resolve/main/Qwen2-VL-2B-Instruct-Q4_K_M.gguf"
$MmprojSourceUrl = "https://hf.co/ggml-org/Qwen2-VL-2B-Instruct-GGUF/resolve/main/mmproj-Qwen2-VL-2B-Instruct-f16.gguf"

function Ensure-File {
    param(
        [string]$TargetPath,
        [string]$SourceUrl,
        [string]$Label
    )

    if (Test-Path $TargetPath) {
        $sizeMb = [math]::Round((Get-Item $TargetPath).Length / 1MB, 1)
        Write-Host "[ok] $Label already present ($sizeMb MB): $TargetPath"
        return
    }

    Write-Host "[download] Fetching $Label (large file — this can take 10–30+ minutes)..."
    Write-Host "           $SourceUrl"
    curl.exe -L --retry 5 --retry-delay 5 -o $TargetPath $SourceUrl
    if ($LASTEXITCODE -ne 0) {
        throw "Download failed for $Label"
    }

    $sizeMb = [math]::Round((Get-Item $TargetPath).Length / 1MB, 1)
    Write-Host "[ok] Saved $Label ($sizeMb MB)"
}

New-Item -ItemType Directory -Force -Path $ServeDir | Out-Null

Ensure-File -TargetPath $GgufTarget -SourceUrl $GgufSourceUrl -Label "language engine"
Ensure-File -TargetPath $MmprojTarget -SourceUrl $MmprojSourceUrl -Label "vision projector"

Write-Host ""
Write-Host "Starting HTTP server on port $Port"
Write-Host "Serve directory: $ServeDir"
Write-Host "Phone URL base: http://192.168.68.51:$Port/"
Write-Host "Press Ctrl+C to stop."
Write-Host ""

& $Dart run (Join-Path $ProjectRoot "tools\serve_models.dart") $ServeDir $Port
