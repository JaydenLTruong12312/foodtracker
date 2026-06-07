import 'package:food_tracker/models/nutrition_goal.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists lightweight user configuration on device.
class UserPreferencesService {
  UserPreferencesService(this._preferences);

  static const String _nutritionGoalKey = 'nutrition_goal';

  final SharedPreferences _preferences;

  static UserPreferencesService? _instance;

  /// Clears cached singleton — test harness only.
  static void resetInstanceForTest() {
    _instance = null;
  }

  static Future<UserPreferencesService> get instance async {
    _instance ??= UserPreferencesService(await SharedPreferences.getInstance());
    return _instance!;
  }

  Future<void> saveNutritionGoal(NutritionGoal goal) async {
    await _preferences.setString(_nutritionGoalKey, goal.storageKey);
  }

  NutritionGoal? getNutritionGoal() {
    return NutritionGoal.fromStorageKey(
      _preferences.getString(_nutritionGoalKey),
    );
  }

  bool get hasSelectedGoal =>
      _preferences.containsKey(_nutritionGoalKey) &&
      getNutritionGoal() != null;
}
