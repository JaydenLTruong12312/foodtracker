/// Per-100g nutrition values used when a VLM item is absent from SQLite.
class UnknownFoodDefaults {
  const UnknownFoodDefaults({
    this.caloriesPer100g = 150.0,
    this.proteinPer100g = 5.0,
    this.carbsPer100g = 15.0,
    this.fatPer100g = 7.0,
  });

  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
}

/// Absolute macronutrients for a weighed portion.
class PortionNutrition {
  const PortionNutrition({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final double calories;
  final double protein;
  final double carbs;
  final double fat;
}

/// Converts per-100g reference values into absolute portion macros.
abstract final class MealNutritionCalculator {
  static PortionNutrition calculatePortion({
    required num weightGrams,
    required num caloriesPer100g,
    required num proteinPer100g,
    required num carbsPer100g,
    required num fatPer100g,
  }) {
    if (weightGrams.isNegative) {
      throw ArgumentError.value(weightGrams, 'weightGrams', 'must be non-negative');
    }

    final factor = weightGrams / 100;
    return PortionNutrition(
      calories: _round(caloriesPer100g * factor),
      protein: _round(proteinPer100g * factor),
      carbs: _round(carbsPer100g * factor),
      fat: _round(fatPer100g * factor),
    );
  }

  static double _round(num value) =>
      double.parse(value.toStringAsFixed(1));
}
