# Food Tracker

Offline Android meal scanner with on-device vision-language inference, SQLite nutrition lookup, and an editorial minimalist UI.

## Features

- **Meal capture** — camera → image optimize → VLM food detection → macro calculation
- **Food dictionary** — local SQLite nutrition database with search and custom entries
- **On-device inference** — Qwen2-VL GGUF via llama.cpp FFI (Android)
- **Model download** — pulls ~2.3 GB weights from public Google Drive links on first launch
- **Isolated inference worker** — VLM runs in a background Dart isolate

## Requirements

- Flutter SDK 3.7+
- Android SDK (API 34+ target)
- ~2.3 GB free on phone for VLM model files

## Setup

```bash
flutter pub get
```

### Model weights (required for scanning)

1. Download from [ggml-org/Qwen2-VL-2B-Instruct-GGUF](https://huggingface.co/ggml-org/Qwen2-VL-2B-Instruct-GGUF):
   - `Qwen2-VL-2B-Instruct-Q4_K_M.gguf`
   - `mmproj-Qwen2-VL-2B-Instruct-f16.gguf`
2. Upload both to **Google Drive** → share as **Anyone with the link**
3. Copy each file ID from the share URL and set them in `lib/services/model_download_config.dart`:

```dart
const String googleDriveGgufFileId = 'YOUR_GGUF_FILE_ID';
const String googleDriveMmprojFileId = 'YOUR_MMPROJ_FILE_ID';
```

4. Rebuild: `flutter build apk --release`

Alternatively sideload via USB: `tools/push_vlm_to_phone.ps1` (see script comments).

## Run

```bash
flutter run
```

## Test

```bash
flutter test
```

## Project layout

```
lib/
  app/                 # App-wide state (FoodTrackerScope)
  database/            # SQLite nutrition dictionary
  services/
    inference/         # VLM, isolates, model lifecycle
    model_download_*   # Google Drive download pipeline
  ui/                  # Editorial UI surfaces
tools/
  download_vlm_models.ps1   # Download GGUF from Hugging Face (PC)
  push_vlm_to_phone.ps1     # ADB sideload to Android
android/               # Android manifest, ProGuard, memory events
```

## License

Private / personal project — add a license if you open-source it.
