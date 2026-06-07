import 'package:flutter/material.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

class MealCaptureIdleView extends StatelessWidget {
  const MealCaptureIdleView({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Text(
          'Scan your meal.',
          textAlign: TextAlign.center,
          style: MealCaptureTypography.serifDisplay(),
        ),
      ),
    );
  }
}
