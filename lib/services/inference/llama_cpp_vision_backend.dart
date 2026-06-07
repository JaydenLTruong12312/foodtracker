import 'dart:developer' as developer;
import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:food_tracker/services/inference/inference_config.dart';
import 'package:food_tracker/services/inference/inference_exceptions.dart';
import 'package:food_tracker/services/inference/vision_inference_backend.dart';

/// Placeholder llama.cpp / LiteRT FFI backend for Android offline VLM inference.
///
/// Expected native library: `libfood_vlm_inference.so`
///
/// ```c
/// // food_vlm_inference.h (reference surface for FFI code-gen)
/// int32_t food_vlm_init(
///   const char* gguf_path,
///   const char* mmproj_path,
///   int32_t backend,   // 0=vulkan, 1=nnapi, 2=cpu
///   int32_t n_ctx,
///   int32_t n_gpu_layers
/// );
/// char* food_vlm_infer(
///   const char* image_path,
///   const char* system_prompt,
///   const char* user_prompt
/// );
/// void food_vlm_free_string(char* text);
/// void food_vlm_release(void);
/// ```
class LlamaCppVisionBackend implements VisionInferenceBackend {
  LlamaCppVisionBackend({String? libraryName})
      : _libraryName = libraryName ?? 'libfood_vlm_inference.so';

  static const String _logName = 'LlamaCppVisionBackend';

  final String _libraryName;
  _NativeFoodVlmBindings? _bindings;
  bool _isLoaded = false;

  @override
  bool get isLoaded => _isLoaded;

  @override
  Future<void> loadModel(VisionModelLoadRequest request) async {
    _ensureAndroid();

    final gguf = File(request.ggufPath);
    final mmproj = File(request.mmprojPath);
    if (!await gguf.exists()) {
      throw InferenceInitializationException(
        'GGUF model not found: ${request.ggufPath}',
      );
    }
    if (!await mmproj.exists()) {
      throw InferenceInitializationException(
        'MMProj weights not found: ${request.mmprojPath}',
      );
    }

    final bindings = _loadNativeBindings();

    final ggufPtr = request.ggufPath.toNativeUtf8();
    final mmprojPtr = request.mmprojPath.toNativeUtf8();
    try {
      final status = bindings.init(
        ggufPtr,
        mmprojPtr,
        _backendToNative(request.hardwareBackend),
        request.contextLength,
        request.gpuLayers,
      );

      if (status == -1) {
        throw InferenceOutOfMemoryException(
          'Out of memory while loading model on ${request.hardwareBackend.name}.',
        );
      }
      if (status != 0) {
        throw InferenceInitializationException(
          _statusToMessage(status, request.hardwareBackend),
        );
      }

      _isLoaded = true;
      _log(
        'Loaded vision model '
        '(backend=${request.hardwareBackend.name}, '
        'ctx=${request.contextLength}, '
        'gpuLayers=${request.gpuLayers}, '
        'threads=${request.computeThreads}).',
      );
    } on InferenceOutOfMemoryException {
      rethrow;
    } catch (error, stackTrace) {
      if (_looksLikeOom(error)) {
        Error.throwWithStackTrace(
          InferenceOutOfMemoryException(
            'Out of memory while loading vision model.',
            cause: error,
          ),
          stackTrace,
        );
      }
      Error.throwWithStackTrace(
        InferenceInitializationException(
          'Failed to initialize native vision backend.',
          cause: error,
        ),
        stackTrace,
      );
    } finally {
      malloc.free(ggufPtr);
      malloc.free(mmprojPtr);
    }
  }

  @override
  Future<String> runVisionInference(VisionCompletionRequest request) async {
    if (!_isLoaded || _bindings == null) {
      throw InferenceException('Vision backend is not initialized.');
    }

    final image = File(request.imagePath);
    if (!await image.exists()) {
      throw InferenceException(
        'Optimized image not found: ${request.imagePath}',
      );
    }

    final imagePtr = request.imagePath.toNativeUtf8();
    final systemPtr = request.systemPrompt.toNativeUtf8();
    final userPtr = request.userPrompt.toNativeUtf8();

    try {
      final resultPtr = _bindings!.infer(imagePtr, systemPtr, userPtr);
      if (resultPtr == ffi.nullptr) {
        throw InferenceException('Native inference returned a null response.');
      }

      final raw = resultPtr.toDartString();
      _bindings!.freeString(resultPtr);
      return raw;
    } on InferenceOutOfMemoryException {
      rethrow;
    } catch (error, stackTrace) {
      if (_looksLikeOom(error)) {
        Error.throwWithStackTrace(
          InferenceOutOfMemoryException(
            'Out of memory during vision inference.',
            cause: error,
          ),
          stackTrace,
        );
      }
      Error.throwWithStackTrace(
        InferenceException('Vision inference failed.', cause: error),
        stackTrace,
      );
    } finally {
      malloc.free(imagePtr);
      malloc.free(systemPtr);
      malloc.free(userPtr);
    }
  }

