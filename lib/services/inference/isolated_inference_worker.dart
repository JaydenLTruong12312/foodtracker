import 'dart:developer' as developer;
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:food_tracker/services/inference/inference_isolate_entry.dart';
import 'package:food_tracker/services/inference/inference_request_payload.dart';

const String _logName = 'IsolatedInferenceWorker';

/// Offloads VLM FFI execution to a dedicated background isolate so the UI
/// thread never blocks on native model inference.
class IsolatedInferenceWorker {
  IsolatedInferenceWorker({
    InferenceExecutionStats? executionStats,
  }) : executionStats = executionStats ?? InferenceExecutionStats();

  final InferenceExecutionStats executionStats;

  Isolate? _isolate;
  SendPort? _workerSendPort;
  Future<void>? _startup;
  bool _isDisposed = false;

  bool get isRunning => _workerSendPort != null;

  /// Starts the long-lived worker isolate (model stays loaded between runs).
  Future<void> ensureStarted() {
    if (_isDisposed) {
      throw StateError('IsolatedInferenceWorker has been disposed.');
    }
    if (_workerSendPort != null) {
      return Future.value();
    }
    _startup ??= _spawnWorker();
    return _startup!;
  }

  /// Submits an optimized image path and returns raw model text + timing metrics.
  Future<InferenceWorkerResponse> runInference(
    InferenceRequestPayload payload,
  ) async {
    _assertActive();

    final submittedAt = DateTime.now().millisecondsSinceEpoch;
    await ensureStarted();

    final replyPort = ReceivePort();
    _workerSendPort!.send([
      'infer',
      {
        'payload': payload.toJson(),
        'reply_port': replyPort.sendPort,
        'submitted_at_epoch_ms': submittedAt,
      },
    ]);

    try {
      final envelope = await replyPort.first;
      final response = InferenceWorkerResponse.fromJson(
        Map<String, dynamic>.from(envelope as Map),
      );
      executionStats.record(response);
      _logTiming(response);
      return response;
    } finally {
      replyPort.close();
    }
  }

  /// One-shot inference via [compute] — loads, runs, and releases in a fresh isolate.
  Future<InferenceWorkerResponse> runInferenceOnce(
    InferenceRequestPayload payload,
  ) async {
    _assertActive();

    final submittedAt = DateTime.now().millisecondsSinceEpoch;
    final envelope = await compute(
      inferenceComputeEntry,
      {
        'payload': payload.toJson(),
        'submitted_at_epoch_ms': submittedAt,
      },
    );

    final response = InferenceWorkerResponse.fromJson(
      Map<String, dynamic>.from(envelope),
    );
    executionStats.record(response);
    _logTiming(response);
    return response;
  }

  /// Stops the background worker and releases native model memory.
  Future<void> shutdown() async {
    if (_workerSendPort == null) {
      return;
    }

    _workerSendPort!.send(['shutdown']);
    _workerSendPort = null;
    _startup = null;

    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
  }

  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    await shutdown();
  }

  Future<void> _spawnWorker() async {
    final bootstrapPort = ReceivePort();
    _isolate = await Isolate.spawn(
      inferenceIsolateEntry,
      bootstrapPort.sendPort,
      debugName: 'IsolatedInferenceWorker',
    );

    final workerSendPort = await bootstrapPort.first as SendPort;
    bootstrapPort.close();

    _workerSendPort = workerSendPort;
    _log('Background inference isolate ready.');
  }

  void _assertActive() {
    if (_isDisposed) {
      throw StateError('IsolatedInferenceWorker has been disposed.');
    }
  }

  void _logTiming(InferenceWorkerResponse response) {
    final timing = response.timing;
    developer.log(
      'Inference ${response.isSuccess ? "ok" : "failed"} — '
      'queue=${timing.queueWaitMs}ms, '
      'native=${timing.inferenceDurationMs}ms, '
      'total=${timing.totalElapsedMs}ms',
      name: _logName,
    );
  }

  void _log(String message) {
    developer.log(message, name: _logName);
    if (kDebugMode) {
      debugPrint('[$_logName] $message');
    }
  }
}
