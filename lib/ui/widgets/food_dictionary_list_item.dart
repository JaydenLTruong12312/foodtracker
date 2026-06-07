import 'package:flutter/material.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

class FoodDictionaryListItem extends StatelessWidget {
  const FoodDictionaryListItem({
    super.key,
    required this.foodName,
    required this.metricsLine,
  });

  final String foodName;
  final String metricsLine;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            foodName,
            style: MealCaptureTypography.dictionaryListTitle(),
          ),
          const SizedBox(height: 10),
          Text(
            metricsLine,
            style: MealCaptureTypography.dictionaryMetrics(),
          ),
        ],
      ),
    );
  }
}

String formatFoodMetricsPer100g(Map<String, dynamic> row) {
  final calories = _formatMetric(row['calories_per_100g'], decimals: 0);
  final protein = _formatMetric(row['protein_per_100g']);
  final carbs = _formatMetric(row['carbs_per_100g']);
  final fat = _formatMetric(row['fat_per_100g']);

  return '$calories kcal  •  ${protein}g P  •  ${carbs}g C  •  ${fat}g F';
}

String formatFoodDisplayName(String raw) {
  return raw
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .map(
        (word) => '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
      )
      .join(' ');
}

String _formatMetric(Object? value, {int decimals = 1}) {
  if (value is num) {
    if (decimals == 0) {
      return value.round().toString();
    }
    final text = value.toStringAsFixed(decimals);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }
  return '0';
}
