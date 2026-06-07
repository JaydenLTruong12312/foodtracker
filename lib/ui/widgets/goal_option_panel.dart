import 'package:flutter/material.dart';
import 'package:food_tracker/models/nutrition_goal.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

class GoalOptionPanel extends StatelessWidget {
  const GoalOptionPanel({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  static const Duration _animationDuration = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: _animationDuration,
        curve: Curves.easeOutCubic,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        color: isSelected ? MealCapturePalette.selectedTint : Colors.transparent,
        child: AnimatedDefaultTextStyle(
          duration: _animationDuration,
          curve: Curves.easeOutCubic,
          style: MealCaptureTypography.goalOptionTitle(
            weight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

/// Maps a [NutritionGoal] to its editorial option panel.
class NutritionGoalOptionPanel extends StatelessWidget {
  const NutritionGoalOptionPanel({
    super.key,
    required this.goal,
    required this.isSelected,
    required this.onSelected,
  });

  final NutritionGoal goal;
  final bool isSelected;
  final ValueChanged<NutritionGoal> onSelected;

  @override
  Widget build(BuildContext context) {
    return GoalOptionPanel(
      label: goal.label,
      isSelected: isSelected,
      onTap: () => onSelected(goal),
    );
  }
}
