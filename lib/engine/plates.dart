/// The default garage-gym barbell setup: 20 kg bar, pairs of these plates.
const double kDefaultBarKg = 20;
const List<double> kDefaultPlates = [20, 15, 10, 5, 2.5, 1.25];

/// How to load a bar for a target weight, and whether that target is actually
/// achievable with the plates on hand.
class PlateLoad {
  /// Plates for ONE side, largest first.
  final List<double> perSide;

  /// What the bar actually weighs once loaded — may be below the requested
  /// target when no combination of plates hits it exactly.
  final double achievedKg;

  /// The weight that was asked for.
  final double targetKg;

  const PlateLoad({
    required this.perSide,
    required this.achievedKg,
    required this.targetKg,
  });

  /// True when the plates on hand cannot make the target exactly.
  bool get isApproximate => (achievedKg - targetKg).abs() > 0.01;

  bool get isEmpty => perSide.isEmpty;
}

/// Plates to load on EACH side of the bar to reach [totalKg], greedy from the
/// largest plate.
///
/// Greedy is exact for the standard doubling plate set. Where it cannot hit the
/// target (an odd request like 61 kg, or a plate size that isn't stocked) the
/// shortfall is reported via [PlateLoad.achievedKg] rather than silently
/// dropped — a lifter told "20 per side" for 61 kg would otherwise load 60.
PlateLoad plateLoad(
  double totalKg, {
  double barKg = kDefaultBarKg,
  List<double> available = kDefaultPlates,
}) {
  var perSide = (totalKg - barKg) / 2;
  if (perSide <= 0) {
    return PlateLoad(perSide: const [], achievedKg: barKg, targetKg: totalKg);
  }
  final out = <double>[];
  for (final p in available) {
    while (perSide + 1e-6 >= p) {
      out.add(p);
      perSide -= p;
    }
  }
  final loaded = out.fold<double>(0, (a, b) => a + b);
  return PlateLoad(
    perSide: out,
    achievedKg: barKg + loaded * 2,
    targetKg: totalKg,
  );
}

/// Plates per side for [totalKg]. Empty if the bar alone meets the weight.
List<double> platesPerSide(
  double totalKg, {
  double barKg = kDefaultBarKg,
  List<double> available = kDefaultPlates,
}) =>
    plateLoad(totalKg, barKg: barKg, available: available).perSide;

/// The nearest weight at/below [totalKg] that the bar and plates can actually
/// make — used to snap a recommendation to something loadable.
double loadableWeight(
  double totalKg, {
  double barKg = kDefaultBarKg,
  List<double> available = kDefaultPlates,
}) {
  if (totalKg <= barKg) return totalKg;
  return plateLoad(totalKg, barKg: barKg, available: available).achievedKg;
}
