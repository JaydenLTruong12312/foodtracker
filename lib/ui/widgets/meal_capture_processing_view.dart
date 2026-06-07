import 'dart:async';

import 'package:flutter/material.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

class MealCaptureProcessingView extends StatefulWidget {
  const MealCaptureProcessingView({super.key});

  @override
  State<MealCaptureProcessingView> createState() =>
      _MealCaptureProcessingViewState();
}

class _MealCaptureProcessingViewState extends State<MealCaptureProcessingView>
    with SingleTickerProviderStateMixin {
  static const Duration _holdDuration = Duration(milliseconds: 2200);
  static const Duration _fadeDuration = Duration(milliseconds: 900);

  static const _statusMessages = [
    'Analyzing pixels…',
    'Identifying foods…',
    'Matching local nutrition database…',
    'Calculating macros…',
  ];

  late final Timer _timer;
  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  int _index = 0;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: _fadeDuration,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.value = 1;
    _timer = Timer.periodic(_holdDuration, (_) => _advanceStatus());
  }

  @override
  void dispose() {
    _timer.cancel();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _advanceStatus() async {
    if (!mounted) {
      return;
    }

    await _fadeController.reverse();
    if (!mounted) {
      return;
    }

    setState(() {
      _index = (_index + 1) % _statusMessages.length;
    });

    await _fadeController.forward();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Text(
            _statusMessages[_index],
            textAlign: TextAlign.center,
            style: MealCaptureTypography.statusSerif(),
          ),
        ),
      ),
    );
  }
}
