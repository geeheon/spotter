import 'dart:math' as math;

import 'set_entry.dart';

/// Epley estimated 1RM: weight * (1 + reps/30). A single rep returns the weight.
double epley1RM(double weightKg, int reps) {
  if (reps <= 0 || weightKg <= 0) return 0;
  if (reps == 1) return weightKg;
  return weightKg * (1 + reps / 30.0);
}

/// The load a set actually moved, for honest volume numbers:
/// - [doubled] for dumbbell-pair movements logged per-hand (2 × 20 kg rows
///   moved 40 kg, not 20).
/// - [bodyweightKg] for bodyweight movements, where the lifter's own mass is
///   most of the work (dips, lunges, pull-ups); logged weight is what's added.
/// Estimated 1RM stays on the raw logged weight — this is volume-only.
double effectiveLoad(double weightKg,
        {bool doubled = false, double bodyweightKg = 0}) =>
    weightKg * (doubled ? 2 : 1) + bodyweightKg;

/// Total session volume: sum of load * reps. Warm-up sets don't count — they
/// are ramp work, not training stimulus.
double sessionVolume(List<SetEntry> sets,
        {bool doubled = false, double bodyweightKg = 0}) =>
    sets.where((s) => !s.isWarmup).fold(
        0.0,
        (sum, s) =>
            sum +
            effectiveLoad(s.weightKg,
                    doubled: doubled, bodyweightKg: bodyweightKg) *
                s.reps);

/// Best estimated 1RM across the given sets. Warm-ups and drop sets are
/// excluded — Epley rescales a high-rep drop set above the real top set.
double bestEst1RM(List<SetEntry> sets) {
  final working = sets.where((s) => s.countsFor1RM).toList();
  return working.isEmpty
      ? 0
      : working.map((s) => epley1RM(s.weightKg, s.reps)).reduce(math.max);
}
