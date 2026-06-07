import 'package:flutter/material.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

class MealCaptureScanButton extends StatelessWidget {
  const MealCaptureScanButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isEnabled = enabled && onPressed != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 40),
      child: GestureDetector(
        onTap: isEnabled ? onPressed : null,
        behavior: HitTestBehavior.opaque,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 220),
          opacity: isEnabled ? 1 : 0.35,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 22),
            color: MealCapturePalette.offBlack,
            alignment: Alignment.center,
            child: Text(
              label,
              style: MealCaptureTypography.scanButtonLabel(),
            ),
          ),
        ),
      ),
    );
  }
}
