import 'package:food_tracker/database/nutrition_database_helper.dart';
import 'package:food_tracker/services/image_optimization_service.dart';
import 'package:food_tracker/services/inference/on_device_inference_service.dart';
import 'package:mocktail/mocktail.dart';

class MockImageOptimizationService extends Mock
    implements ImageOptimizationService {}

class MockOnDeviceInferenceService extends Mock
    implements OnDeviceInferenceService {}

class MockNutritionDatabaseHelper extends Mock
    implements NutritionDatabaseHelper {}
