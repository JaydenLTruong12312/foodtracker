/// Shared formatters for meal result cards and detail overlays.
String formatMealDisplayTitle(Map<String, dynamic> item) {
  final raw = (item['matched_food_name'] ?? item['item']) as String? ?? '';
  if (raw.isEmpty) {
    return 'Unknown';
  }
  return raw
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .map(
        (word) => '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
      )
      .join(' ');
}

String formatMealSummaryMetrics(Map<String, dynamic> item) {
  final weight = _formatNumber(item['weight']);
  final calories = _formatNumber(item['calories'], decimals: 0);
  final protein = _formatNumber(item['protein']);
  final fat = _formatNumber(item['fat']);

  return '${weight}g  •  $calories kcal  •  ${protein}g P  •  ${fat}g F';
}

String _formatNumber(Object? value, {int decimals = 1}) {
  if (value is num) {
    if (decimals == 0) {
      return value.round().toString();
    }
    return value.toStringAsFixed(decimals);
  }
  return '0';
}
