import 'package:flutter/material.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

class MealCaptureErrorView extends StatelessWidget {
  const MealCaptureErrorView({
    super.key,
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: MealCaptureTypography.errorBody(),
        ),
      ),
    );
  }
}
