import 'dart:math' as math;

import 'set_entry.dart';

/// Epley estimated 1RM: weight * (1 + reps/30). A single rep returns the weight.
double epley1RM(double weightKg, int reps) {
  if (reps <= 0 || weightKg <= 0) return 0;
  if (reps == 1) return weightKg;
  return weightKg * (1 + reps / 30.0);
}

/// Total session volume: sum of weight * reps.
double sessionVolume(List<SetEntry> sets) =>
    sets.fold(0.0, (sum, s) => sum + s.weightKg * s.reps);

/// Best estimated 1RM across the given sets.
double bestEst1RM(List<SetEntry> sets) => sets.isEmpty
    ? 0
    : sets.map((s) => epley1RM(s.weightKg, s.reps)).reduce(math.max);
