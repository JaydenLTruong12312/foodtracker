import 'dart:async';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Offline SQLite store for common food nutrition data (per 100 g).
class NutritionDatabaseHelper {
  NutritionDatabaseHelper._();

  static final NutritionDatabaseHelper instance = NutritionDatabaseHelper._();

  static const String _databaseName = 'nutrition.db';
  static const int _databaseVersion = 1;
  static const String tableFoodDictionary = 'food_dictionary';

  Database? _database;

  /// Shared open future so concurrent callers await a single [openDatabase].
  Future<Database>? _opening;

  static const List<Map<String, Object>> _seedFoods = [
    {
      'food_name': 'chicken breast',
      'calories_per_100g': 165.0,
      'protein_per_100g': 31.0,
      'carbs_per_100g': 0.0,
      'fat_per_100g': 3.6,
    },
    {
      'food_name': 'white rice',
      'calories_per_100g': 130.0,
      'protein_per_100g': 2.7,
      'carbs_per_100g': 28.0,
      'fat_per_100g': 0.3,
    },
    {
      'food_name': 'banana',
      'calories_per_100g': 89.0,
      'protein_per_100g': 1.1,
      'carbs_per_100g': 23.0,
      'fat_per_100g': 0.3,
    },
    {
      'food_name': 'broccoli',
      'calories_per_100g': 34.0,
      'protein_per_100g': 2.8,
      'carbs_per_100g': 7.0,
      'fat_per_100g': 0.4,
    },
    {
      'food_name': 'olive oil',
      'calories_per_100g': 884.0,
      'protein_per_100g': 0.0,
      'carbs_per_100g': 0.0,
      'fat_per_100g': 100.0,
    },
  ];

  /// Eagerly opens the database. Call once during app startup if desired.
  Future<void> initialize() async {
    await database;
  }

  /// Returns the open [Database], creating it on first access.
  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }

    _opening ??= _openDatabase();
    try {
      _database = await _opening!;
      return _database!;
    } catch (error) {
      _opening = null;
      rethrow;
    }
  }

  Future<Database> _openDatabase() async {
    final directory = await getDatabasesPath();
    final path = join(directory, _databaseName);

    try {
      return await openDatabase(
        path,
        version: _databaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
      );
    } on DatabaseException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        NutritionDatabaseException(
          'Failed to open nutrition database at $path',
          error,
        ),
        stackTrace,
      );
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableFoodDictionary (
        id INTEGER PRIMARY KEY,
        food_name TEXT NOT NULL,
        calories_per_100g REAL NOT NULL,
        protein_per_100g REAL NOT NULL,
        carbs_per_100g REAL NOT NULL,
        fat_per_100g REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_food_dictionary_food_name
      ON $tableFoodDictionary (food_name COLLATE NOCASE)
    ''');

    await _seedFoodDictionary(db);
  }

  Future<void> _seedFoodDictionary(Database db) async {
    final batch = db.batch();
    for (final food in _seedFoods) {
      batch.insert(tableFoodDictionary, food);
    }
    await batch.commit(noResult: true);
  }

  /// Returns all foods when [query] is empty; otherwise performs a live fuzzy search.
  Future<List<Map<String, dynamic>>> searchFoodItems(String query) async {
    final trimmed = query.trim();

    try {
      final db = await database;

      if (trimmed.isEmpty) {
        return db.query(
          tableFoodDictionary,
          orderBy: 'food_name COLLATE NOCASE ASC',
        );
      }

      final likePattern = '%${_escapeLike(trimmed)}%';
      return db.rawQuery(
        '''
        SELECT
          id,
          food_name,
          calories_per_100g,
          protein_per_100g,
          carbs_per_100g,
          fat_per_100g
        FROM $tableFoodDictionary
        WHERE food_name LIKE ? ESCAPE '\\' COLLATE NOCASE
        ORDER BY
          CASE WHEN LOWER(food_name) = LOWER(?) THEN 0 ELSE 1 END,
          LENGTH(food_name) ASC,
          food_name COLLATE NOCASE ASC
        ''',
        [likePattern, trimmed],
      );
    } on DatabaseException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        NutritionDatabaseException(
          'Failed to search food dictionary for "$trimmed"',
          error,
        ),
        stackTrace,
      );
    }
  }

  /// Inserts a new food row after validating nutrition values.
  Future<int> insertFoodItem({
    required String foodName,
    required double caloriesPer100g,
    required double proteinPer100g,
    required double carbsPer100g,
    required double fatPer100g,
  }) async {
    final normalizedName = foodName.trim().toLowerCase();
    if (normalizedName.isEmpty) {
      throw NutritionDatabaseException('Food name cannot be empty.');
    }

    for (final entry in [
      ('calories_per_100g', caloriesPer100g),
      ('protein_per_100g', proteinPer100g),
      ('carbs_per_100g', carbsPer100g),
      ('fat_per_100g', fatPer100g),
    ]) {
      if (entry.$2.isNaN || entry.$2.isNegative) {
        throw NutritionDatabaseException(
          '${entry.$1} must be a non-negative number.',
        );
      }
    }

    try {
      final db = await database;
      return db.insert(tableFoodDictionary, {
        'food_name': normalizedName,
        'calories_per_100g': caloriesPer100g,
        'protein_per_100g': proteinPer100g,
        'carbs_per_100g': carbsPer100g,
        'fat_per_100g': fatPer100g,
      });
    } on DatabaseException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        NutritionDatabaseException(
          'Failed to insert food item "$normalizedName"',
          error,
        ),
        stackTrace,
      );
    }
  }

  /// Looks up a food by name using a case-insensitive exact match first,
  /// then a fuzzy `LIKE` match. Returns nutritional values per 100 g.
  Future<Map<String, dynamic>?> lookupFoodItem(String foodName) async {
    final trimmed = foodName.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    final likePattern = '%${_escapeLike(trimmed)}%';

    try {
      final db = await database;
      final rows = await db.rawQuery(
        '''
        SELECT
          id,
          food_name,
          calories_per_100g,
          protein_per_100g,
          carbs_per_100g,
          fat_per_100g
        FROM $tableFoodDictionary
        WHERE LOWER(food_name) = LOWER(?)
           OR food_name LIKE ? ESCAPE '\\' COLLATE NOCASE
        ORDER BY
          CASE WHEN LOWER(food_name) = LOWER(?) THEN 0 ELSE 1 END,
          LENGTH(food_name) ASC
        LIMIT 1
        ''',
        [trimmed, likePattern, trimmed],
      );

      return rows.isEmpty ? null : rows.first;
    } on DatabaseException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        NutritionDatabaseException(
          'Failed to lookup food item "$trimmed"',
          error,
        ),
        stackTrace,
      );
    }
  }

  String _escapeLike(String input) {
    return input
        .replaceAll('\\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
  }

  /// Closes the database and resets internal state.
  Future<void> close() async {
    _opening = null;
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}

/// Domain-specific wrapper for SQLite failures.
class NutritionDatabaseException implements Exception {
  NutritionDatabaseException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() {
    if (cause == null) {
      return 'NutritionDatabaseException: $message';
    }
    return 'NutritionDatabaseException: $message ($cause)';
  }
}
