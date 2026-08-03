import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/exercise_summary.dart';
import 'package:spotter/engine/metrics.dart';
import 'package:spotter/engine/progression.dart';
import 'package:spotter/engine/set_entry.dart';
import 'package:spotter/models/enums.dart';

void main() {
  const warmup = SetEntry(reps: 10, weightKg: 20, type: SetType.warmup);
  const w1 = SetEntry(reps: 8, weightKg: 60);
  const w2 = SetEntry(reps: 8, weightKg: 60);
  const drop = SetEntry(reps: 12, weightKg: 40, type: SetType.drop);

  test('warm-ups are excluded from volume', () {
    expect(sessionVolume([warmup, w1, w2]), 960); // 2 × 60×8, no 20×10
  });

  test('drop sets count toward volume', () {
    expect(sessionVolume([w1, drop]), 60 * 8 + 40 * 12);
  });

  test('warm-ups are excluded from best est 1RM', () {
    // A mistagged heavy "warm-up" must not become a record.
    const heavyWarmup = SetEntry(reps: 3, weightKg: 100, type: SetType.warmup);
    final best = bestEst1RM([heavyWarmup, w1]);
    expect(best, closeTo(epley1RM(60, 8), 0.01));
  });

  test('only warm-ups logged means no est 1RM yet', () {
    expect(bestEst1RM([warmup]), 0);
  });

  test('effectiveLoad doubles dumbbell pairs and credits bodyweight', () {
    expect(effectiveLoad(20, doubled: true), 40);
    expect(effectiveLoad(10, bodyweightKg: 63), 73);
    expect(effectiveLoad(0, bodyweightKg: 63), 63);
    expect(effectiveLoad(60), 60);
  });

  test('sessionVolume applies doubling and bodyweight credit', () {
    // 2 dumbbell rows of 20 kg × 8 -> 2 × 20 × 8 per set.
    expect(sessionVolume([w1, w2], doubled: true), 2 * 960);
    // Dips at +10 kg for a 63 kg lifter: (10+63) × 8 per set.
    const dips = SetEntry(reps: 8, weightKg: 10);
    expect(sessionVolume([dips], bodyweightKg: 63), 73 * 8);
  });

  test('summarize ignores warm-ups for working weight and progression', () {
    final s = summarizeExercise(
      sets: [warmup, w1, w2],
      repLow: 6,
      repHigh: 8,
      incrementKg: 2.5,
      goal: Goal.both,
    );
    expect(s.workingWeightKg, 60);
    expect(s.workingReps, [8, 8]);
    expect(s.progression.action, ProgressionAction.increaseWeight);
    expect(s.volume, 960);
  });

  test('a lighter drop set never drives the progression call', () {
    final s = summarizeExercise(
      sets: [w1, w2, drop],
      repLow: 6,
      repHigh: 8,
      incrementKg: 2.5,
      goal: Goal.both,
    );
    // Working weight stays 60; the 40 kg drop set is not a "miss" at 60.
    expect(s.workingWeightKg, 60);
    expect(s.workingReps, [8, 8]);
    expect(s.progression.action, ProgressionAction.increaseWeight);
  });

  test('summarize volume honours doubling and bodyweight credit', () {
    final s = summarizeExercise(
      sets: [w1],
      repLow: 6,
      repHigh: 8,
      incrementKg: 2.5,
      goal: Goal.both,
      loadDoubled: true,
    );
    expect(s.volume, 960);
    // est 1RM stays on the raw logged weight.
    expect(s.est1RM, closeTo(epley1RM(60, 8), 0.01));
  });
}
