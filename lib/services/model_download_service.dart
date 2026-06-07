import 'dart:io';

import 'package:dio/dio.dart';
import 'package:food_tracker/services/google_drive_download_helper.dart';
import 'package:food_tracker/services/inference/local_model_discovery_service.dart';
import 'package:food_tracker/services/model_download_config.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Thrown when model streaming fails or post-download verification fails.
class ModelDownloadException implements Exception {
  ModelDownloadException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'ModelDownloadException: $message';
}

/// Streams GGUF + mmproj assets from Google Drive into secure app storage.
class ModelDownloadService {
  ModelDownloadService({
    Dio? dio,
    GoogleDriveDownloadHelper? driveHelper,
    Future<Directory> Function()? resolveStorageDirectory,
  })  : _dio = dio,
        _driveHelper = driveHelper ?? GoogleDriveDownloadHelper(dio: dio),
        _resolveStorageDirectory = resolveStorageDirectory;

  final Dio? _dio;
  final GoogleDriveDownloadHelper _driveHelper;
  final Future<Directory> Function()? _resolveStorageDirectory;

  static const Duration _connectTimeout = Duration(seconds: 30);
  static const Duration _receiveTimeout = Duration(hours: 6);

  /// Computes combined download percent across one or more byte streams.
  static int combinedPercent({
    required int bytesCompleted,
    required int bytesInFlight,
    required int totalBytes,
    required int assetCount,
    required int completedAssetCount,
  }) {
    if (totalBytes > 0) {
      final received = bytesCompleted + bytesInFlight;
      return ((received / totalBytes) * 100).clamp(0, 100).round();
    }

    if (assetCount <= 0) {
      return 0;
    }

    final fractional =
        completedAssetCount + (bytesInFlight > 0 ? 0.5 : 0.0);
    return ((fractional / assetCount) * 100).clamp(0, 100).round();
  }

  Future<Directory> resolveModelsDirectory() async {
    if (_resolveStorageDirectory != null) {
      return _resolveStorageDirectory!();
    }

    final supportDir = await getApplicationSupportDirectory();
    final modelsDir = Directory(p.join(supportDir.path, modelStorageSubfolder));
    if (!await modelsDir.exists()) {
      await modelsDir.create(recursive: true);
    }
    return modelsDir;
  }

  /// Downloads both model artifacts sequentially from Google Drive.
  Future<void> downloadModelAssets({
    void Function(int combinedPercent)? onProgress,
  }) async {
    final dio = _dio ??
        Dio(
          BaseOptions(
            connectTimeout: _connectTimeout,
            receiveTimeout: _receiveTimeout,
            sendTimeout: _connectTimeout,
            followRedirects: true,
            validateStatus: (status) => status != null && status < 400,
            headers: const {
              'User-Agent': 'Mozilla/5.0 (Linux; Android 14) FoodTracker/1.0',
            },
          ),
        );

    final driveUrls = await _driveHelper.resolveModelUrls();

    final storageDir = await resolveModelsDirectory();
    final assets = <_DownloadAsset>[
      _DownloadAsset(
        url: driveUrls.ggufUrl,
        fileName: vlmGgufFileName,
        destination: File(p.join(storageDir.path, vlmGgufFileName)),
        minimumBytes: minGgufBytes,
      ),
      _DownloadAsset(
        url: driveUrls.mmprojUrl,
        fileName: vlmMmprojFileName,
        destination: File(p.join(storageDir.path, vlmMmprojFileName)),
        minimumBytes: minMmprojBytes,
      ),
    ];

    final expectedSizes = await _resolveExpectedSizes(dio, assets);
    final totalBytes = expectedSizes.fold<int>(0, (sum, size) => sum + size);

    var bytesCompleted = 0;
    var completedAssets = 0;

    onProgress?.call(0);

    try {
      for (var index = 0; index < assets.length; index++) {
        final asset = assets[index];
        final expectedSize = expectedSizes[index];

        await dio.download(
          asset.url,
          asset.destination.path,
          deleteOnError: true,
          onReceiveProgress: (received, total) {
            final percent = combinedPercent(
              bytesCompleted: bytesCompleted,
              bytesInFlight: received,
              totalBytes: totalBytes,
              assetCount: assets.length,
              completedAssetCount: completedAssets,
            );
            onProgress?.call(percent);
          },
        );

        await _verifyDownloadedFile(asset);

        final writtenBytes = await asset.destination.length();
        bytesCompleted += expectedSize > 0 ? expectedSize : writtenBytes;
        completedAssets++;

        onProgress?.call(
          combinedPercent(
            bytesCompleted: bytesCompleted,
            bytesInFlight: 0,
            totalBytes: totalBytes,
            assetCount: assets.length,
            completedAssetCount: completedAssets,
          ),
        );
      }

      onProgress?.call(100);
    } on GoogleDriveConfigurationException catch (error) {
      throw ModelDownloadException(error.message, cause: error);
    } on DioException catch (error) {
      throw ModelDownloadException(
        _messageForDioError(error),
        cause: error,
      );
    } on ModelDownloadException {
      rethrow;
    } catch (error) {
      throw ModelDownloadException(
        'Unable to download model assets from Google Drive.',
        cause: error,
      );
    }
  }

  Future<void> _verifyDownloadedFile(_DownloadAsset asset) async {
    final file = asset.destination;

    if (!LocalModelDiscoveryService.instance.verifyFileIntegrity(file)) {
      throw ModelDownloadException(
        'Downloaded file failed integrity check: ${asset.fileName}',
      );
    }

    final size = await file.length();
    if (size < asset.minimumBytes) {
      throw ModelDownloadException(
        'Download for ${asset.fileName} looks too small ($size bytes). '
        'Confirm the Google Drive link is shared as '
        '"Anyone with the link" and the file ID is correct.',
      );
    }
  }

  Future<List<int>> _resolveExpectedSizes(
    Dio dio,
    List<_DownloadAsset> assets,
  ) async {
    final sizes = <int>[];

    for (final asset in assets) {
      try {
        final response = await dio.head(asset.url);
        final rawLength = response.headers.value(Headers.contentLengthHeader);
        sizes.add(int.tryParse(rawLength ?? '') ?? 0);
      } catch (_) {
        sizes.add(0);
      }
    }

    return sizes;
  }

  String _messageForDioError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Connection timed out while downloading from Google Drive. '
            'Try again on a stable Wi-Fi connection.';
      case DioExceptionType.connectionError:
        return 'Could not reach Google Drive. Check your internet connection.';
      case DioExceptionType.badResponse:
        return 'Google Drive returned an error '
            '(${error.response?.statusCode ?? 'unknown'}). '
            'Verify both files are shared publicly.';
      default:
        return 'Network error while downloading model weights from Google Drive.';
    }
  }
}

class _DownloadAsset {
  const _DownloadAsset({
    required this.url,
    required this.fileName,
    required this.destination,
    required this.minimumBytes,
  });

  final String url;
  final String fileName;
  final File destination;
  final int minimumBytes;
}
