import 'dart:convert';

import 'package:food_tracker/services/inference/inference_exceptions.dart';
import 'package:food_tracker/services/inference/json_schema_grammar_engine.dart';

/// Parsed food item returned by the on-device VLM.
class DetectedFoodItem {
  const DetectedFoodItem({
    required this.item,
    required this.estimatedGrams,
  });

  final String item;
  final num estimatedGrams;

  Map<String, dynamic> toJson() => {
        'item': item,
        'estimated_grams': estimatedGrams,
      };

  factory DetectedFoodItem.fromJson(Map<String, dynamic> json) {
    final item = json['item'];
    final grams = json['estimated_grams'];
    if (item is! String || item.trim().isEmpty) {
      throw InferenceResponseFormatException(
        'Each object must include a non-empty "item" string.',
      );
    }
    if (grams is! num || grams.isNegative) {
      throw InferenceResponseFormatException(
        '"estimated_grams" must be a non-negative number.',
      );
    }
    return DetectedFoodItem(
      item: item.trim().toLowerCase(),
      estimatedGrams: grams,
    );
  }
}

/// Validates and minifies model output against the food-detection schema.
abstract final class FoodDetectionSchema {
  /// Strips accidental markdown, parses JSON, validates schema, returns minified JSON.
  static String sanitizeAndValidate(String rawModelOutput) {
    final trimmed = rawModelOutput.trim();
    if (trimmed.isEmpty) {
      throw InferenceResponseFormatException('Model output was empty.');
    }

    final items =
        JsonSchemaGrammarEngine.instance.parseModelOutput(rawModelOutput);

    final compact = trimmed.replaceAll(RegExp(r'\s+'), '');
    final isExplicitEmpty = compact == '[]' ||
        compact.endsWith('[]') && items.isEmpty;

    if (items.isEmpty && !isExplicitEmpty) {
      throw InferenceResponseFormatException(
        'Model output could not be parsed into $expectedShape.',
      );
    }

    return jsonEncode(items);
  }

  static const String expectedShape =
      JsonSchemaGrammarEngine.expectedFoodListShape;

  static List<DetectedFoodItem> parseItems(String validatedJson) {
    final decoded = jsonDecode(validatedJson) as List<dynamic>;
    return decoded
        .map((entry) => DetectedFoodItem.fromJson(
              Map<String, dynamic>.from(entry as Map),
            ))
        .toList();
  }
}
