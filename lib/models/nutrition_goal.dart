/// User-selected nutrition trajectory stored during onboarding.
enum NutritionGoal {
  caloricDeficit(
    storageKey: 'caloric_deficit',
    label: 'Caloric Deficit / Shred',
  ),
  leanMaintenance(
    storageKey: 'lean_maintenance',
    label: 'Lean Maintenance',
  ),
  muscleGrowth(
    storageKey: 'muscle_growth',
    label: 'Muscle Growth / Bulking',
  );

  const NutritionGoal({
    required this.storageKey,
    required this.label,
  });

  final String storageKey;
  final String label;

  static NutritionGoal? fromStorageKey(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }

    for (final goal in NutritionGoal.values) {
      if (goal.storageKey == raw) {
        return goal;
      }
    }
    return null;
  }
}
