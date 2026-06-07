import 'package:food_tracker/services/inference/inference_config.dart';

/// Request payload sent to a llama.cpp / LiteRT-compatible native backend.
class VisionModelLoadRequest {
  const VisionModelLoadRequest({
    required this.ggufPath,
    required this.mmprojPath,
    required this.hardwareBackend,
    required this.contextLength,
    required this.gpuLayers,
    this.computeThreads = 4,
    this.enableVulkanContext = true,
    this.enableNnapiAcceleration = true,
  });

  final String ggufPath;
  final String mmprojPath;
  final InferenceHardwareBackend hardwareBackend;
  final int contextLength;
  final int gpuLayers;
  final int computeThreads;
  final bool enableVulkanContext;
  final bool enableNnapiAcceleration;
}

/// Vision completion request including image path and prompt pair.
class VisionCompletionRequest {
  const VisionCompletionRequest({
    required this.imagePath,
    required this.systemPrompt,
    required this.userPrompt,
  });

  final String imagePath;
  final String systemPrompt;
  final String userPrompt;
}

/// Contract implemented by llama.cpp, LiteRT, or test doubles.
abstract class VisionInferenceBackend {
  bool get isLoaded;

  /// Loads GGUF weights and the multimodal projector from local storage.
  Future<void> loadModel(VisionModelLoadRequest request);

  /// Runs multimodal inference and returns raw generated text.
  Future<String> runVisionInference(VisionCompletionRequest request);

  /// Releases native handles and unmaps model weights from RAM.
  Future<void> release();
}
