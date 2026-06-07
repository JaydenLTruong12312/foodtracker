import 'dart:async';

import 'package:flutter/services.dart';

/// Listens for Android `onTrimMemory` signals via [EventChannel].
class LowMemorySignalBridge {
  LowMemorySignalBridge({
    EventChannel? channel,
  }) : _channel = channel ?? const EventChannel('food_tracker/memory_events');

  final EventChannel _channel;

  StreamSubscription<dynamic>? _subscription;

  void startListening(void Function(String source) onLowMemory) {
    _subscription ??= _channel.receiveBroadcastStream().listen(
      (event) {
        final source = event?.toString() ?? 'android_trim_memory';
        onLowMemory(source);
      },
      onError: (_) {
        // Channel unavailable on non-Android hosts — ignore gracefully.
      },
    );
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
