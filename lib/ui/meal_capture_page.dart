import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:food_tracker/services/food_tracking_coordinator.dart';
import 'package:food_tracker/services/inference/llama_cpp_vision_backend.dart';
import 'package:food_tracker/services/inference/on_device_inference_service.dart';
import 'package:food_tracker/ui/meal_capture_phase.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';
import 'package:food_tracker/ui/widgets/meal_capture_error_view.dart';
import 'package:food_tracker/ui/widgets/meal_capture_idle_view.dart';
import 'package:food_tracker/ui/widgets/meal_capture_processing_view.dart';
import 'package:food_tracker/ui/widgets/meal_capture_results_view.dart';
import 'package:food_tracker/ui/widgets/meal_capture_scan_button.dart';
import 'package:image_picker/image_picker.dart';

/// Editorial meal-scanning surface with offline pipeline orchestration.
class MealCapturePage extends StatefulWidget {
  const MealCapturePage({
    super.key,
    FoodTrackingCoordinator? coordinator,
    this.embeddedInHub = false,
  }) : _coordinator = coordinator;

  final FoodTrackingCoordinator? _coordinator;
  final bool embeddedInHub;

  @override
  State<MealCapturePage> createState() => _MealCapturePageState();
}

class _MealCapturePageState extends State<MealCapturePage> {
  final ValueNotifier<MealCapturePhase> _phase =
      ValueNotifier(MealCapturePhase.idle);
  final ValueNotifier<List<Map<String, dynamic>>> _results =
      ValueNotifier(const []);
  final ValueNotifier<String?> _error = ValueNotifier(null);

  final ImagePicker _picker = ImagePicker();
  final PageController _pageController = PageController();

  late final FoodTrackingCoordinator _coordinator;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _coordinator = widget._coordinator ??
        FoodTrackingCoordinator(
          inference: OnDeviceInferenceService(
            backend: kDebugMode
                ? MockVisionInferenceBackend()
                : LlamaCppVisionBackend(),
          ),
        );
  }

  @override
  void dispose() {
    _phase.dispose();
    _results.dispose();
    _error.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _onScanPressed() async {
    if (_isScanning) {
      return;
    }

    _error.value = null;

    final XFile? capture;
    try {
      capture = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        imageQuality: 92,
      );
    } catch (error) {
      _showError('Camera unavailable.\n$error');
      return;
    }

    if (capture == null) {
      return;
    }

    _isScanning = true;
    _phase.value = MealCapturePhase.processing;

    try {
      final items =
          await _coordinator.processMealCapture(File(capture.path));
      _results.value = items;
      _pageController.jumpToPage(0);
      _phase.value = MealCapturePhase.results;
    } on FoodTrackingException catch (error) {
      _showError(error.message);
    } catch (error) {
      _showError(error.toString());
    } finally {
      _isScanning = false;
    }
  }

  void _showError(String message) {
    _error.value = message;
    _phase.value = MealCapturePhase.idle;
  }

  void _resetToIdle() {
    _error.value = null;
    _results.value = const [];
    _phase.value = MealCapturePhase.idle;
  }

  Future<void> _scanAgain() async {
    _resetToIdle();
    await _onScanPressed();
  }

  @override
  Widget build(BuildContext context) {
    final body = ValueListenableBuilder<MealCapturePhase>(
      valueListenable: _phase,
      builder: (context, phase, _) {
        return ValueListenableBuilder<String?>(
          valueListenable: _error,
          builder: (context, error, __) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: _buildBody(
                      phase: phase,
                      error: error,
                    ),
                  ),
                ),
                MealCaptureScanButton(
                  label: _buttonLabel(phase),
                  enabled: phase != MealCapturePhase.processing,
                  onPressed: phase == MealCapturePhase.results
                      ? _scanAgain
                      : _onScanPressed,
                ),
              ],
            );
          },
        );
      },
    );

    if (widget.embeddedInHub) {
      return ColoredBox(
        color: MealCapturePalette.cream,
        child: body,
      );
    }

    return Scaffold(
      backgroundColor: MealCapturePalette.cream,
      body: SafeArea(child: body),
    );
  }

  Widget _buildBody({
    required MealCapturePhase phase,
    required String? error,
  }) {
    if (error != null && phase == MealCapturePhase.idle) {
      return MealCaptureErrorView(
        key: const ValueKey('error'),
        message: error,
      );
    }

    return switch (phase) {
      MealCapturePhase.idle => const MealCaptureIdleView(
          key: ValueKey('idle'),
        ),
      MealCapturePhase.processing => const MealCaptureProcessingView(
          key: ValueKey('processing'),
        ),
      MealCapturePhase.results => ValueListenableBuilder<List<Map<String, dynamic>>>(
          key: const ValueKey('results'),
          valueListenable: _results,
          builder: (context, items, _) {
            return MealCaptureResultsView(
              items: items,
              pageController: _pageController,
            );
          },
        ),
    };
  }

  String _buttonLabel(MealCapturePhase phase) {
    return switch (phase) {
      MealCapturePhase.results => 'SCAN AGAIN',
      _ => 'SCAN',
    };
  }
}
