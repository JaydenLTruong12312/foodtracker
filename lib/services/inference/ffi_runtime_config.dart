import 'package:food_tracker/services/inference/inference_config.dart';
import 'package:food_tracker/services/inference/vision_inference_backend.dart';

/// Declarative FFI bootstrap options for llama.cpp / mobile VLM runtimes.
class FfiRuntimeInitOptions {
  const FfiRuntimeInitOptions({
    this.primaryBackend = InferenceHardwareBackend.vulkan,
    this.fallbackBackend = InferenceHardwareBackend.nnapi,
    this.contextLength = 2048,
    this.gpuLayers = -1,
    this.enableVulkanContext = true,
    this.enableNnapiAcceleration = true,
    this.vulkanComputeThreads = 4,
    this.nnapiExecutionThreads = 2,
    this.cpuFallbackThreads = 4,
  });

  final InferenceHardwareBackend primaryBackend;
  final InferenceHardwareBackend fallbackBackend;
  final int contextLength;
  final int gpuLayers;
  final bool enableVulkanContext;
  final bool enableNnapiAcceleration;
  final int vulkanComputeThreads;
  final int nnapiExecutionThreads;
  final int cpuFallbackThreads;

  /// Sensible defaults for Android on-device Qwen2-VL deployments.
  factory FfiRuntimeInitOptions.llamaCppMobileDefaults() {
    return const FfiRuntimeInitOptions(
      primaryBackend: InferenceHardwareBackend.vulkan,
      fallbackBackend: InferenceHardwareBackend.nnapi,
      enableVulkanContext: true,
      enableNnapiAcceleration: true,
      vulkanComputeThreads: 4,
      nnapiExecutionThreads: 2,
    );
  }

  /// Ordered backend attempts honoring acceleration flags.
  List<InferenceHardwareBackend> backendAttemptOrder() {
    final attempts = <InferenceHardwareBackend>[];

    if (enableVulkanContext) {
      attempts.add(primaryBackend == InferenceHardwareBackend.vulkan
          ? InferenceHardwareBackend.vulkan
          : primaryBackend);
    }

    if (enableNnapiAcceleration &&
        !attempts.contains(InferenceHardwareBackend.nnapi)) {
      attempts.add(fallbackBackend == InferenceHardwareBackend.nnapi
          ? InferenceHardwareBackend.nnapi
          : fallbackBackend);
    }

    if (!attempts.contains(InferenceHardwareBackend.cpu)) {
      attempts.add(InferenceHardwareBackend.cpu);
    }

    return attempts.toSet().toList();
  }

  int threadCountFor(InferenceHardwareBackend backend) {
    return switch (backend) {
      InferenceHardwareBackend.vulkan => vulkanComputeThreads,
      InferenceHardwareBackend.nnapi => nnapiExecutionThreads,
      InferenceHardwareBackend.cpu => cpuFallbackThreads,
    };
  }

  VisionModelLoadRequest toLoadRequest({
    required String ggufPath,
    required String mmprojPath,
    required InferenceHardwareBackend backend,
  }) {
    return VisionModelLoadRequest(
      ggufPath: ggufPath,
      mmprojPath: mmprojPath,
      hardwareBackend: backend,
      contextLength: contextLength,
      gpuLayers: gpuLayers,
      computeThreads: threadCountFor(backend),
      enableVulkanContext: enableVulkanContext,
      enableNnapiAcceleration: enableNnapiAcceleration,
    );
  }

  /// Map consumed by native `food_vlm_init` bindings.
  Map<String, Object> toNativeInitMap({
    required String ggufPath,
    required String mmprojPath,
    required InferenceHardwareBackend backend,
  }) {
    return {
      'gguf_path': ggufPath,
      'mmproj_path': mmprojPath,
      'backend': _backendCode(backend),
      'n_ctx': contextLength,
      'n_gpu_layers': gpuLayers,
      'n_threads': threadCountFor(backend),
      'enable_vulkan_context': enableVulkanContext,
      'enable_nnapi': enableNnapiAcceleration,
    };
  }

  int _backendCode(InferenceHardwareBackend backend) {
    return switch (backend) {
      InferenceHardwareBackend.vulkan => 0,
      InferenceHardwareBackend.nnapi => 1,
      InferenceHardwareBackend.cpu => 2,
    };
  }
}
