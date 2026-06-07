import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/services/food_tracking_coordinator.dart';
import 'package:food_tracker/services/meal_nutrition_calculator.dart';
import 'package:mocktail/mocktail.dart';

import 'mocks/coordinator_mocks.dart';

void main() {
  late MockImageOptimizationService mockImageOptimization;
  late MockOnDeviceInferenceService mockInference;
  late MockNutritionDatabaseHelper mockNutritionDatabase;
  late FoodTrackingCoordinator coordinator;

  late Directory tempDir;
  late File rawCameraFile;
  late File optimizedFile;

  setUpAll(() {
    registerFallbackValue(File('fallback.raw.jpg'));
    registerFallbackValue(File('fallback.optimized.jpg'));
  });

  setUp(() async {
    mockImageOptimization = MockImageOptimizationService();
    mockInference = MockOnDeviceInferenceService();
    mockNutritionDatabase = MockNutritionDatabaseHelper();

    coordinator = FoodTrackingCoordinator(
      imageOptimization: mockImageOptimization,
      inference: mockInference,
      nutritionDatabase: mockNutritionDatabase,
    );

    tempDir = await Directory.systemTemp.createTemp('food_tracker_test_');
    rawCameraFile = File('${tempDir.path}/raw_camera.jpg');
    optimizedFile = File('${tempDir.path}/optimized_vlm.jpg');
    await rawCameraFile.writeAsBytes(const [0xFF, 0xD8, 0xFF]);
    await optimizedFile.writeAsBytes(const [0xFF, 0xD8, 0xFF]);

    when(() => mockInference.isInitialized).thenReturn(true);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('FoodTrackingCoordinator', () {
    test('Successful Meal Scan and DB Calculation', () async {
      const vlmJson =
          '[{"item":"chicken breast","estimated_grams":200}]';

      when(() => mockImageOptimization.prepareImageForVLM(rawCameraFile))
          .thenAnswer((_) async => optimizedFile);

      when(() => mockInference.analyzeFoodImage(optimizedFile))
          .thenAnswer((_) async => vlmJson);

      when(() => mockNutritionDatabase.lookupFoodItem('chicken breast'))
          .thenAnswer(
        (_) async => {
          'id': 1,
          'food_name': 'chicken breast',
          'calories_per_100g': 165.0,
          'protein_per_100g': 31.0,
          'carbs_per_100g': 0.0,
          'fat_per_100g': 3.6,
        },
      );

      final results = await coordinator.processMealCapture(rawCameraFile);

      expect(results, hasLength(1));

      final item = results.first;
      expect(item['item'], 'chicken breast');
      expect(item['weight'], 200.0);
      expect(item['calories'], 330.0);
      expect(item['protein'], 62.0);
      expect(item['carbs'], 0.0);
      expect(item['fat'], 7.2);
      expect(item['is_unknown_item'], isFalse);
      expect(item['matched_food_name'], 'chicken breast');

      verify(() => mockImageOptimization.prepareImageForVLM(rawCameraFile))
          .called(1);
      verify(() => mockInference.analyzeFoodImage(optimizedFile)).called(1);
      verify(() => mockNutritionDatabase.lookupFoodItem('chicken breast'))
          .called(1);
      verifyNever(() => mockInference.initialize(config: any(named: 'config')));
    });

    test(
      'Unknown VLM ingredient missing from database receives fallback values',
      () async {
        const unknownItem = 'luminescent space kelp';
        const vlmJson =
            '[{"item":"$unknownItem","estimated_grams":200}]';

        when(() => mockImageOptimization.prepareImageForVLM(rawCameraFile))
            .thenAnswer((_) async => optimizedFile);

        when(() => mockInference.analyzeFoodImage(optimizedFile))
            .thenAnswer((_) async => vlmJson);

        when(() => mockNutritionDatabase.lookupFoodItem(unknownItem))
            .thenAnswer((_) async => null);

        const defaults = UnknownFoodDefaults();
        final expected = MealNutritionCalculator.calculatePortion(
          weightGrams: 200,
          caloriesPer100g: defaults.caloriesPer100g,
          proteinPer100g: defaults.proteinPer100g,
          carbsPer100g: defaults.carbsPer100g,
          fatPer100g: defaults.fatPer100g,
        );

        final results = await coordinator.processMealCapture(rawCameraFile);

        expect(results, hasLength(1));

        final item = results.first;
        expect(item['item'], unknownItem);
        expect(item['weight'], 200.0);
        expect(item['is_unknown_item'], isTrue);
        expect(item['matched_food_name'], isNull);
        expect(item['calories'], expected.calories);
        expect(item['protein'], expected.protein);
        expect(item['carbs'], expected.carbs);
        expect(item['fat'], expected.fat);

        verify(() => mockNutritionDatabase.lookupFoodItem(unknownItem))
            .called(1);
      },
    );

    test('Initializes inference when not yet loaded', () async {
      when(() => mockInference.isInitialized).thenReturn(false);
      when(() => mockInference.initialize(config: any(named: 'config')))
          .thenAnswer((_) async {});

      when(() => mockImageOptimization.prepareImageForVLM(rawCameraFile))
          .thenAnswer((_) async => optimizedFile);

      when(() => mockInference.analyzeFoodImage(optimizedFile))
          .thenAnswer((_) async => '[]');

      await coordinator.processMealCapture(rawCameraFile);

      verify(() => mockInference.initialize(config: any(named: 'config')))
          .called(1);
    });

    test('Returns empty list when VLM detects no foods', () async {
      when(() => mockImageOptimization.prepareImageForVLM(rawCameraFile))
          .thenAnswer((_) async => optimizedFile);

      when(() => mockInference.analyzeFoodImage(optimizedFile))
          .thenAnswer((_) async => '[]');

      final results = await coordinator.processMealCapture(rawCameraFile);

      expect(results, isEmpty);
      verifyNever(
        () => mockNutritionDatabase.lookupFoodItem(any()),
      );
    });
  });
}
