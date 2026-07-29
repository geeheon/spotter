import 'dart:math' as math;

import '../models/enums.dart';
import 'fatigue.dart';
import 'metrics.dart';
import 'progression.dart';
import 'rest.dart';
import 'set_entry.dart';
import 'tempo.dart';

/// The full Layer-A read-out for one exercise within one session — everything
/// the Active Workout screen shows after the last set, and the weekly report
/// summarises.
class ExerciseSessionSummary {
  final double workingWeightKg;
  final List<int> workingReps;
  final ProgressionResult progression;
  final RestFeedback rest;
  final TempoFeedback tempo;
  final FatigueFlags fatigue;
  final double volume;
  final double est1RM;

  const ExerciseSessionSummary({
    required this.workingWeightKg,
    required this.workingReps,
    required this.progression,
    required this.rest,
    required this.tempo,
    required this.fatigue,
    required this.volume,
    required this.est1RM,
  });
}

/// Runs the whole deterministic pipeline for one exercise's sets in a session.
/// The "working weight" is the heaviest weight performed; working reps are the
/// reps of the sets at that weight (so any lighter warm-up-style sets don't
/// distort the progression call).
ExerciseSessionSummary summarizeExercise({
  required List<SetEntry> sets,
  required int repLow,
  required int repHigh,
  required double incrementKg,
  required Goal goal,
  bool missedPreviousSession = false,
  bool risingRpeAtLoad = false,
  bool bodyweight = false,
}) {
  final volume = sessionVolume(sets);
  final est1RM = bestEst1RM(sets);

  var workingWeight = 0.0;
  for (final s in sets) {
    workingWeight = math.max(workingWeight, s.weightKg);
  }
  final workingReps = sets
      .where((s) => (s.weightKg - workingWeight).abs() < 0.01)
      .map((s) => s.reps)
      .toList();

  final restPeriods = restPeriodsFromSets(sets);
  final setDurations = setDurationsFromSets(sets);

  return ExerciseSessionSummary(
    workingWeightKg: workingWeight,
    workingReps: workingReps,
    progression: recommendProgression(
      repsPerSet: workingReps,
      weightKg: workingWeight,
      repLow: repLow,
      repHigh: repHigh,
      incrementKg: incrementKg,
      missedPreviousSession: missedPreviousSession,
      bodyweight: bodyweight,
    ),
    rest: analyzeRest(restPeriods: restPeriods, goal: goal),
    tempo: analyzeTempo(setDurations: setDurations),
    fatigue: analyzeFatigue(
      repsPerSet: workingReps,
      restPeriods: restPeriods,
      risingRpeAtLoad: risingRpeAtLoad,
    ),
    volume: volume,
    est1RM: est1RM,
  );
}
