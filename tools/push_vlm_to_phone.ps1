# Push VLM weights + optional APK to a USB-connected Android phone.
#
# Prerequisite: download models to vlm_serve\ first (run serve_vlm_models.ps1
# or grab the two GGUF files from Hugging Face manually).

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$Adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"

if (-not (Test-Path $Adb)) {
    throw "adb not found at $Adb — install Android SDK platform-tools."
}

$devices = & $Adb devices | Select-String "device$" | Where-Object { $_ -notmatch "List of devices" }
if (-not $devices) {
    throw @"
No Android device detected.
  1. Enable Developer options → USB debugging on your phone.
  2. Connect USB and accept the debugging prompt.
  3. Re-run this script.
"@
}

Write-Host "[ok] Phone connected."

$ServeDir = Join-Path $ProjectRoot "vlm_serve"
$Gguf = Get-ChildItem -Path $ServeDir -Filter "*.gguf" -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match "qwen2-vl-2b-instruct" -and $_.Name -notmatch "mmproj" } |
    Select-Object -First 1
$Mmproj = Get-ChildItem -Path $ServeDir -Filter "*mmproj*.gguf" -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (-not $Gguf) {
    $Gguf = Get-Item (Join-Path $ServeDir "qwen2-vl-2b-instruct-q4_k_m.gguf") -ErrorAction SilentlyContinue
}
if (-not $Mmproj) {
    $Mmproj = Get-Item (Join-Path $ServeDir "qwen2-vl-2b-instruct-mmproj-f16.gguf") -ErrorAction SilentlyContinue
}

if (-not $Gguf -or -not $Mmproj) {
    throw @"
Model files not found in $ServeDir

Download them first, then re-run:
  powershell -ExecutionPolicy Bypass -File "$ProjectRoot\tools\serve_vlm_models.ps1"

Or place these files manually in vlm_serve\:
  • Qwen2-VL-2B-Instruct-Q4_K_M.gguf  (or qwen2-vl-2b-instruct-q4_k_m.gguf)
  • mmproj-Qwen2-VL-2B-Instruct-f16.gguf
"@
}

Write-Host "[push] $($Gguf.Name) → /sdcard/Download/"
& $Adb push $Gguf.FullName "/sdcard/Download/$($Gguf.Name)"

Write-Host "[push] $($Mmproj.Name) → /sdcard/Download/"
& $Adb push $Mmproj.FullName "/sdcard/Download/$($Mmproj.Name)"

$Apk = Join-Path $ProjectRoot "build\app\outputs\flutter-apk\app-release.apk"
if (-not (Test-Path $Apk)) {
    $Apk = Join-Path $env:USERPROFILE "Downloads\food_tracker-release.apk"
}

if (Test-Path $Apk) {
    Write-Host "[install] $Apk"
    & $Adb install -r $Apk
} else {
    Write-Host "[skip] Release APK not found — install the app manually if needed."
}

Write-Host ""
Write-Host "Done. Open Food Tracker on your phone (force-close first if already running)."
Write-Host "The app scans /sdcard/Download/ for both model files on startup."
