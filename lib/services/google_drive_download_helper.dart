import 'package:dio/dio.dart';
import 'package:food_tracker/services/model_download_config.dart';

/// Resolves Google Drive share links into direct download URLs for large files.
class GoogleDriveDownloadHelper {
  const GoogleDriveDownloadHelper({Dio? dio}) : _dio = dio;

  final Dio? _dio;

  /// Resolves export URLs for both configured Drive file IDs.
  Future<GoogleDriveModelUrls> resolveModelUrls() async {
    if (!isGoogleDriveConfigured) {
      throw GoogleDriveConfigurationException(
        'Google Drive file IDs are not configured. '
        'Set googleDriveGgufFileId and googleDriveMmprojFileId in '
        'model_download_config.dart after uploading both files with '
        '"Anyone with the link" sharing.',
      );
    }

    final dio = _dio ?? Dio();
    final ggufUrl = await resolveDownloadUrl(dio, googleDriveGgufFileId);
    final mmprojUrl = await resolveDownloadUrl(dio, googleDriveMmprojFileId);

    return GoogleDriveModelUrls(ggufUrl: ggufUrl, mmprojUrl: mmprojUrl);
  }

  /// Resolves a working download URL for a public Drive file (handles confirm tokens).
  Future<String> resolveDownloadUrl(Dio dio, String fileId) async {
    final initial = googleDriveExportUrl(fileId);

    try {
      final response = await dio.get<String>(
        initial,
        options: Options(
          followRedirects: false,
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 500,
          headers: const {
            'User-Agent': 'Mozilla/5.0 (Linux; Android 14) FoodTracker/1.0',
          },
        ),
      );

      final redirect = response.headers.value('location');
      if ((response.statusCode == 302 || response.statusCode == 303) &&
          redirect != null &&
          redirect.isNotEmpty) {
        return redirect;
      }

      final body = response.data ?? '';
      if (_looksLikeHtml(body)) {
        final confirm = RegExp(
          r'confirm=([0-9A-Za-z_-]+)',
        ).firstMatch(body)?.group(1);
        if (confirm != null) {
          return googleDriveConfirmedExportUrl(fileId, confirm: confirm);
        }
        return googleDriveConfirmedExportUrl(fileId);
      }

      return initial;
    } catch (_) {
      return googleDriveConfirmedExportUrl(fileId);
    }
  }

  bool _looksLikeHtml(String body) {
    final lower = body.toLowerCase();
    return lower.contains('<!doctype html') || lower.contains('<html');
  }
}

/// Thrown when Drive file IDs have not been configured yet.
class GoogleDriveConfigurationException implements Exception {
  GoogleDriveConfigurationException(this.message);

  final String message;

  @override
  String toString() => message;
}
