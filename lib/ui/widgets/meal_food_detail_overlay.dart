import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';
import 'package:food_tracker/ui/models/nutrient_breakdown.dart';

/// Frosted bottom sheet overlay with macro breakdown for a scanned food item.
class MealFoodDetailOverlay extends StatefulWidget {
  const MealFoodDetailOverlay({
    super.key,
    required this.item,
    required this.panelHeight,
    required this.isVisible,
    required this.onDismissed,
  });

  final Map<String, dynamic> item;
  final double panelHeight;
  final bool isVisible;
  final VoidCallback onDismissed;

  @override
  State<MealFoodDetailOverlay> createState() => _MealFoodDetailOverlayState();
}

class _MealFoodDetailOverlayState extends State<MealFoodDetailOverlay> {
  static const Duration _animationDuration = Duration(milliseconds: 380);
  static const double _dismissDragThreshold = 72;

  double _dragOffset = 0;

  NutrientBreakdown get _breakdown => NutrientBreakdown.fromMealItem(widget.item);

  @override
  void didUpdateWidget(covariant MealFoodDetailOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible) {
      _dragOffset = 0;
    }
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dy).clamp(0, widget.panelHeight);
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_dragOffset > _dismissDragThreshold || velocity > 650) {
      widget.onDismissed();
      return;
    }

    setState(() => _dragOffset = 0);
  }

  @override
  Widget build(BuildContext context) {
    final panelBottom =
        widget.isVisible ? -_dragOffset : -widget.panelHeight;

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: !widget.isVisible,
          child: AnimatedOpacity(
            duration: _animationDuration,
            curve: Curves.easeOut,
            opacity: widget.isVisible ? 1 : 0,
            child: GestureDetector(
              onTap: widget.onDismissed,
              behavior: HitTestBehavior.opaque,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    color: MealCapturePalette.cream.withValues(alpha: 0.28),
                  ),
                ),
              ),
            ),
          ),
        ),
        AnimatedPositioned(
          duration: _animationDuration,
          curve: Curves.easeOutCubic,
          left: 0,
          right: 0,
          height: widget.panelHeight,
          bottom: panelBottom,
          child: GestureDetector(
            onVerticalDragUpdate: _onVerticalDragUpdate,
            onVerticalDragEnd: _onVerticalDragEnd,
            behavior: HitTestBehavior.opaque,
            child: _DetailPanel(
              breakdown: _breakdown,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailPanel extends StatelessWidget {
  const _DetailPanel({required this.breakdown});

  final NutrientBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 36),
          color: MealCapturePalette.cream.withValues(alpha: 0.94),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 3,
                  margin: const EdgeInsets.only(bottom: 24),
                  color: MealCapturePalette.mutedGrey.withValues(alpha: 0.35),
                ),
              ),
              Text(
                breakdown.title,
                style: MealCaptureTypography.serifDisplay(size: 28),
              ),
              const SizedBox(height: 28),
              _NutrientRow(
                label: 'PORTION',
                value: formatWeight(breakdown.weightGrams),
              ),
              _NutrientRow(
                label: 'CALORIES',
                value: formatCalories(breakdown.calories),
              ),
              _NutrientRow(
                label: 'PROTEIN',
                value:
                    '${formatMacroGrams(breakdown.proteinGrams)} [${breakdown.proteinPercent}%]',
              ),
              _NutrientRow(
                label: 'CARBS',
                value:
                    '${formatMacroGrams(breakdown.carbsGrams)} [${breakdown.carbsPercent}%]',
              ),
              _NutrientRow(
                label: 'FAT',
                value:
                    '${formatMacroGrams(breakdown.fatGrams)} [${breakdown.fatPercent}%]',
              ),
              if (breakdown.isUnknownItem) ...[
                const SizedBox(height: 18),
                Text(
                  'UNMAPPED ITEM — ESTIMATES ONLY',
                  style: MealCaptureTypography.detailMono(
                    color: MealCapturePalette.mutedGrey,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NutrientRow extends StatelessWidget {
  const _NutrientRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        '$label: $value',
        style: MealCaptureTypography.detailMono(),
      ),
    );
  }
}
