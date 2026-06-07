import 'dart:async';

import 'package:flutter/material.dart';
import 'package:food_tracker/database/nutrition_database_helper.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';
import 'package:food_tracker/ui/widgets/add_food_entry_modal.dart';
import 'package:food_tracker/ui/widgets/food_dictionary_list_item.dart';

/// Editorial dictionary browser backed by [NutritionDatabaseHelper].
class LocalFoodDictionaryPage extends StatefulWidget {
  const LocalFoodDictionaryPage({
    super.key,
    NutritionDatabaseHelper? database,
    this.embeddedInHub = false,
  }) : _database = database;

  final NutritionDatabaseHelper? _database;
  final bool embeddedInHub;

  @override
  State<LocalFoodDictionaryPage> createState() =>
      _LocalFoodDictionaryPageState();
}

class _LocalFoodDictionaryPageState extends State<LocalFoodDictionaryPage>
    with AutomaticKeepAliveClientMixin {
  static const Duration _searchDebounce = Duration(milliseconds: 220);

  @override
  bool get wantKeepAlive => true;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  Timer? _debounce;
  List<Map<String, dynamic>> _results = const [];
  bool _isLoading = true;
  String? _errorMessage;

  late final NutritionDatabaseHelper _database;

  @override
  void initState() {
    super.initState();
    _database = widget._database ?? NutritionDatabaseHelper.instance;
    _searchController.addListener(_onSearchChanged);
    _loadResults();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(_searchDebounce, _loadResults);
  }

  Future<void> _loadResults() async {
    final query = _searchController.text;

    try {
      final rows = await _database.searchFoodItems(query);
      if (!mounted) {
        return;
      }
      setState(() {
        _results = rows;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  Future<void> _openAddEntryModal() async {
    final saved = await Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        fullscreenDialog: true,
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (context, animation, secondaryAnimation) {
          return AddFoodEntryModal(database: _database);
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final slide = Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            ),
          );

          return SlideTransition(position: slide, child: child);
        },
      ),
    );

    if (saved == true) {
      await _loadResults();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.embeddedInHub)
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 0),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.of(context).maybePop(),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'BACK',
                      style: MealCaptureTypography.textLink(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(32, widget.embeddedInHub ? 12 : 20, 32, 8),
          child: TextField(
                controller: _searchController,
                focusNode: _searchFocus,
                cursorColor: MealCapturePalette.offBlack,
                cursorWidth: 1.2,
                style: MealCaptureTypography.searchInput(),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search vocabulary…',
                  hintStyle: MealCaptureTypography.searchPlaceholder(),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            Expanded(child: _buildResults()),
            Padding(
              padding: const EdgeInsets.only(bottom: 28),
              child: Center(
                child: GestureDetector(
                  onTap: _openAddEntryModal,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Text(
                      '+ ADD ENTRY',
                      style: MealCaptureTypography.textLink(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );

    if (widget.embeddedInHub) {
      return ColoredBox(
        color: MealCapturePalette.cream,
        child: content,
      );
    }

    return Scaffold(
      backgroundColor: MealCapturePalette.cream,
      body: SafeArea(child: content),
    );
  }

  Widget _buildResults() {
    if (_isLoading) {
      return const SizedBox.shrink();
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: MealCaptureTypography.errorBody(),
          ),
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            'No entries found.',
            textAlign: TextAlign.center,
            style: MealCaptureTypography.statusSerif(
              color: MealCapturePalette.mutedGrey,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final row = _results[index];
        final name = row['food_name'] as String? ?? '';

        return FoodDictionaryListItem(
          foodName: formatFoodDisplayName(name),
          metricsLine: formatFoodMetricsPer100g(row),
        );
      },
    );
  }
}
