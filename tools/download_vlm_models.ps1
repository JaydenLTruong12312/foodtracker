# Download VLM GGUF files to vlm_serve\ (no HTTP server).
$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$ServeDir = Join-Path $ProjectRoot "vlm_serve"

New-Item -ItemType Directory -Force -Path $ServeDir | Out-Null

$GgufRemoteName = "qwen2-vl-2b-instruct-q4_k_m.gguf"
$MmprojRemoteName = "qwen2-vl-2b-instruct-mmproj-f16.gguf"

$GgufTarget = Join-Path $ServeDir $GgufRemoteName
$MmprojTarget = Join-Path $ServeDir $MmprojRemoteName

# Keep Hugging Face filenames locally; upload script renames for the app.
$GgufSourceName = "Qwen2-VL-2B-Instruct-Q4_K_M.gguf"
$MmprojSourceName = "mmproj-Qwen2-VL-2B-Instruct-f16.gguf"

$GgufUrl = "https://huggingface.co/ggml-org/Qwen2-VL-2B-Instruct-GGUF/resolve/main/$GgufSourceName"
$MmprojUrl = "https://huggingface.co/ggml-org/Qwen2-VL-2B-Instruct-GGUF/resolve/main/$MmprojSourceName"

function Download-IfMissing {
    param([string]$Path, [string]$Url, [string]$Label)
    if (Test-Path $Path) {
        $mb = [math]::Round((Get-Item $Path).Length / 1MB, 1)
        Write-Host "[ok] $Label already exists ($mb MB)"
        return
    }
    Write-Host "[download] $Label ..."
    curl.exe -L --retry 5 --retry-delay 5 -C - -o $Path $Url
    if ($LASTEXITCODE -ne 0) { throw "Failed: $Label" }
    $mb = [math]::Round((Get-Item $Path).Length / 1MB, 1)
    Write-Host "[ok] $Label ($mb MB)"
}

Download-IfMissing -Path $GgufTarget -Url $GgufUrl -Label "language engine"
Download-IfMissing -Path $MmprojTarget -Url $MmprojUrl -Label "vision projector"

# Symlink-friendly duplicates for upload script (HF original names).
$GgufHf = Join-Path $ServeDir $GgufSourceName
$MmprojHf = Join-Path $ServeDir $MmprojSourceName
if (-not (Test-Path $GgufHf)) { Copy-Item $GgufTarget $GgufHf }
if (-not (Test-Path $MmprojHf)) { Copy-Item $MmprojTarget $MmprojHf }

Write-Host "All model files ready in $ServeDir"
