import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Prepares camera photos for local VLM inference with minimal RAM footprint.
class ImageOptimizationService {
  const ImageOptimizationService();

  static const String _logName = 'ImageOptimizationService';

  /// Qwen2-VL and similar models expect patch inputs around 448 px.
  static const int maxVlmDimension = 448;

  /// JPEG quality used to strip metadata overhead while retaining detail.
  static const int jpegQuality = 80;

  /// Downscales [rawImageFile], re-encodes as JPEG, and writes a temp file.
  Future<File> prepareImageForVLM(File rawImageFile) async {
    if (!await rawImageFile.exists()) {
      throw ImageOptimizationException(
        'Source image does not exist: ${rawImageFile.path}',
      );
    }

    final originalBytes = await rawImageFile.length();
    if (originalBytes == 0) {
      throw ImageOptimizationException(
        'Source image is empty: ${rawImageFile.path}',
      );
    }

    final originalDimensions = await _readImageDimensions(rawImageFile);
    _log(
      'Starting VLM prep for "${p.basename(rawImageFile.path)}" '
      '(${_describeDimensions(originalDimensions)}, '
      '${_formatFileSize(originalBytes)})',
    );

    final targetPath = await _createTempOutputPath();
    File optimizedFile;

    try {
      optimizedFile = await _compressWithNativeCodec(
        rawImageFile,
        targetPath,
      );
    } on UnsupportedError {
      _log('Native compressor unavailable; falling back to pure-Dart pipeline.');
      optimizedFile = await _compressWithImagePackage(
        rawImageFile,
        targetPath,
      );
    }

    final optimizedBytes = await optimizedFile.length();
    if (optimizedBytes == 0) {
      throw ImageOptimizationException(
        'Optimized image is empty: ${optimizedFile.path}',
      );
    }

    final optimizedDimensions = await _readImageDimensions(optimizedFile);
    _logComparison(
      originalDimensions: originalDimensions,
      originalBytes: originalBytes,
      optimizedDimensions: optimizedDimensions,
      optimizedBytes: optimizedBytes,
      outputPath: optimizedFile.path,
    );

    return optimizedFile;
  }

  Future<File> _compressWithNativeCodec(File rawImageFile, String targetPath) async {
    final result = await FlutterImageCompress.compressAndGetFile(
      rawImageFile.absolute.path,
      targetPath,
      minWidth: maxVlmDimension,
      minHeight: maxVlmDimension,
      quality: jpegQuality,
      format: CompressFormat.jpeg,
      keepExif: false,
      autoCorrectionAngle: true,
    );

    if (result == null) {
      throw UnsupportedError(
        'flutter_image_compress returned null for ${rawImageFile.path}',
      );
    }

    return File(result.path);
  }

  Future<File> _compressWithImagePackage(
    File rawImageFile,
    String targetPath,
  ) async {
    final bytes = await rawImageFile.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw ImageOptimizationException(
        'Unable to decode source image: ${rawImageFile.path}',
      );
    }

    final resized = _resizeToMaxDimension(decoded, maxVlmDimension);
    final jpegBytes = img.encodeJpg(resized, quality: jpegQuality);
    if (jpegBytes.isEmpty) {
      throw ImageOptimizationException(
        'JPEG encoding produced no data for ${rawImageFile.path}',
      );
    }

    final output = File(targetPath);
    await output.writeAsBytes(jpegBytes, flush: true);
    return output;
  }

  img.Image _resizeToMaxDimension(img.Image source, int maxDimension) {
    final width = source.width;
    final height = source.height;
    final longestEdge = math.max(width, height);

    if (longestEdge <= maxDimension) {
      return source;
    }

    if (width >= height) {
      return img.copyResize(source, width: maxDimension);
    }

    return img.copyResize(source, height: maxDimension);
  }

  Future<_ImageDimensions?> _readImageDimensions(File file) async {
    try {
      return await _readDimensionsWithUiCodec(file);
    } catch (error) {
      _log('UI codec dimension read failed; using image package. ($error)');
    }

    return _readDimensionsWithImagePackage(file);
  }

  Future<_ImageDimensions?> _readDimensionsWithUiCodec(File file) async {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      return null;
    }

    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        return _ImageDimensions(descriptor.width, descriptor.height);
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  Future<_ImageDimensions?> _readDimensionsWithImagePackage(File file) async {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      return null;
    }

    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return null;
    }

    return _ImageDimensions(decoded.width, decoded.height);
  }

  Future<String> _createTempOutputPath() async {
    final tempDir = await getTemporaryDirectory();
    final fileName = 'vlm_${DateTime.now().millisecondsSinceEpoch}.jpg';
    return p.join(tempDir.path, fileName);
  }

  void _logComparison({
    required _ImageDimensions? originalDimensions,
    required int originalBytes,
    required _ImageDimensions? optimizedDimensions,
    required int optimizedBytes,
    required String outputPath,
  }) {
    final sizeReduction = originalBytes == 0
        ? 0.0
        : ((originalBytes - optimizedBytes) / originalBytes) * 100;

    _log(
      'Original  -> ${_describeDimensions(originalDimensions)}, '
      '${_formatFileSize(originalBytes)} ($originalBytes bytes)',
    );
    _log(
      'Optimized -> ${_describeDimensions(optimizedDimensions)}, '
      '${_formatFileSize(optimizedBytes)} ($optimizedBytes bytes)',
    );
    _log(
      'Saved ${sizeReduction.toStringAsFixed(1)}% (${_formatFileSize(originalBytes - optimizedBytes)}), '
      'max dimension capped at $maxVlmDimension px, '
      'JPEG quality $jpegQuality%, '
      'output="${p.basename(outputPath)}"',
    );

    if (optimizedDimensions != null) {
      final maxDim = math.max(
        optimizedDimensions.width,
        optimizedDimensions.height,
      );
      if (maxDim > maxVlmDimension) {
        _log(
          'Warning: optimized max dimension ($maxDim px) exceeds target '
          '($maxVlmDimension px).',
          level: 900,
        );
      }
    }
  }

  String _describeDimensions(_ImageDimensions? dimensions) {
    if (dimensions == null) {
      return 'unknown dimensions';
    }
    return '${dimensions.width}x${dimensions.height}';
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  void _log(String message, {int level = 800}) {
    developer.log(message, name: _logName, level: level);
    if (kDebugMode) {
      debugPrint('[$_logName] $message');
    }
  }
}

class _ImageDimensions {
  const _ImageDimensions(this.width, this.height);

  final int width;
  final int height;
}

/// Thrown when image preparation fails.
class ImageOptimizationException implements Exception {
  ImageOptimizationException(this.message);

  final String message;

  @override
  String toString() => 'ImageOptimizationException: $message';
}
