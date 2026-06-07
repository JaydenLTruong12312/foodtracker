/// Base class for on-device vision inference failures.
class InferenceException implements Exception {
  InferenceException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() {
    if (cause == null) {
      return 'InferenceException: $message';
    }
    return 'InferenceException: $message ($cause)';
  }
}

/// Raised when the device exhausts RAM while loading or running the model.
class InferenceOutOfMemoryException extends InferenceException {
  InferenceOutOfMemoryException(super.message, {super.cause});
}

/// Raised when model files are missing or the native backend is unavailable.
class InferenceInitializationException extends InferenceException {
  InferenceInitializationException(super.message, {super.cause});
}

/// Raised when the model response is not valid food-detection JSON.
class InferenceResponseFormatException extends InferenceException {
  InferenceResponseFormatException(super.message, {super.cause});
}
