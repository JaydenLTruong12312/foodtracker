import 'package:flutter/material.dart';
import 'package:food_tracker/ui/local_food_dictionary_page.dart';
import 'package:food_tracker/ui/meal_capture_page.dart';
import 'package:food_tracker/ui/meal_capture_theme.dart';

/// Editorial shell coordinating capture and dictionary surfaces.
class EditorialNavigationHub extends StatefulWidget {
  const EditorialNavigationHub({super.key});

  @override
  State<EditorialNavigationHub> createState() => _EditorialNavigationHubState();
}

class _EditorialNavigationHubState extends State<EditorialNavigationHub> {
  static const Duration _fadeDuration = Duration(milliseconds: 300);

  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MealCapturePalette.cream,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _EditorialNavBar(
              selectedIndex: _selectedIndex,
              onSelected: (index) {
                if (_selectedIndex != index) {
                  setState(() => _selectedIndex = index);
                }
              },
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _FadingTabPage(
                    visible: _selectedIndex == 0,
                    duration: _fadeDuration,
                    child: const MealCapturePage(embeddedInHub: true),
                  ),
                  _FadingTabPage(
                    visible: _selectedIndex == 1,
                    duration: _fadeDuration,
                    child: const LocalFoodDictionaryPage(embeddedInHub: true),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorialNavBar extends StatelessWidget {
  const _EditorialNavBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
      child: Row(
        children: [
          Expanded(
            child: _NavTextLabel(
              label: 'DISCOVER / CAPTURE',
              active: selectedIndex == 0,
              onTap: () => onSelected(0),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: _NavTextLabel(
                label: 'DICTIONARY',
                active: selectedIndex == 1,
                onTap: () => onSelected(1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTextLabel extends StatelessWidget {
  const _NavTextLabel({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          style: MealCaptureTypography.navLabel(active: active),
          child: Text(label),
        ),
      ),
    );
  }
}

/// Keeps child mounted while fading visibility — preserves tab state.
class _FadingTabPage extends StatelessWidget {
  const _FadingTabPage({
    required this.visible,
    required this.duration,
    required this.child,
  });

  final bool visible;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: duration,
        curve: Curves.easeOut,
        child: child,
      ),
    );
  }
}