  @override
  Future<void> release() async {
    if (_bindings != null && _isLoaded) {
      _bindings!.release();
      _log('Released native model memory.');
    }
    _isLoaded = false;
  }

  _NativeFoodVlmBindings _loadNativeBindings() {
    if (_bindings != null) {
      return _bindings!;
    }

    try {
      final library = ffi.DynamicLibrary.open(_libraryName);
      _bindings = _NativeFoodVlmBindings(library);
      return _bindings!;
    } on ArgumentError catch (error) {
      throw InferenceInitializationException(
        'Native library "$_libraryName" is not bundled. '
        'Link your llama.cpp / LiteRT Android build and rebuild the app.',
        cause: error,
      );
    } on OSError catch (error) {
      throw InferenceInitializationException(
        'Unable to open native library "$_libraryName".',
        cause: error,
      );
    }
  }

  void _ensureAndroid() {
    if (!Platform.isAndroid) {
      throw InferenceInitializationException(
        'On-device GGUF inference is currently supported on Android only.',
      );
    }
  }

  int _backendToNative(InferenceHardwareBackend backend) {
    return switch (backend) {
      InferenceHardwareBackend.vulkan => 0,
      InferenceHardwareBackend.nnapi => 1,
      InferenceHardwareBackend.cpu => 2,
    };
  }

  String _statusToMessage(int status, InferenceHardwareBackend backend) {
    return switch (status) {
      -1 => 'Out of memory while loading model on ${backend.name}.',
      -2 => 'Failed to initialize ${backend.name} backend.',
      -3 => 'Invalid model or mmproj file.',
      _ => 'Native init failed with code $status.',
    };
  }

  bool _looksLikeOom(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('out of memory') ||
        text.contains('oom') ||
        text.contains('enomem') ||
        text.contains('cannot allocate');
  }

  void _log(String message) {
    developer.log(message, name: _logName);
  }
}

/// Typed FFI bindings for the native food VLM shared library.
class _NativeFoodVlmBindings {
  _NativeFoodVlmBindings(ffi.DynamicLibrary library)
      : init = library
            .lookup<ffi.NativeFunction<_InitNative>>('food_vlm_init')
            .asFunction(),
        infer = library
            .lookup<ffi.NativeFunction<_InferNative>>('food_vlm_infer')
            .asFunction(),
        freeString = library
            .lookup<ffi.NativeFunction<_FreeStringNative>>('food_vlm_free_string')
            .asFunction(),
        release = library
            .lookup<ffi.NativeFunction<_ReleaseNative>>('food_vlm_release')
            .asFunction();

  final int Function(
    ffi.Pointer<Utf8> ggufPath,
    ffi.Pointer<Utf8> mmprojPath,
    int backend,
    int contextLength,
    int gpuLayers,
  ) init;

  final ffi.Pointer<Utf8> Function(
    ffi.Pointer<Utf8> imagePath,
    ffi.Pointer<Utf8> systemPrompt,
    ffi.Pointer<Utf8> userPrompt,
  ) infer;

  final void Function(ffi.Pointer<Utf8> text) freeString;
  final void Function() release;
}

typedef _InitNative = ffi.Int32 Function(
  ffi.Pointer<Utf8> ggufPath,
  ffi.Pointer<Utf8> mmprojPath,
  ffi.Int32 backend,
  ffi.Int32 contextLength,
  ffi.Int32 gpuLayers,
);

typedef _InferNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8> imagePath,
  ffi.Pointer<Utf8> systemPrompt,
  ffi.Pointer<Utf8> userPrompt,
);

typedef _FreeStringNative = ffi.Void Function(ffi.Pointer<Utf8> text);
typedef _ReleaseNative = ffi.Void Function();

/// Debug-only backend used when native libraries are not linked yet.
class MockVisionInferenceBackend implements VisionInferenceBackend {
  bool _loaded = false;

  @override
  bool get isLoaded => _loaded;

  @override
  Future<void> loadModel(VisionModelLoadRequest request) async {
    _loaded = true;
  }

  @override
  Future<void> release() async {
    _loaded = false;
  }

  @override
  Future<String> runVisionInference(VisionCompletionRequest request) async {
    return '[{"item":"grilled chicken breast","estimated_grams":150},'
        '{"item":"white rice","estimated_grams":180}]';
  }
}
