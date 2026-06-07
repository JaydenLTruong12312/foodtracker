import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:food_tracker/services/inference/ffi_runtime_config.dart';
import 'package:food_tracker/services/inference/inference_config.dart';
import 'package:food_tracker/services/inference/local_model_discovery_service.dart';
import 'package:food_tracker/services/inference/inference_exceptions.dart';
import 'package:food_tracker/services/inference/low_memory_signal_bridge.dart';
import 'package:food_tracker/services/inference/model_pipeline_status.dart';
import 'package:food_tracker/services/inference/on_device_inference_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Supervises on-device model assets, FFI bootstrap, and memory recovery.
class LocalModelLifecycleController {
  LocalModelLifecycleController({
    OnDeviceInferenceService? inference,
    FfiRuntimeInitOptions? runtimeOptions,
  })  : _inference = inference ?? OnDeviceInferenceService(),
        _runtimeOptions =
            runtimeOptions ?? FfiRuntimeInitOptions.llamaCppMobileDefaults();

  static const String _logName = 'LocalModelLifecycleController';

  static LocalModelLifecycleController? _instance;

  /// Shared controller instance for dashboard + capture surfaces.
  static LocalModelLifecycleController get instance {
    return _instance ??= LocalModelLifecycleController();
  }

  final OnDeviceInferenceService _inference;
  final FfiRuntimeInitOptions _runtimeOptions;
  final StreamController<ModelPipelineStatus> _statusController =
      StreamController<ModelPipelineStatus>.broadcast();

  final LowMemorySignalBridge _memoryBridge = LowMemorySignalBridge();

  ModelPipelineStatus _currentStatus = ModelPipelineStatus(
    phase: ModelPipelinePhase.idle,
    message: 'Pipeline idle.',
    isModelLoaded: false,
    canExecuteInference: false,
    timestamp: DateTime.now(),
  );

  bool _isInitializing = false;
  bool _isExecuting = false;
  bool _isRecovering = false;
  bool _monitoringStarted = false;

  /// Broadcast stream for dashboard pipeline readouts.
  Stream<ModelPipelineStatus> get statusStream => _statusController.stream;

  /// Latest status snapshot.
  ModelPipelineStatus get currentStatus => _currentStatus;

  /// True when GGUF weights are mapped in memory.
  bool get isModelLoaded => _inference.isInitialized;

  /// Guards UI from launching concurrent inference while channels are busy.
  bool get canExecuteInference =>
      isModelLoaded && !_isInitializing && !_isExecuting && !_isRecovering;

  OnDeviceInferenceService get inference => _inference;

  /// Verifies assets and bootstraps the FFI runtime with acceleration backends.
  Future<bool> initializeInferenceRuntime({
    OnDeviceModelPaths? modelPaths,
  }) async {
    if (_isInitializing) {
      return isModelLoaded;
    }

    if (isModelLoaded) {
      _emitReady(backend: _currentStatus.activeBackend);
      return true;
    }

    _isInitializing = true;
    _emit(
      phase: ModelPipelinePhase.verifyingAssets,
      message: 'Verifying local model assets…',
    );

    try {
      final discovered =
          await LocalModelDiscoveryService.instance.locateModelAssets();
      final paths = modelPaths ??
          (discovered != null
              ? OnDeviceModelPaths(
                  ggufPath: discovered[LocalModelDiscoveryService.ggufPathKey]!,
                  mmprojPath:
                      discovered[LocalModelDiscoveryService.mmprojPathKey]!,
                )
              : await OnDeviceInferenceConfig.defaultModelPaths());
      final missingPath = await _findMissingAsset(paths);
      if (missingPath != null) {
        _emit(
          phase: ModelPipelinePhase.assetsMissing,
          message: 'Required model asset missing.',
          missingAssetPath: missingPath,
        );
        return false;
      }

      _emit(
        phase: ModelPipelinePhase.loadingRuntime,
        message: 'Registering FFI runtime (Vulkan / NNAPI)…',
      );

      final activeBackend = await _inference.initializeWithRuntimeOptions(
        runtimeOptions: _runtimeOptions,
        modelPaths: paths,
      );

      _emitReady(
        backend: activeBackend,
        message: 'Inference runtime ready on ${activeBackend.name}.',
      );
      return true;
    } on InferenceOutOfMemoryException catch (error) {
      await emergencyCleanup(reason: error.message);
      _emit(
        phase: ModelPipelinePhase.error,
        message: 'Out of memory during runtime initialization.',
      );
      return false;
    } on InferenceException catch (error) {
      _emit(
        phase: ModelPipelinePhase.error,
        message: error.message,
      );
      return false;
    } catch (error) {
      _emit(
        phase: ModelPipelinePhase.error,
        message: 'Runtime initialization failed: $error',
      );
      return false;
    } finally {
      _isInitializing = false;
      _syncLoadedFlags();
    }
  }

