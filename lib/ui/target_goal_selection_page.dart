import 'package:flutter/material.dart';
import 'package:food_tracker/app/food_tracker_app_state.dart';
import 'package:food_tracker/models/nutrition_goal.dart';
import 'package:food_tracker/services/user_preferences_service.dart';
import 'package:food_tracker/ui/editorial_navigation_hub.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';
import 'package:food_tracker/ui/model_download_page.dart';
import 'package:food_tracker/ui/widgets/goal_option_panel.dart';
import 'package:food_tracker/ui/widgets/meal_capture_scan_button.dart';

/// Onboarding surface for choosing a nutrition trajectory.
class TargetGoalSelectionPage extends StatefulWidget {
  const TargetGoalSelectionPage({
    super.key,
    UserPreferencesService? preferences,
  }) : _preferences = preferences;

  final UserPreferencesService? _preferences;

  @override
  State<TargetGoalSelectionPage> createState() =>
      _TargetGoalSelectionPageState();
}

class _TargetGoalSelectionPageState extends State<TargetGoalSelectionPage> {
  NutritionGoal? _selectedGoal;
  bool _isSaving = false;

  Future<UserPreferencesService> get _preferencesFuture async {
    return widget._preferences ?? await UserPreferencesService.instance;
  }

  void _selectGoal(NutritionGoal goal) {
    setState(() => _selectedGoal = goal);
  }

  Future<void> _continueToScan() async {
    final goal = _selectedGoal;
    if (goal == null || _isSaving) {
      return;
    }

    setState(() => _isSaving = true);

    try {
      final preferences = await _preferencesFuture;
      await preferences.saveNutritionGoal(goal);

      if (!mounted) {
        return;
      }

      final hasModels = FoodTrackerScope.of(context).hasModelAssets;
      final destination = hasModels
          ? const EditorialNavigationHub()
          : const ModelDownloadPage();

      await Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 420),
          reverseTransitionDuration: const Duration(milliseconds: 360),
          pageBuilder: (context, animation, secondaryAnimation) {
            return destination;
          },
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final slide = Tween<Offset>(
              begin: const Offset(1, 0),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic,
              ),
            );

            return SlideTransition(position: slide, child: child);
          },
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSelection = _selectedGoal != null;

    return Scaffold(
      backgroundColor: MealCapturePalette.cream,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 36, 32, 28),
              child: Text(
                'Select your trajectory.',
                style: MealCaptureTypography.serifDisplay(size: 32),
              ),
            ),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(top: 8, bottom: 16),
                children: [
                  for (final goal in NutritionGoal.values)
                    NutritionGoalOptionPanel(
                      goal: goal,
                      isSelected: _selectedGoal == goal,
                      onSelected: _selectGoal,
                    ),
                ],
              ),
            ),
            MealCaptureScanButton(
              label: 'CONTINUE TO SCAN',
              enabled: hasSelection && !_isSaving,
              onPressed: hasSelection ? _continueToScan : null,
            ),
          ],
        ),
      ),
    );
  }
}
