import 'package:flutter/material.dart';
import 'package:food_tracker/app/food_tracker_app_state.dart';
import 'package:food_tracker/database/nutrition_database_helper.dart';
import 'package:food_tracker/services/inference/local_model_discovery_service.dart';
import 'package:food_tracker/services/inference/local_model_lifecycle_binding.dart';
import 'package:food_tracker/services/user_preferences_service.dart';
import 'package:food_tracker/ui/editorial_navigation_hub.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';
import 'package:food_tracker/ui/model_download_page.dart';
import 'package:food_tracker/ui/target_goal_selection_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await NutritionDatabaseHelper.instance.initialize();

  final preferences = await UserPreferencesService.instance;
  final modelAssets =
      await LocalModelDiscoveryService.instance.locateModelAssets();

  final appState = FoodTrackerAppState(
    preferences: preferences,
    modelAssets: modelAssets,
  );

  LocalModelLifecycleBinding().attach();

  runApp(FoodTrackerApp(state: appState));
}

/// Root application shell — editorial theme + scoped offline configuration.
class FoodTrackerApp extends StatelessWidget {
  const FoodTrackerApp({
    super.key,
    required this.state,
  });

  final FoodTrackerAppState state;

  @override
  Widget build(BuildContext context) {
    return FoodTrackerScope(
      state: state,
      child: MaterialApp(
        title: 'Food Tracker',
        debugShowCheckedModeBanner: false,
        theme: _editorialTheme(),
        home: const AppEntryGate(),
      ),
    );
  }

  ThemeData _editorialTheme() {
    const cream = MealCapturePalette.cream;
    const offBlack = MealCapturePalette.offBlack;
    const muted = MealCapturePalette.mutedGrey;

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: cream,
      canvasColor: cream,
      primaryColor: offBlack,
      colorScheme: const ColorScheme.light(
        primary: offBlack,
        onPrimary: MealCapturePalette.white,
        surface: cream,
        onSurface: offBlack,
        secondary: muted,
        onSecondary: offBlack,
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      dividerColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: cream,
        foregroundColor: offBlack,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: MealCaptureTypography.serifDisplay(size: 22),
      ),
      textTheme: TextTheme(
        displayLarge: MealCaptureTypography.serifDisplay(size: 48),
        displayMedium: MealCaptureTypography.serifHeadline(),
        displaySmall: MealCaptureTypography.serifDisplay(size: 28),
        headlineLarge: MealCaptureTypography.serifDisplay(size: 32),
        headlineMedium: MealCaptureTypography.statusSerif(),
        headlineSmall: MealCaptureTypography.statusSerif(
          color: muted,
        ),
        titleLarge: MealCaptureTypography.goalOptionTitle(),
        titleMedium: MealCaptureTypography.dictionaryListTitle(),
        bodyLarge: MealCaptureTypography.statusSerif(),
        bodyMedium: MealCaptureTypography.errorBody(),
        bodySmall: MealCaptureTypography.metricsMono(),
        labelLarge: MealCaptureTypography.scanButtonLabel(
          color: offBlack,
        ),
        labelMedium: MealCaptureTypography.textLink(),
        labelSmall: MealCaptureTypography.navLabel(active: false),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: offBlack,
        selectionColor: offBlack.withValues(alpha: 0.12),
        selectionHandleColor: offBlack,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: cream,
        elevation: 0,
        selectedItemColor: offBlack,
        unselectedItemColor: muted,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: offBlack,
          foregroundColor: MealCapturePalette.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          textStyle: MealCaptureTypography.scanButtonLabel(),
        ),
      ),
    );
  }
}

/// Routes to onboarding or the main editorial shell based on saved goal prefs.
class AppEntryGate extends StatelessWidget {
  const AppEntryGate({super.key});

  @override
  Widget build(BuildContext context) {
    final state = FoodTrackerScope.of(context);

    if (!state.hasSelectedGoal) {
      return TargetGoalSelectionPage(preferences: state.preferences);
    }

    if (!state.hasModelAssets) {
      return const ModelDownloadPage();
    }

    return const EditorialNavigationHub();
  }
}
