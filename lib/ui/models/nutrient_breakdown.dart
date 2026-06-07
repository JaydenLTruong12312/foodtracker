import 'package:food_tracker/ui/widgets/meal_result_formatters.dart';

/// Absolute macros plus energy-share percentages for a meal item.
class NutrientBreakdown {
  const NutrientBreakdown({
    required this.title,
    required this.weightGrams,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.proteinPercent,
    required this.carbsPercent,
    required this.fatPercent,
    required this.isUnknownItem,
  });

  final String title;
  final double weightGrams;
  final double calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final int proteinPercent;
  final int carbsPercent;
  final int fatPercent;
  final bool isUnknownItem;

  factory NutrientBreakdown.fromMealItem(Map<String, dynamic> item) {
    final protein = _asDouble(item['protein']);
    final carbs = _asDouble(item['carbs']);
    final fat = _asDouble(item['fat']);

    final proteinKcal = protein * 4;
    final carbsKcal = carbs * 4;
    final fatKcal = fat * 9;
    final macroCalories = proteinKcal + carbsKcal + fatKcal;

    int percent(double macroKcal) {
      if (macroCalories <= 0) {
        return 0;
      }
      return ((macroKcal / macroCalories) * 100).round();
    }

    return NutrientBreakdown(
      title: formatMealDisplayTitle(item),
      weightGrams: _asDouble(item['weight']),
      calories: _asDouble(item['calories']),
      proteinGrams: protein,
      carbsGrams: carbs,
      fatGrams: fat,
      proteinPercent: percent(proteinKcal),
      carbsPercent: percent(carbsKcal),
      fatPercent: percent(fatKcal),
      isUnknownItem: item['is_unknown_item'] == true,
    );
  }

  static double _asDouble(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    return 0;
  }
}

String formatMacroGrams(double grams) {
  if (grams == grams.roundToDouble()) {
    return '${grams.round()}g';
  }
  return '${grams.toStringAsFixed(1)}g';
}

String formatCalories(double calories) {
  return '${calories.round()} kcal';
}

String formatWeight(double grams) {
  if (grams == grams.roundToDouble()) {
    return '${grams.round()}g';
  }
  return '${grams.toStringAsFixed(1)}g';
}
