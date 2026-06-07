import 'package:flutter/widgets.dart';
import 'package:food_tracker/models/nutrition_goal.dart';
import 'package:food_tracker/services/inference/local_model_discovery_service.dart';
import 'package:food_tracker/services/user_preferences_service.dart';

/// Immutable snapshot of offline pipeline configuration resolved at startup.
class FoodTrackerAppState {
  const FoodTrackerAppState({
    required this.preferences,
    required this.modelAssets,
  });

  final UserPreferencesService preferences;

  /// `{ gguf: path, mmproj: path }` when side-loaded assets pass integrity checks.
  final Map<String, String>? modelAssets;

  bool get hasSelectedGoal => preferences.hasSelectedGoal;

  NutritionGoal? get nutritionGoal => preferences.getNutritionGoal();

  bool get hasModelAssets => modelAssets != null;

  String? get ggufPath => modelAssets?[LocalModelDiscoveryService.ggufPathKey];

  String? get mmprojPath =>
      modelAssets?[LocalModelDiscoveryService.mmprojPathKey];
}

/// Provides [FoodTrackerAppState] to the widget hierarchy.
class FoodTrackerScope extends InheritedWidget {
  const FoodTrackerScope({
    super.key,
    required this.state,
    required super.child,
  });

  final FoodTrackerAppState state;

  static FoodTrackerAppState of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<FoodTrackerScope>();
    assert(scope != null, 'FoodTrackerScope not found in widget tree.');
    return scope!.state;
  }

  static FoodTrackerAppState? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<FoodTrackerScope>()
        ?.state;
  }

  @override
  bool updateShouldNotify(FoodTrackerScope oldWidget) {
    return oldWidget.state != state;
  }
}
