import 'dart:developer' as developer;
import 'dart:isolate';

import 'package:food_tracker/services/inference/inference_executor.dart';
import 'package:food_tracker/services/inference/inference_request_payload.dart';
import 'package:food_tracker/services/inference/llama_cpp_vision_backend.dart';
import 'package:food_tracker/services/inference/vision_inference_backend.dart';

const String _logName = 'InferenceIsolateEntry';

/// Top-level isolate entry — required by [Isolate.spawn].
void inferenceIsolateEntry(SendPort mainSendPort) {
  InferenceIsolateHost(mainSendPort).listen();
}

/// Long-lived worker that owns the native backend inside a background isolate.
class InferenceIsolateHost {
  InferenceIsolateHost(this._mainSendPort);

  final SendPort _mainSendPort;
  VisionInferenceBackend? _backend;

  void listen() {
    final workerReceivePort = ReceivePort();
    _mainSendPort.send(workerReceivePort.sendPort);

    workerReceivePort.listen((message) async {
      if (message is! List || message.isEmpty) {
        return;
      }

      final command = message[0] as String;

      switch (command) {
        case 'infer':
          await _handleInfer(message[1] as Map<String, dynamic>);
        case 'shutdown':
          await _backend?.release();
          workerReceivePort.close();
          Isolate.exit();
        default:
          developer.log('Unknown command: $command', name: _logName, level: 900);
      }
    });
  }

  Future<void> _handleInfer(Map<String, dynamic> envelope) async {
    final payload = InferenceRequestPayload.fromJson(
      Map<String, dynamic>.from(envelope['payload'] as Map),
    );
    final replyPort = envelope['reply_port'] as SendPort;
    final submittedAt = envelope['submitted_at_epoch_ms'] as int;

    _backend ??= payload.useMockBackend
        ? MockVisionInferenceBackend()
        : LlamaCppVisionBackend();

    final response = await executeInferencePayload(
      payload: payload,
      submittedAtEpochMs: submittedAt,
      backendOverride: _backend,
      releaseAfterRun: false,
    );

    replyPort.send(response.toJson());
  }
}

/// One-shot [compute] entry — load, infer, and release inside a fresh isolate.
Future<Map<String, dynamic>> inferenceComputeEntry(
  Map<String, dynamic> envelope,
) async {
  final payload = InferenceRequestPayload.fromJson(
    Map<String, dynamic>.from(envelope['payload'] as Map),
  );
  final submittedAt = envelope['submitted_at_epoch_ms'] as int;

  final response = await executeInferencePayload(
    payload: payload,
    submittedAtEpochMs: submittedAt,
    releaseAfterRun: true,
  );

  return response.toJson();
}
