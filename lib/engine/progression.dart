import 'dart:math' as math;

import 'util.dart';

enum ProgressionAction { increaseWeight, repeat, hold, deload }

class ProgressionResult {
  final ProgressionAction action;
  final double recommendedWeightKg;
  final String rationale;

  const ProgressionResult({
    required this.action,
    required this.recommendedWeightKg,
    required this.rationale,
  });
}

/// Rounds [weight] to the nearest multiple of [increment].
double roundToIncrement(double weight, double increment) {
  if (increment <= 0) return weight;
  return (weight / increment).round() * increment;
}

/// Double-progression recommendation for the NEXT session, based on the
/// working sets just completed at [weightKg] against a target [repLow]-[repHigh].
///
/// - every set at/above [repHigh] -> increase weight by one increment
/// - every set within [repLow, repHigh] -> repeat the weight, chase more reps
/// - any set below [repLow] (a miss) -> hold; if the previous session also
///   missed at this weight, recommend a ~10% deload.
///
/// [bodyweight] exercises logged at 0 kg progress through reps, not load, so
/// the advice talks about reps instead of prescribing "+2.5 kg to 2.5 kg".
ProgressionResult recommendProgression({
  required List<int> repsPerSet,
  required double weightKg,
  required int repLow,
  required int repHigh,
  required double incrementKg,
  bool missedPreviousSession = false,
  bool bodyweight = false,
  double deloadFraction = 0.10,
}) {
  if (repsPerSet.isEmpty) {
    return ProgressionResult(
      action: ProgressionAction.repeat,
      recommendedWeightKg: weightKg,
      rationale: bodyweight && weightKg == 0
          ? 'No sets logged yet.'
          : 'No sets logged yet — repeat ${fmtKg(weightKg)} kg.',
    );
  }
  final minReps = repsPerSet.reduce(math.min);
  final unloaded = bodyweight && weightKg == 0;

  if (minReps >= repHigh) {
    if (unloaded) {
      return ProgressionResult(
        action: ProgressionAction.repeat,
        recommendedWeightKg: 0,
        rationale:
            'All sets hit the top of $repLow–$repHigh — chase an extra rep, or add load if you can.',
      );
    }
    final next = roundToIncrement(weightKg + incrementKg, incrementKg);
    return ProgressionResult(
      action: ProgressionAction.increaseWeight,
      recommendedWeightKg: next,
      rationale:
          'All sets hit the top of $repLow–$repHigh — add ${fmtKg(incrementKg)} kg to ${fmtKg(next)} kg.',
    );
  }
  if (minReps >= repLow) {
    return ProgressionResult(
      action: ProgressionAction.repeat,
      recommendedWeightKg: weightKg,
      rationale: unloaded
          ? 'Within $repLow–$repHigh — aim for more reps next time.'
          : 'Within $repLow–$repHigh — keep ${fmtKg(weightKg)} kg and aim for more reps.',
    );
  }
  // minReps < repLow -> a miss
  if (missedPreviousSession) {
    if (unloaded) {
      return ProgressionResult(
        action: ProgressionAction.deload,
        recommendedWeightKg: 0,
        rationale:
            'Missed $repLow reps two sessions running — drop a rep target or take extra rest.',
      );
    }
    // Round the ~10% cut to a loadable weight, but guarantee it actually goes
    // down: light weights would otherwise "deload" to themselves
    // (12.5 * 0.9 = 11.25 -> rounds back to 12.5).
    var deloaded =
        roundToIncrement(weightKg * (1 - deloadFraction), incrementKg);
    if (deloaded >= weightKg) {
      deloaded = math.max(0, weightKg - incrementKg);
    }
    return ProgressionResult(
      action: ProgressionAction.deload,
      recommendedWeightKg: deloaded,
      rationale:
          'Missed $repLow reps two sessions running — deload to ${fmtKg(deloaded)} kg.',
    );
  }
  return ProgressionResult(
    action: ProgressionAction.hold,
    recommendedWeightKg: weightKg,
    rationale: unloaded
        ? 'Fell short of $repLow — hold here and try again next session.'
        : 'Fell short of $repLow — hold ${fmtKg(weightKg)} kg and try again next session.',
  );
}
