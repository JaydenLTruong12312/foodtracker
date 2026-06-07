import 'package:food_tracker/services/inference/inference_config.dart';
import 'package:food_tracker/services/inference/json_schema_grammar_engine.dart';

/// Sampling + token limits for an isolated VLM execution.
class InferenceExecutionParameters {
  const InferenceExecutionParameters({
    this.temperature = 0.1,
    this.maxTokens = 512,
    this.topP = 0.9,
    this.contextLength = 2048,
    this.gpuLayers = -1,
  });

  final double temperature;
  final int maxTokens;
  final double topP;
  final int contextLength;
  final int gpuLayers;

  Map<String, dynamic> toJson() => {
        'temperature': temperature,
        'max_tokens': maxTokens,
        'top_p': topP,
        'context_length': contextLength,
        'gpu_layers': gpuLayers,
      };

  factory InferenceExecutionParameters.fromJson(Map<String, dynamic> json) {
    return InferenceExecutionParameters(
      temperature: (json['temperature'] as num?)?.toDouble() ?? 0.1,
      maxTokens: json['max_tokens'] as int? ?? 512,
      topP: (json['top_p'] as num?)?.toDouble() ?? 0.9,
      contextLength: json['context_length'] as int? ?? 2048,
      gpuLayers: json['gpu_layers'] as int? ?? -1,
    );
  }
}

/// System prompt + schema vectors passed into the native runtime.
class InferenceSystemConfiguration {
  const InferenceSystemConfiguration({
    this.systemPrompt = FoodDetectionPrompt.system,
    this.userPrompt = FoodDetectionPrompt.user,
    this.responseSchemaJson,
    this.gbnfGrammar,
  });

  final String systemPrompt;
  final String userPrompt;
  final String? responseSchemaJson;
  final String? gbnfGrammar;

  factory InferenceSystemConfiguration.vlmFoodDetection() {
    const engine = JsonSchemaGrammarEngine.instance;
    return InferenceSystemConfiguration(
      systemPrompt: FoodDetectionPrompt.system,
      userPrompt: FoodDetectionPrompt.user,
      responseSchemaJson: JsonSchemaGrammarEngine.buildResponseSchema()
          .toString(),
      gbnfGrammar: engine.foodSchemaGbnfRule,
    );
  }

  Map<String, dynamic> toJson() => {
        'system_prompt': systemPrompt,
        'user_prompt': userPrompt,
        'response_schema_json': responseSchemaJson,
        'gbnf_grammar': gbnfGrammar,
      };

  factory InferenceSystemConfiguration.fromJson(Map<String, dynamic> json) {
    return InferenceSystemConfiguration(
      systemPrompt: json['system_prompt'] as String? ?? FoodDetectionPrompt.system,
      userPrompt: json['user_prompt'] as String? ?? FoodDetectionPrompt.user,
      responseSchemaJson: json['response_schema_json'] as String?,
      gbnfGrammar: json['gbnf_grammar'] as String?,
    );
  }
}

/// Isolate-safe request envelope for background VLM execution.
class InferenceRequestPayload {
  const InferenceRequestPayload({
    required this.optimizedImagePath,
    required this.ggufPath,
    required this.mmprojPath,
    this.execution = const InferenceExecutionParameters(),
    this.systemConfiguration = const InferenceSystemConfiguration(),
    this.hardwareBackend = InferenceHardwareBackend.vulkan,
    this.useMockBackend = false,
  });

  final String optimizedImagePath;
  final String ggufPath;
  final String mmprojPath;
  final InferenceExecutionParameters execution;
  final InferenceSystemConfiguration systemConfiguration;
  final InferenceHardwareBackend hardwareBackend;
  final bool useMockBackend;

  Map<String, dynamic> toJson() => {
        'optimized_image_path': optimizedImagePath,
        'gguf_path': ggufPath,
        'mmproj_path': mmprojPath,
        'execution': execution.toJson(),
        'system_configuration': systemConfiguration.toJson(),
        'hardware_backend': hardwareBackend.name,
        'use_mock_backend': useMockBackend,
      };

  factory InferenceRequestPayload.fromJson(Map<String, dynamic> json) {
    return InferenceRequestPayload(
      optimizedImagePath: json['optimized_image_path'] as String,
      ggufPath: json['gguf_path'] as String,
      mmprojPath: json['mmproj_path'] as String,
      execution: InferenceExecutionParameters.fromJson(
        Map<String, dynamic>.from(json['execution'] as Map),
      ),
      systemConfiguration: InferenceSystemConfiguration.fromJson(
        Map<String, dynamic>.from(json['system_configuration'] as Map),
      ),
      hardwareBackend: InferenceHardwareBackend.values.byName(
        json['hardware_backend'] as String? ?? 'vulkan',
      ),
      useMockBackend: json['use_mock_backend'] as bool? ?? false,
    );
  }
}

