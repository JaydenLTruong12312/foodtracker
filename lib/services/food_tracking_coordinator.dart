import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:food_tracker/database/nutrition_database_helper.dart';
import 'package:food_tracker/services/image_optimization_service.dart';
import 'package:food_tracker/services/inference/food_detection_schema.dart';
import 'package:food_tracker/services/inference/inference_exceptions.dart';
import 'package:food_tracker/services/inference/on_device_inference_service.dart';
import 'package:food_tracker/services/meal_nutrition_calculator.dart';

/// Thrown when the meal capture pipeline fails.
class FoodTrackingException implements Exception {
  FoodTrackingException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() {
    if (cause == null) {
      return 'FoodTrackingException: $message';
    }
    return 'FoodTrackingException: $message ($cause)';
  }
}

/// Orchestrates image prep, on-device VLM inference, and nutrition lookup.
class FoodTrackingCoordinator {
  FoodTrackingCoordinator({
    ImageOptimizationService? imageOptimization,
    OnDeviceInferenceService? inference,
    NutritionDatabaseHelper? nutritionDatabase,
    UnknownFoodDefaults unknownDefaults = const UnknownFoodDefaults(),
  })  : _imageOptimization =
            imageOptimization ?? const ImageOptimizationService(),
        _inference = inference ?? OnDeviceInferenceService(),
        _nutritionDatabase =
            nutritionDatabase ?? NutritionDatabaseHelper.instance,
        _unknownDefaults = unknownDefaults;

  static const String _logName = 'FoodTrackingCoordinator';

  final ImageOptimizationService _imageOptimization;
  final OnDeviceInferenceService _inference;
  final NutritionDatabaseHelper _nutritionDatabase;
  final UnknownFoodDefaults _unknownDefaults;

  /// Runs the full offline meal-capture pipeline and returns enriched items.
  ///
  /// Each map contains:
  /// - `item` — VLM-detected food name
  /// - `weight` — estimated grams
  /// - `calories`, `protein`, `carbs`, `fat` — absolute values for the portion
  /// - `is_unknown_item` — `true` when SQLite has no match (defaults applied)
  /// - `matched_food_name` — dictionary match, or `null` when unknown
  Future<List<Map<String, dynamic>>> processMealCapture(
    File rawCameraFile,
  ) async {
    File? optimizedImage;

    try {
      _log('Starting meal capture pipeline for "${rawCameraFile.path}".');

      optimizedImage =
          await _imageOptimization.prepareImageForVLM(rawCameraFile);

      if (!_inference.isInitialized) {
        await _inference.initialize();
      }

      final jsonOutput = await _inference.analyzeFoodImage(optimizedImage);
      final detectedItems = FoodDetectionSchema.parseItems(jsonOutput);

      if (detectedItems.isEmpty) {
        _log('VLM returned no food items.');
        return const [];
      }

      final enrichedItems = <Map<String, dynamic>>[];
      for (final detected in detectedItems) {
        enrichedItems.add(
          await _enrichDetectedItem(detected),
        );
      }

      _log('Pipeline complete: ${enrichedItems.length} item(s) enriched.');
      return enrichedItems;
    } on ImageOptimizationException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        FoodTrackingException('Image optimization failed.', cause: error),
        stackTrace,
      );
    } on InferenceException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        FoodTrackingException('On-device inference failed.', cause: error),
        stackTrace,
      );
    } on NutritionDatabaseException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        FoodTrackingException('Nutrition lookup failed.', cause: error),
        stackTrace,
      );
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        FoodTrackingException('Meal capture pipeline failed.', cause: error),
        stackTrace,
      );
    } finally {
      if (optimizedImage != null) {
        unawaited(_deleteTempFile(optimizedImage));
      }
    }
  }

  Future<Map<String, dynamic>> _enrichDetectedItem(
    DetectedFoodItem detected,
  ) async {
    final dictionaryRow =
        await _nutritionDatabase.lookupFoodItem(detected.item);

    if (dictionaryRow == null) {
      _log(
        'No dictionary match for "${detected.item}"; applying safe defaults.',
        level: 900,
      );
      return _buildUnknownItem(detected);
    }

    final portion = MealNutritionCalculator.calculatePortion(
      weightGrams: detected.estimatedGrams,
      caloriesPer100g: _asDouble(dictionaryRow['calories_per_100g']),
      proteinPer100g: _asDouble(dictionaryRow['protein_per_100g']),
      carbsPer100g: _asDouble(dictionaryRow['carbs_per_100g']),
      fatPer100g: _asDouble(dictionaryRow['fat_per_100g']),
    );

    return {
      'item': detected.item,
      'weight': _roundWeight(detected.estimatedGrams),
      'calories': portion.calories,
      'protein': portion.protein,
      'carbs': portion.carbs,
      'fat': portion.fat,
      'is_unknown_item': false,
      'matched_food_name': dictionaryRow['food_name'] as String?,
    };
  }

  Map<String, dynamic> _buildUnknownItem(DetectedFoodItem detected) {
    final portion = MealNutritionCalculator.calculatePortion(
      weightGrams: detected.estimatedGrams,
      caloriesPer100g: _unknownDefaults.caloriesPer100g,
      proteinPer100g: _unknownDefaults.proteinPer100g,
      carbsPer100g: _unknownDefaults.carbsPer100g,
      fatPer100g: _unknownDefaults.fatPer100g,
    );

    return {
      'item': detected.item,
      'weight': _roundWeight(detected.estimatedGrams),
      'calories': portion.calories,
      'protein': portion.protein,
      'carbs': portion.carbs,
      'fat': portion.fat,
      'is_unknown_item': true,
      'matched_food_name': null,
    };
  }

  double _asDouble(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    throw FoodTrackingException('Expected numeric nutrition value, got $value.');
  }

  double _roundWeight(num grams) =>
      double.parse(grams.toStringAsFixed(1));

  Future<void> _deleteTempFile(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (error) {
      _log('Failed to delete temp image "${file.path}": $error', level: 900);
    }
  }

  void _log(String message, {int level = 800}) {
    developer.log(message, name: _logName, level: level);
    if (kDebugMode) {
      debugPrint('[$_logName] $message');
    }
  }
}
