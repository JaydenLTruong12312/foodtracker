import 'package:flutter/widgets.dart';
import 'package:food_tracker/services/inference/local_model_lifecycle_controller.dart';

/// Bridges Flutter lifecycle + memory pressure into [LocalModelLifecycleController].
class LocalModelLifecycleBinding extends WidgetsBindingObserver {
  LocalModelLifecycleBinding({
    LocalModelLifecycleController? controller,
  }) : _controller = controller ?? LocalModelLifecycleController.instance;

  final LocalModelLifecycleController _controller;

  void attach() {
    WidgetsBinding.instance.addObserver(this);
    _controller.startMemoryMonitoring();
  }

  void detach() {
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didHaveMemoryPressure() {
    _controller.handleMemoryPressure();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      // Final lifecycle transition — release model memory but keep prefs/DB session.
      _controller.emergencyCleanup(reason: 'App lifecycle detached');
    }
  }
}
