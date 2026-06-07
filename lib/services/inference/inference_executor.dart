import 'package:food_tracker/services/inference/inference_request_payload.dart';
import 'package:food_tracker/services/inference/llama_cpp_vision_backend.dart';
import 'package:food_tracker/services/inference/vision_inference_backend.dart';

/// Shared inference path used by the long-lived isolate and [compute] one-shots.
Future<InferenceWorkerResponse> executeInferencePayload({
  required InferenceRequestPayload payload,
  required int submittedAtEpochMs,
  VisionInferenceBackend? backendOverride,
  bool releaseAfterRun = false,
}) async {
  final workerReceivedAt = DateTime.now().millisecondsSinceEpoch;

  VisionInferenceBackend? backend = backendOverride;
  final ownsBackend = backend == null;

  backend ??= payload.useMockBackend
      ? MockVisionInferenceBackend()
      : LlamaCppVisionBackend();

  try {
    if (!backend.isLoaded) {
      await backend.loadModel(
        VisionModelLoadRequest(
          ggufPath: payload.ggufPath,
          mmprojPath: payload.mmprojPath,
          hardwareBackend: payload.hardwareBackend,
          contextLength: payload.execution.contextLength,
          gpuLayers: payload.execution.gpuLayers,
        ),
      );
    }

    final inferenceStartedAt = DateTime.now().millisecondsSinceEpoch;

    final rawText = await backend.runVisionInference(
      VisionCompletionRequest(
        imagePath: payload.optimizedImagePath,
        systemPrompt: payload.systemConfiguration.systemPrompt,
        userPrompt: payload.systemConfiguration.userPrompt,
      ),
    );

    final inferenceCompletedAt = DateTime.now().millisecondsSinceEpoch;
    final completedAt = DateTime.now().millisecondsSinceEpoch;

    return InferenceWorkerResponse(
      rawText: rawText,
      timing: InferenceTimingMetrics(
        submittedAtEpochMs: submittedAtEpochMs,
        workerReceivedAtEpochMs: workerReceivedAt,
        inferenceStartedAtEpochMs: inferenceStartedAt,
        inferenceCompletedAtEpochMs: inferenceCompletedAt,
        completedAtEpochMs: completedAt,
      ),
    );
  } catch (error) {
    final completedAt = DateTime.now().millisecondsSinceEpoch;
    return InferenceWorkerResponse(
      errorMessage: error.toString(),
      timing: InferenceTimingMetrics(
        submittedAtEpochMs: submittedAtEpochMs,
        workerReceivedAtEpochMs: workerReceivedAt,
        inferenceStartedAtEpochMs: workerReceivedAt,
        inferenceCompletedAtEpochMs: completedAt,
        completedAtEpochMs: completedAt,
      ),
    );
  } finally {
    if (releaseAfterRun && ownsBackend) {
      await backend.release();
    }
  }
}
