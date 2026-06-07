/// Google Drive hosting for public VLM model artifacts.
library;

/// Quantized language engine (~986 MB).
const String vlmGgufFileName = 'qwen2-vl-2b-instruct-q4_k_m.gguf';

/// Multimodal vision projector weights (~1.3 GB).
const String vlmMmprojFileName = 'qwen2-vl-2b-instruct-mmproj-f16.gguf';

/// Relative folder under application support where weights are persisted.
const String modelStorageSubfolder = 'models';

/// Google Drive file ID for the GGUF language engine.
///
/// 1. Upload `Qwen2-VL-2B-Instruct-Q4_K_M.gguf` to Google Drive.
/// 2. Share → General access → **Anyone with the link**.
/// 3. Copy the ID from the URL:
///    `https://drive.google.com/file/d/THIS_PART/view`
const String googleDriveGgufFileId = 'REPLACE_WITH_GGUF_FILE_ID';

/// Google Drive file ID for the mmproj vision encoder.
const String googleDriveMmprojFileId = 'REPLACE_WITH_MMPROJ_FILE_ID';

/// Minimum bytes expected after a successful GGUF download (~100 MB floor).
const int minGgufBytes = 100 * 1024 * 1024;

/// Minimum bytes expected after a successful mmproj download (~500 MB floor).
const int minMmprojBytes = 500 * 1024 * 1024;

/// True when both Drive IDs have been replaced with real values.
bool get isGoogleDriveConfigured {
  return _isRealDriveId(googleDriveGgufFileId) &&
      _isRealDriveId(googleDriveMmprojFileId);
}

bool _isRealDriveId(String value) {
  return value.isNotEmpty &&
      !value.startsWith('REPLACE_') &&
      !value.contains('YOUR_');
}

/// Extracts a Drive file ID from a share or direct URL.
String? parseGoogleDriveFileId(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }

  final uri = Uri.tryParse(trimmed);
  if (uri != null) {
    if (uri.queryParameters.containsKey('id')) {
      return uri.queryParameters['id'];
    }

    final segments = uri.pathSegments;
    final fileIndex = segments.indexOf('d');
    if (fileIndex >= 0 && fileIndex + 1 < segments.length) {
      return segments[fileIndex + 1];
    }
  }

  if (RegExp(r'^[a-zA-Z0-9_-]{20,}$').hasMatch(trimmed)) {
    return trimmed;
  }

  return null;
}

/// Builds the initial export URL for a public Drive file.
String googleDriveExportUrl(String fileId) {
  return 'https://drive.google.com/uc?export=download&id=$fileId';
}

/// Fallback export URL used when Drive requires a confirmation token.
String googleDriveConfirmedExportUrl(String fileId, {String confirm = 't'}) {
  return '${googleDriveExportUrl(fileId)}&confirm=$confirm';
}

/// Pair of resolved download URLs for both model artifacts.
class GoogleDriveModelUrls {
  const GoogleDriveModelUrls({
    required this.ggufUrl,
    required this.mmprojUrl,
  });

  final String ggufUrl;
  final String mmprojUrl;
}
