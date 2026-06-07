import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:food_tracker/services/inference/ffi_runtime_config.dart';
import 'package:food_tracker/services/inference/food_detection_schema.dart';
import 'package:food_tracker/services/inference/inference_config.dart';
import 'package:food_tracker/services/inference/inference_exceptions.dart';
import 'package:food_tracker/services/inference/llama_cpp_vision_backend.dart';
import 'package:food_tracker/services/inference/vision_inference_backend.dart';

/// Offline Android wrapper for a local Qwen2-VL GGUF vision model.
///
/// Call [initialize] once, [analyzeFoodImage] per photo, and [dispose] when
/// the parent widget/route is torn down to release model RAM.
class OnDeviceInferenceService {
  OnDeviceInferenceService({
    VisionInferenceBackend? backend,
    OnDeviceInferenceConfig? config,
  })  : _backend = backend ?? LlamaCppVisionBackend(),
        _config = config;

  static const String _logName = 'OnDeviceInferenceService';

  final VisionInferenceBackend _backend;
  OnDeviceInferenceConfig? _config;

  Future<void>? _initialization;
  bool _isDisposed = false;

  bool get isInitialized => _backend.isLoaded;
  bool get isDisposed => _isDisposed;

  /// Loads the model using explicit FFI runtime options (Vulkan / NNAPI threads).
  Future<InferenceHardwareBackend> initializeWithRuntimeOptions({
    required FfiRuntimeInitOptions runtimeOptions,
    OnDeviceModelPaths? modelPaths,
  }) async {
    _assertNotDisposed();

    if (_backend.isLoaded) {
      return runtimeOptions.primaryBackend;
    }

    final paths = modelPaths ??
        _config?.modelPaths ??
        await OnDeviceInferenceConfig.defaultModelPaths();

    Object? lastError;
    for (final backend in runtimeOptions.backendAttemptOrder()) {
      try {
        _log('Initializing via ${backend.name} FFI options...');
        await _backend.loadModel(
          runtimeOptions.toLoadRequest(
            ggufPath: paths.ggufPath,
            mmprojPath: paths.mmprojPath,
            backend: backend,
          ),
        );
        _log('Vision model ready on ${backend.name}.');
        return backend;
      } on InferenceOutOfMemoryException {
        await _safeReleaseBackend();
        rethrow;
      } catch (error) {
        lastError = error;
        _log('${backend.name} init failed: $error', level: 900);
        await _safeReleaseBackend();
      }
    }

    throw InferenceInitializationException(
      'Unable to initialize vision model on any backend.',
      cause: lastError,
    );
  }

  /// Releases model weights while keeping the service reusable.
  Future<void> releaseModelMemory() async {
    _initialization = null;
    await _safeReleaseBackend();
  }