/// Elapsed timing captured across isolate boundaries.
class InferenceTimingMetrics {
  const InferenceTimingMetrics({
    required this.submittedAtEpochMs,
    required this.workerReceivedAtEpochMs,
    required this.inferenceStartedAtEpochMs,
    required this.inferenceCompletedAtEpochMs,
    required this.completedAtEpochMs,
  });

  final int submittedAtEpochMs;
  final int workerReceivedAtEpochMs;
  final int inferenceStartedAtEpochMs;
  final int inferenceCompletedAtEpochMs;
  final int completedAtEpochMs;

  int get queueWaitMs => workerReceivedAtEpochMs - submittedAtEpochMs;
  int get inferenceDurationMs =>
      inferenceCompletedAtEpochMs - inferenceStartedAtEpochMs;
  int get totalElapsedMs => completedAtEpochMs - submittedAtEpochMs;

  Map<String, dynamic> toJson() => {
        'submitted_at_epoch_ms': submittedAtEpochMs,
        'worker_received_at_epoch_ms': workerReceivedAtEpochMs,
        'inference_started_at_epoch_ms': inferenceStartedAtEpochMs,
        'inference_completed_at_epoch_ms': inferenceCompletedAtEpochMs,
        'completed_at_epoch_ms': completedAtEpochMs,
        'queue_wait_ms': queueWaitMs,
        'inference_duration_ms': inferenceDurationMs,
        'total_elapsed_ms': totalElapsedMs,
      };

  factory InferenceTimingMetrics.fromJson(Map<String, dynamic> json) {
    return InferenceTimingMetrics(
      submittedAtEpochMs: json['submitted_at_epoch_ms'] as int,
      workerReceivedAtEpochMs: json['worker_received_at_epoch_ms'] as int,
      inferenceStartedAtEpochMs: json['inference_started_at_epoch_ms'] as int,
      inferenceCompletedAtEpochMs:
          json['inference_completed_at_epoch_ms'] as int,
      completedAtEpochMs: json['completed_at_epoch_ms'] as int,
    );
  }
}

/// Result returned from the background worker to the UI isolate.
class InferenceWorkerResponse {
  const InferenceWorkerResponse({
    required this.timing,
    this.rawText,
    this.errorMessage,
  });

  final String? rawText;
  final String? errorMessage;
  final InferenceTimingMetrics timing;

  bool get isSuccess => rawText != null && errorMessage == null;

  Map<String, dynamic> toJson() => {
        'raw_text': rawText,
        'error_message': errorMessage,
        'timing': timing.toJson(),
        'is_success': isSuccess,
      };

  factory InferenceWorkerResponse.fromJson(Map<String, dynamic> json) {
    return InferenceWorkerResponse(
      rawText: json['raw_text'] as String?,
      errorMessage: json['error_message'] as String?,
      timing: InferenceTimingMetrics.fromJson(
        Map<String, dynamic>.from(json['timing'] as Map),
      ),
    );
  }
}

/// Aggregate counters for Android hardware benchmarking.
class InferenceExecutionStats {
  InferenceExecutionStats({
    this.totalSubmissions = 0,
    this.successfulRuns = 0,
    this.failedRuns = 0,
    this.totalInferenceDurationMs = 0,
    this.totalElapsedMs = 0,
    this.lastTiming,
  });

  int totalSubmissions;
  int successfulRuns;
  int failedRuns;
  int totalInferenceDurationMs;
  int totalElapsedMs;
  InferenceTimingMetrics? lastTiming;

  double get averageInferenceMs =>
      successfulRuns == 0 ? 0 : totalInferenceDurationMs / successfulRuns;

  double get averageTotalElapsedMs =>
      successfulRuns == 0 ? 0 : totalElapsedMs / successfulRuns;

  void record(InferenceWorkerResponse response) {
    totalSubmissions++;
    if (response.isSuccess) {
      successfulRuns++;
      totalInferenceDurationMs += response.timing.inferenceDurationMs;
      totalElapsedMs += response.timing.totalElapsedMs;
    } else {
      failedRuns++;
    }
    lastTiming = response.timing;
  }

  Map<String, dynamic> toJson() => {
        'total_submissions': totalSubmissions,
        'successful_runs': successfulRuns,
        'failed_runs': failedRuns,
        'average_inference_ms': averageInferenceMs,
        'average_total_elapsed_ms': averageTotalElapsedMs,
        'last_total_elapsed_ms': lastTiming?.totalElapsedMs,
      };
}
