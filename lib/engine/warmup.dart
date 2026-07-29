import 'plates.dart';
import 'progression.dart';

class WarmupSet {
  final double weightKg;
  final int reps;
  const WarmupSet(this.weightKg, this.reps);
}

/// Ramp-up sets for a barbell working weight (empty bar → ~50% → ~70% → ~85%).
/// Returns empty when the working weight is at/under the bar (no ramp needed).
List<WarmupSet> warmupSets({
  required double workingWeightKg,
  required double incrementKg,
  double barKg = kDefaultBarKg,
}) {
  if (workingWeightKg <= barKg) return const [];
  final out = <WarmupSet>[WarmupSet(barKg, 5)];
  const steps = [(0.5, 5), (0.7, 3), (0.85, 2)];
  for (final (pct, reps) in steps) {
    final w = roundToIncrement(workingWeightKg * pct, incrementKg);
    if (w > out.last.weightKg && w < workingWeightKg) {
      out.add(WarmupSet(w, reps));
    }
  }
  return out;
}

/// Ramp for a lift with no bar to start from — dumbbells, machines, cables.
///
/// A coach still prescribes a lighter feeler set or two before a heavy dumbbell
/// press; only the starting point differs from a barbell (there is no fixed
/// empty-bar weight, so the ramp starts at ~50%).
List<WarmupSet> loadedWarmupSets({
  required double workingWeightKg,
  required double incrementKg,
}) {
  // Below ~3 increments there is nothing meaningful to ramp through.
  if (workingWeightKg <= incrementKg * 3) return const [];
  final out = <WarmupSet>[];
  const steps = [(0.5, 8), (0.75, 4)];
  for (final (pct, reps) in steps) {
    final w = roundToIncrement(workingWeightKg * pct, incrementKg);
    if (w <= 0 || w >= workingWeightKg) continue;
    if (out.isNotEmpty && w <= out.last.weightKg) continue;
    out.add(WarmupSet(w, reps));
  }
  return out;
}

/// The right ramp for [loadType] — barbell lifts start from the empty bar,
/// other loaded lifts ramp by percentage, bodyweight movements need no ramp.
List<WarmupSet> warmupFor({
  required LoadKind kind,
  required double workingWeightKg,
  required double incrementKg,
  double barKg = kDefaultBarKg,
}) =>
    switch (kind) {
      LoadKind.barbell => warmupSets(
          workingWeightKg: workingWeightKg,
          incrementKg: incrementKg,
          barKg: barKg,
        ),
      LoadKind.loaded => loadedWarmupSets(
          workingWeightKg: workingWeightKg,
          incrementKg: incrementKg,
        ),
      LoadKind.unloaded => const [],
    };

/// How an exercise is loaded, from the warm-up planner's point of view.
enum LoadKind { barbell, loaded, unloaded }