  /// Loads GGUF + mmproj weights from local storage with GPU/NPU acceleration.
  ///
  /// Attempts [InferenceHardwareBackend.vulkan] first, then falls back to
  /// [InferenceHardwareBackend.nnapi], and finally CPU if both fail.
  Future<void> initialize({OnDeviceInferenceConfig? config}) async {
    _assertNotDisposed();

    if (_backend.isLoaded) {
      return;
    }

    _config = config ?? _config ?? await _defaultConfig();
    _initialization ??= _initializeWithFallback(_config!);

    try {
      await _initialization!;
    } catch (error) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _initializeWithFallback(OnDeviceInferenceConfig config) async {
    final attempts = <InferenceHardwareBackend>{
      config.preferredBackend,
      if (config.fallbackBackend != config.preferredBackend)
        config.fallbackBackend,
      InferenceHardwareBackend.cpu,
    }.toList();

    Object? lastError;
    for (final backend in attempts) {
      try {
        _log('Initializing vision model via ${backend.name}...');
        await _backend.loadModel(
          VisionModelLoadRequest(
            ggufPath: config.modelPaths.ggufPath,
            mmprojPath: config.modelPaths.mmprojPath,
            hardwareBackend: backend,
            contextLength: config.contextLength,
            gpuLayers: config.gpuLayers,
          ),
        );
        _log('Vision model ready on ${backend.name}.');
        return;
      } on InferenceOutOfMemoryException {
        await _safeReleaseBackend();
        rethrow;
      } catch (error) {
        lastError = error;
        _log(
          '${backend.name} init failed: $error',
          level: 900,
        );
        await _safeReleaseBackend();
      }
    }

    throw InferenceInitializationException(
      'Unable to initialize vision model on any backend.',
      cause: lastError,
    );
  }

  /// Runs multimodal inference and returns validated minified JSON.
  ///
  /// Schema: `[{"item":"string","estimated_grams":number}]`
  Future<String> analyzeFoodImage(File optimizedImage) async {
    _assertNotDisposed();

    if (!_backend.isLoaded) {
      throw InferenceException(
        'Call initialize() before analyzeFoodImage().',
      );
    }

    if (!await optimizedImage.exists()) {
      throw InferenceException(
        'Optimized image does not exist: ${optimizedImage.path}',
      );
    }

    _log('Running food vision inference on "${optimizedImage.path}".');

    try {
      final rawOutput = await _backend.runVisionInference(
        VisionCompletionRequest(
          imagePath: optimizedImage.absolute.path,
          systemPrompt: FoodDetectionPrompt.system,
          userPrompt: FoodDetectionPrompt.user,
        ),
      );

      final validatedJson = FoodDetectionSchema.sanitizeAndValidate(rawOutput);
      _log('Validated food JSON: $validatedJson');
      return validatedJson;
    } on OutOfMemoryError catch (error, stackTrace) {
      _handleOom(error, stackTrace);
    } on InferenceOutOfMemoryException catch (error, stackTrace) {
      _handleOom(error, stackTrace);
    } on InferenceResponseFormatException {
      rethrow;
    } catch (error, stackTrace) {
      if (_looksLikeOom(error)) {
        _handleOom(error, stackTrace);
      }
      Error.throwWithStackTrace(
        InferenceException('Food image analysis failed.', cause: error),
        stackTrace,
      );
    }
  }

  /// Parses validated JSON into typed [DetectedFoodItem] values.
  Future<List<DetectedFoodItem>> analyzeFoodImageAsItems(
    File optimizedImage,
  ) async {
    final json = await analyzeFoodImage(optimizedImage);
    return FoodDetectionSchema.parseItems(json);
  }

  /// Releases native model memory. Safe to call multiple times.
  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    _initialization = null;
    await _safeReleaseBackend();
    _log('Disposed and released model memory.');
  }

  Never _handleOom(Object error, StackTrace stackTrace) {
    unawaited(_safeReleaseBackend());
    Error.throwWithStackTrace(
      InferenceOutOfMemoryException(
        'Device ran out of memory during vision inference. '
        'Model memory has been released.',
        cause: error,
      ),
      stackTrace,
    );
  }

  Future<void> _safeReleaseBackend() async {
    try {
      await _backend.release();
    } catch (error) {
      _log('Backend release failed: $error', level: 900);
    } finally {
      _initialization = null;
    }
  }

  Future<OnDeviceInferenceConfig> _defaultConfig() async {
    return OnDeviceInferenceConfig(
      modelPaths: await OnDeviceInferenceConfig.defaultModelPaths(),
    );
  }

  void _assertNotDisposed() {
    if (_isDisposed) {
      throw StateError(
        'OnDeviceInferenceService has been disposed and cannot be reused.',
      );
    }
  }

  bool _looksLikeOom(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('out of memory') ||
        text.contains('oom') ||
        text.contains('enomem') ||
        text.contains('cannot allocate');
  }

  void _log(String message, {int level = 800}) {
    developer.log(message, name: _logName, level: level);
    if (kDebugMode) {
      debugPrint('[$_logName] $message');
    }
  }
}

/// Convenience factory for widget lifecycles (e.g. `StatefulWidget.dispose`).
OnDeviceInferenceService createOnDeviceInferenceService({
  VisionInferenceBackend? backend,
  OnDeviceInferenceConfig? config,
}) {
  return OnDeviceInferenceService(
    backend: backend,
    config: config,
  );
}
