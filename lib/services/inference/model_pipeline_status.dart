import 'package:food_tracker/services/inference/inference_config.dart';

/// High-level phases emitted by [LocalModelLifecycleController].
enum ModelPipelinePhase {
  idle,
  verifyingAssets,
  loadingRuntime,
  ready,
  executing,
  lowMemoryRecovery,
  assetsMissing,
  error,
  unloaded,
}

/// Snapshot streamed to dashboard / UI readouts.
class ModelPipelineStatus {
  const ModelPipelineStatus({
    required this.phase,
    required this.message,
    required this.isModelLoaded,
    required this.canExecuteInference,
    required this.timestamp,
    this.activeBackend,
    this.missingAssetPath,
  });

  final ModelPipelinePhase phase;
  final String message;
  final bool isModelLoaded;
  final bool canExecuteInference;
  final InferenceHardwareBackend? activeBackend;
  final String? missingAssetPath;
  final DateTime timestamp;

  ModelPipelineStatus copyWith({
    ModelPipelinePhase? phase,
    String? message,
    bool? isModelLoaded,
    bool? canExecuteInference,
    InferenceHardwareBackend? activeBackend,
    String? missingAssetPath,
    DateTime? timestamp,
  }) {
    return ModelPipelineStatus(
      phase: phase ?? this.phase,
      message: message ?? this.message,
      isModelLoaded: isModelLoaded ?? this.isModelLoaded,
      canExecuteInference: canExecuteInference ?? this.canExecuteInference,
      activeBackend: activeBackend ?? this.activeBackend,
      missingAssetPath: missingAssetPath ?? this.missingAssetPath,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  @override
  String toString() =>
      'ModelPipelineStatus(phase: $phase, loaded: $isModelLoaded, '
      'canExecute: $canExecuteInference, message: $message)';
}
