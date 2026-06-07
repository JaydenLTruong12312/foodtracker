import 'package:flutter/material.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';
import 'package:food_tracker/ui/widgets/meal_food_detail_overlay.dart';
import 'package:food_tracker/ui/widgets/meal_result_formatters.dart';

class MealCaptureResultsView extends StatefulWidget {
  const MealCaptureResultsView({
    super.key,
    required this.items,
    required this.pageController,
  });

  final List<Map<String, dynamic>> items;
  final PageController pageController;

  @override
  State<MealCaptureResultsView> createState() => _MealCaptureResultsViewState();
}

class _MealCaptureResultsViewState extends State<MealCaptureResultsView> {
  late int _currentPage;
  Map<String, dynamic>? _selectedItem;
  bool _overlayVisible = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.pageController.initialPage;
    widget.pageController.addListener(_onPageChanged);
  }

  @override
  void dispose() {
    widget.pageController.removeListener(_onPageChanged);
    super.dispose();
  }

  void _onPageChanged() {
    final page = widget.pageController.page?.round() ?? 0;
    if (_currentPage != page) {
      setState(() => _currentPage = page);
    }
  }

  void _openDetail(Map<String, dynamic> item) {
    setState(() {
      _selectedItem = item;
      _overlayVisible = true;
    });
  }

  void _closeDetail() {
    setState(() {
      _overlayVisible = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            'No foods recognized.',
            textAlign: TextAlign.center,
            style: MealCaptureTypography.serifDisplay(size: 28),
          ),
        ),
      );
    }

    final panelHeight = MediaQuery.sizeOf(context).height * 0.56;

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: _overlayVisible,
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: widget.pageController,
                  itemCount: widget.items.length,
                  itemBuilder: (context, index) {
                    return _MealResultCard(
                      item: widget.items[index],
                      onTap: () => _openDetail(widget.items[index]),
                    );
                  },
                ),
              ),
              if (widget.items.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '${_currentPage + 1}  /  ${widget.items.length}',
                    style: MealCaptureTypography.metricsMono(),
                  ),
                ),
            ],
          ),
        ),
        if (_selectedItem != null)
          MealFoodDetailOverlay(
            item: _selectedItem!,
            panelHeight: panelHeight,
            isVisible: _overlayVisible,
            onDismissed: _closeDetail,
          ),
      ],
    );
  }
}

class _MealResultCard extends StatelessWidget {
  const _MealResultCard({
    required this.item,
    required this.onTap,
  });

  final Map<String, dynamic> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = formatMealDisplayTitle(item);
    final metrics = formatMealSummaryMetrics(item);
    final isUnknown = item['is_unknown_item'] == true;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(36, 24, 36, 0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: MealCaptureTypography.serifHeadline(),
            ),
            const SizedBox(height: 20),
            Text(
              metrics,
              style: MealCaptureTypography.metricsMono(
                color: isUnknown
                    ? MealCapturePalette.mutedGrey.withValues(alpha: 0.85)
                    : MealCapturePalette.mutedGrey,
              ),
            ),
            if (isUnknown) ...[
              const SizedBox(height: 14),
              Text(
                'unmapped item — assign in settings',
                style: MealCaptureTypography.metricsMono(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
