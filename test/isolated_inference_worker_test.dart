import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/services/inference/inference_config.dart';
import 'package:food_tracker/services/inference/inference_request_payload.dart';
import 'package:food_tracker/services/inference/isolated_inference_worker.dart';

void main() {
  late Directory tempDir;
  late File optimizedImage;
  late IsolatedInferenceWorker worker;

  InferenceRequestPayload mockPayload({required String imagePath}) {
    return InferenceRequestPayload(
      optimizedImagePath: imagePath,
      ggufPath: '${tempDir.path}/model.gguf',
      mmprojPath: '${tempDir.path}/mmproj.gguf',
      execution: const InferenceExecutionParameters(
        temperature: 0.1,
        maxTokens: 256,
      ),
      systemConfiguration: InferenceSystemConfiguration.vlmFoodDetection(),
      useMockBackend: true,
    );
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('isolated_inference_test_');
    optimizedImage = File('${tempDir.path}/optimized.jpg');
    await optimizedImage.writeAsBytes(const [0xFF, 0xD8, 0xFF]);
    worker = IsolatedInferenceWorker();
  });

  tearDown(() async {
    await worker.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('InferenceRequestPayload', () {
    test('round-trips through JSON envelope', () {
      final original = mockPayload(imagePath: optimizedImage.path);
      final restored = InferenceRequestPayload.fromJson(original.toJson());

      expect(restored.optimizedImagePath, original.optimizedImagePath);
      expect(restored.execution.maxTokens, 256);
      expect(restored.useMockBackend, isTrue);
      expect(
        restored.systemConfiguration.systemPrompt,
        FoodDetectionPrompt.system,
      );
    });

    test('timing metrics derive elapsed segments', () {
      const timing = InferenceTimingMetrics(
        submittedAtEpochMs: 1000,
        workerReceivedAtEpochMs: 1050,
        inferenceStartedAtEpochMs: 1100,
        inferenceCompletedAtEpochMs: 2500,
        completedAtEpochMs: 2510,
      );

      expect(timing.queueWaitMs, 50);
      expect(timing.inferenceDurationMs, 1400);
      expect(timing.totalElapsedMs, 1510);
    });
  });

  group('IsolatedInferenceWorker', () {
    test('runInference returns raw text via SendPort messaging', () async {
      final response = await worker.runInference(
        mockPayload(imagePath: optimizedImage.path),
      );

      expect(response.isSuccess, isTrue);
      expect(response.rawText, contains('grilled chicken breast'));
      expect(response.timing.totalElapsedMs, greaterThanOrEqualTo(0));
      expect(worker.executionStats.successfulRuns, 1);
      expect(worker.isRunning, isTrue);
    });

    test('runInferenceOnce completes via compute isolate', () async {
      final response = await worker.runInferenceOnce(
        mockPayload(imagePath: optimizedImage.path),
      );

      expect(response.isSuccess, isTrue);
      expect(response.rawText, isNotEmpty);
      expect(worker.executionStats.totalSubmissions, 1);
    });

    test('execution stats accumulate across multiple runs', () async {
      await worker.runInference(mockPayload(imagePath: optimizedImage.path));
      await worker.runInferenceOnce(mockPayload(imagePath: optimizedImage.path));

      expect(worker.executionStats.totalSubmissions, 2);
      expect(worker.executionStats.successfulRuns, 2);
      expect(worker.executionStats.averageInferenceMs, greaterThanOrEqualTo(0));
      expect(worker.executionStats.lastTiming, isNotNull);
    });
  });
}
