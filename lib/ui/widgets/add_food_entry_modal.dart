import 'package:flutter/material.dart';
import 'package:food_tracker/database/nutrition_database_helper.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

/// Borderless editorial text field with a subtle serif hint label.
class EditorialFormField extends StatelessWidget {
  const EditorialFormField({
    super.key,
    required this.label,
    required this.controller,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.autofocus = false,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: MealCaptureTypography.fieldHintLabel()),
        TextField(
          controller: controller,
          autofocus: autofocus,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          cursorColor: MealCapturePalette.offBlack,
          cursorWidth: 1.2,
          style: MealCaptureTypography.fieldInput(),
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.only(top: 8, bottom: 4),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
          ),
        ),
      ],
    );
  }
}

/// Full-screen cream modal for adding a dictionary entry.
class AddFoodEntryModal extends StatefulWidget {
  const AddFoodEntryModal({
    super.key,
    required this.database,
  });

  final NutritionDatabaseHelper database;

  @override
  State<AddFoodEntryModal> createState() => _AddFoodEntryModalState();
}

class _AddFoodEntryModalState extends State<AddFoodEntryModal> {
  final _nameController = TextEditingController();
  final _caloriesController = TextEditingController();
  final _proteinController = TextEditingController();
  final _carbsController = TextEditingController();
  final _fatController = TextEditingController();

  String? _errorMessage;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) {
      return;
    }

    final name = _nameController.text.trim();
    final calories = _parseNumber(_caloriesController.text);
    final protein = _parseNumber(_proteinController.text);
    final carbs = _parseNumber(_carbsController.text);
    final fat = _parseNumber(_fatController.text);

    final validationError = _validate(
      name: name,
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
    );

    if (validationError != null) {
      setState(() => _errorMessage = validationError);
      return;
    }

    setState(() {
      _errorMessage = null;
      _isSaving = true;
    });

    try {
      await widget.database.insertFoodItem(
        foodName: name,
        caloriesPer100g: calories!,
        proteinPer100g: protein!,
        carbsPer100g: carbs!,
        fatPer100g: fat!,
      );

      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString();
        _isSaving = false;
      });
    }
  }

  double? _parseNumber(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return double.tryParse(trimmed);
  }

  String? _validate({
    required String name,
    required double? calories,
    required double? protein,
    required double? carbs,
    required double? fat,
  }) {
    if (name.isEmpty) {
      return 'Food name is required.';
    }

    for (final entry in [
      ('Calories per 100g', calories),
      ('Protein per 100g', protein),
      ('Carbs per 100g', carbs),
      ('Fat per 100g', fat),
    ]) {
      if (entry.$2 == null) {
        return '${entry.$1} must be a valid number.';
      }
      if (entry.$2!.isNegative) {
        return '${entry.$1} cannot be negative.';
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MealCapturePalette.cream,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(false),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'CLOSE',
                      style: MealCaptureTypography.textLink(),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 28, 32, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'New entry',
                      style: MealCaptureTypography.serifDisplay(size: 34),
                    ),
                    const SizedBox(height: 44),
                    EditorialFormField(
                      label: 'Food Name',
                      controller: _nameController,
                      autofocus: true,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 36),
                    EditorialFormField(
                      label: 'Calories per 100g',
                      controller: _caloriesController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 36),
                    EditorialFormField(
                      label: 'Protein per 100g',
                      controller: _proteinController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 36),
                    EditorialFormField(
                      label: 'Carbs per 100g',
                      controller: _carbsController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 36),
                    EditorialFormField(
                      label: 'Fat per 100g',
                      controller: _fatController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 28),
                      Text(
                        _errorMessage!,
                        style: MealCaptureTypography.errorBody(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 36),
              child: GestureDetector(
                onTap: _isSaving ? null : _save,
                behavior: HitTestBehavior.opaque,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: _isSaving ? 0.4 : 1,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    color: MealCapturePalette.offBlack,
                    alignment: Alignment.center,
                    child: Text(
                      'SAVE TO DICTIONARY',
                      style: MealCaptureTypography.scanButtonLabel(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
