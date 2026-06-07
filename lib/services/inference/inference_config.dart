import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Hardware backends exposed by llama.cpp / LiteRT-style native runtimes.
enum InferenceHardwareBackend {
  /// Vulkan GPU compute (preferred on many Android devices).
  vulkan,

  /// Android NNAPI (NPU / GPU / DSP when available).
  nnapi,

  /// CPU-only fallback when accelerated backends fail to init.
  cpu,
}

/// Local filesystem paths to the quantized vision model artifacts.
class OnDeviceModelPaths {
  const OnDeviceModelPaths({
    required this.ggufPath,
    required this.mmprojPath,
  });

  /// Quantized base model, e.g. `qwen2-vl-2b-instruct-q4_k_m.gguf`.
  final String ggufPath;

  /// Multimodal projector weights consumed by llama.cpp `-mmproj`.
  final String mmprojPath;
}

/// Runtime configuration for [OnDeviceInferenceService].
class OnDeviceInferenceConfig {
  const OnDeviceInferenceConfig({
    required this.modelPaths,
    this.preferredBackend = InferenceHardwareBackend.vulkan,
    this.fallbackBackend = InferenceHardwareBackend.nnapi,
    this.contextLength = 2048,
    this.gpuLayers = -1,
  });

  final OnDeviceModelPaths modelPaths;
  final InferenceHardwareBackend preferredBackend;
  final InferenceHardwareBackend fallbackBackend;
  final int contextLength;

  /// `-1` offloads all layers; `0` keeps weights on CPU.
  final int gpuLayers;

  /// Resolves default model paths under app documents: `<docs>/models/`.
  static Future<OnDeviceModelPaths> defaultModelPaths({
    String ggufFileName = 'qwen2-vl-2b-instruct-q4_k_m.gguf',
    String mmprojFileName = 'qwen2-vl-2b-instruct-mmproj-f16.gguf',
  }) async {
    final documentsDir = await getApplicationDocumentsDirectory();
    final modelsDir = p.join(documentsDir.path, 'models');
    return OnDeviceModelPaths(
      ggufPath: p.join(modelsDir, ggufFileName),
      mmprojPath: p.join(modelsDir, mmprojFileName),
    );
  }
}

/// System prompt that constrains VLM output to strict minified JSON.
abstract final class FoodDetectionPrompt {
  static const String system = '''
You are a food recognition engine. Analyze the provided meal photo and identify every distinct edible item visible.

Output ONLY a minified JSON array. Do not include markdown, code fences, explanations, or any text outside the JSON.

Required schema (exact keys, no extras):
[{"item":"string","estimated_grams":number}]

Rules:
- "item": lowercase common food name (e.g. "grilled chicken breast")
- "estimated_grams": numeric weight estimate in grams (integer or decimal)
- If no food is visible, output []
- Never wrap the JSON in ``` blocks
- Never add conversational text before or after the JSON
''';

  static const String user = 'Identify all food items and estimate portion weights in grams.';
}
