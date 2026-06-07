import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/app/food_tracker_app_state.dart';
import 'package:food_tracker/main.dart';
import 'package:food_tracker/services/user_preferences_service.dart';
import 'package:food_tracker/ui/editorial_navigation_hub.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';
import 'package:food_tracker/ui/model_download_page.dart';
import 'package:food_tracker/ui/target_goal_selection_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FoodTrackerApp bootstrap', () {
    setUp(() {
      UserPreferencesService.resetInstanceForTest();
      SharedPreferences.setMockInitialValues({});
    });

    test('editorial palette constants are defined', () {
      expect(MealCapturePalette.cream, const Color(0xFFFBFBF9));
      expect(MealCapturePalette.offBlack, const Color(0xFF111111));
    });

    testWidgets('routes returning users without models to ModelDownloadPage', (
      tester,
    ) async {
      UserPreferencesService.resetInstanceForTest();
      SharedPreferences.setMockInitialValues({
        'nutrition_goal': 'lean_maintenance',
      });

      final preferences = await UserPreferencesService.instance;
      final state = FoodTrackerAppState(
        preferences: preferences,
        modelAssets: null,
      );

      await tester.pumpWidget(FoodTrackerApp(state: state));
      await tester.pumpAndSettle();

      expect(find.byType(ModelDownloadPage), findsOneWidget);
      expect(find.byType(EditorialNavigationHub), findsNothing);
    });

    testWidgets('routes returning users with models to EditorialNavigationHub', (
      tester,
    ) async {
      UserPreferencesService.resetInstanceForTest();
      SharedPreferences.setMockInitialValues({
        'nutrition_goal': 'lean_maintenance',
      });

      final preferences = await UserPreferencesService.instance;
      final state = FoodTrackerAppState(
        preferences: preferences,
        modelAssets: {
          'gguf': r'C:\fake\qwen2-vl-2b-instruct-q4_k_m.gguf',
          'mmproj': r'C:\fake\qwen2-vl-2b-instruct-mmproj-f16.gguf',
        },
      );

      await tester.pumpWidget(FoodTrackerApp(state: state));
      await tester.pumpAndSettle();

      expect(find.byType(EditorialNavigationHub), findsOneWidget);
      expect(find.byType(ModelDownloadPage), findsNothing);
    });

    testWidgets('routes first-time users to goal selection', (tester) async {
      final preferences = await UserPreferencesService.instance;
      final state = FoodTrackerAppState(
        preferences: preferences,
        modelAssets: null,
      );

      await tester.pumpWidget(FoodTrackerApp(state: state));
      await tester.pumpAndSettle();

      expect(find.byType(TargetGoalSelectionPage), findsOneWidget);
      expect(find.byType(EditorialNavigationHub), findsNothing);
    });
  });
}