  /// Wraps inference calls to prevent concurrent execution loops.
  Future<T> runGuarded<T>(
    Future<T> Function(OnDeviceInferenceService inference) operation,
  ) async {
    if (!canExecuteInference) {
      throw StateError(
        'Inference blocked: modelLoaded=$isModelLoaded, '
        'initializing=$_isInitializing, executing=$_isExecuting.',
      );
    }

    _isExecuting = true;
    _emit(
      phase: ModelPipelinePhase.executing,
      message: 'Running on-device inference…',
      isModelLoaded: true,
      canExecuteInference: false,
    );

    try {
      return await operation(_inference);
    } finally {
      _isExecuting = false;
      if (isModelLoaded) {
        _emitReady(backend: _currentStatus.activeBackend);
      } else {
        _emit(
          phase: ModelPipelinePhase.unloaded,
          message: 'Model unloaded after execution.',
        );
      }
    }
  }

  /// Emergency cleanup triggered by OS low-memory signals.
  Future<void> emergencyCleanup({required String reason}) async {
    if (_isRecovering) {
      return;
    }

    _isRecovering = true;
    _emit(
      phase: ModelPipelinePhase.lowMemoryRecovery,
      message: 'Low memory recovery: $reason',
      isModelLoaded: isModelLoaded,
      canExecuteInference: false,
    );

    try {
      await _inference.releaseModelMemory();
      await _clearTransientCaches();
      _log('Emergency cleanup complete. Session state preserved.');
    } catch (error) {
      _log('Emergency cleanup encountered error: $error', level: 900);
    } finally {
      _isRecovering = false;
      _syncLoadedFlags();
      _emit(
        phase: ModelPipelinePhase.unloaded,
        message: 'Model memory released after memory pressure.',
      );
    }
  }

  /// Starts Flutter + Android low-memory listeners.
  void startMemoryMonitoring() {
    if (_monitoringStarted) {
      return;
    }
    _monitoringStarted = true;

    _memoryBridge.startListening((source) {
      unawaited(
        emergencyCleanup(reason: 'Platform signal ($source)'),
      );
    });
  }

  /// Handles [WidgetsBindingObserver.didHaveMemoryPressure].
  void handleMemoryPressure() {
    unawaited(
      emergencyCleanup(reason: 'Flutter memory pressure'),
    );
  }

  Future<void> dispose() async {
    await _memoryBridge.dispose();
    await _inference.dispose();
    await _statusController.close();
    _instance = null;
  }

  Future<String?> _findMissingAsset(OnDeviceModelPaths paths) async {
    for (final entry in [
      ('GGUF base model', paths.ggufPath),
      ('Vision projector', paths.mmprojPath),
    ]) {
      final file = File(entry.$2);
      if (!await file.exists()) {
        return entry.$2;
      }
      if (await file.length() == 0) {
        return entry.$2;
      }
    }
    return null;
  }

  Future<void> _clearTransientCaches() async {
    final tempDir = await getTemporaryDirectory();
    final entries = tempDir.listSync(followLinks: false);
    for (final entry in entries) {
      if (entry is! File) {
        continue;
      }
      final name = p.basename(entry.path);
      if (name.startsWith('vlm_') && name.endsWith('.jpg')) {
        try {
          await entry.delete();
        } catch (_) {
          // Best-effort temp cleanup.
        }
      }
    }
  }

  void _emitReady({
    required InferenceHardwareBackend? backend,
    String message = 'Inference runtime ready.',
  }) {
    _emit(
      phase: ModelPipelinePhase.ready,
      message: message,
      isModelLoaded: true,
      canExecuteInference: !_isExecuting && !_isInitializing && !_isRecovering,
      activeBackend: backend,
    );
  }

  void _emit({
    required ModelPipelinePhase phase,
    required String message,
    bool? isModelLoaded,
    bool? canExecuteInference,
    InferenceHardwareBackend? activeBackend,
    String? missingAssetPath,
  }) {
    _syncLoadedFlags();
    _currentStatus = ModelPipelineStatus(
      phase: phase,
      message: message,
      isModelLoaded: isModelLoaded ?? this.isModelLoaded,
      canExecuteInference: canExecuteInference ?? this.canExecuteInference,
      activeBackend: activeBackend ?? _currentStatus.activeBackend,
      missingAssetPath: missingAssetPath,
      timestamp: DateTime.now(),
    );
    _statusController.add(_currentStatus);
    _log('${_currentStatus.phase.name}: $message');
  }

  void _syncLoadedFlags() {
    // Keep derived flags aligned with backend state after async releases.
    if (!_inference.isInitialized && _currentStatus.isModelLoaded) {
      _currentStatus = _currentStatus.copyWith(
        isModelLoaded: false,
        canExecuteInference: false,
      );
    }
  }

  void _log(String message, {int level = 800}) {
    developer.log(message, name: _logName, level: level);
    if (kDebugMode) {
      debugPrint('[$_logName] $message');
    }
  }
}
