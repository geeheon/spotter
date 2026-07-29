import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/progression.dart';

void main() {
  group('recommendProgression', () {
    test('all sets at top of range -> increase by one increment', () {
      final r = recommendProgression(
          repsPerSet: [6, 6, 6],
          weightKg: 60,
          repLow: 5,
          repHigh: 6,
          incrementKg: 2.5);
      expect(r.action, ProgressionAction.increaseWeight);
      expect(r.recommendedWeightKg, 62.5);
    });

    test('reps above the top still increase', () {
      final r = recommendProgression(
          repsPerSet: [7, 6, 8],
          weightKg: 60,
          repLow: 5,
          repHigh: 6,
          incrementKg: 2.5);
      expect(r.action, ProgressionAction.increaseWeight);
      expect(r.recommendedWeightKg, 62.5);
    });

    test('within range -> repeat the same weight', () {
      final r = recommendProgression(
          repsPerSet: [6, 5, 6],
          weightKg: 60,
          repLow: 5,
          repHigh: 8,
          incrementKg: 2.5);
      expect(r.action, ProgressionAction.repeat);
      expect(r.recommendedWeightKg, 60);
    });

    test('one set below range -> hold (the minimum governs)', () {
      final r = recommendProgression(
          repsPerSet: [8, 8, 4],
          weightKg: 60,
          repLow: 5,
          repHigh: 8,
          incrementKg: 2.5);
      expect(r.action, ProgressionAction.hold);
      expect(r.recommendedWeightKg, 60);
    });

    test('below range with a previous miss -> ~10% deload to a loadable weight',
        () {
      final r = recommendProgression(
          repsPerSet: [4, 3],
          weightKg: 60,
          repLow: 5,
          repHigh: 8,
          incrementKg: 2.5,
          missedPreviousSession: true);
      expect(r.action, ProgressionAction.deload);
      expect(r.recommendedWeightKg, 55); // 60 * 0.9 = 54 -> nearest 2.5 = 55
    });

    test('deload always lands below the current weight', () {
      // 12.5 * 0.9 = 11.25 rounds back to 12.5 — must clamp to 10 instead.
      final r = recommendProgression(
          repsPerSet: [4],
          weightKg: 12.5,
          repLow: 8,
          repHigh: 12,
          incrementKg: 2.5,
          missedPreviousSession: true);
      expect(r.action, ProgressionAction.deload);
      expect(r.recommendedWeightKg, 10);
    });

    test('deload never goes negative', () {
      final r = recommendProgression(
          repsPerSet: [2],
          weightKg: 2.5,
          repLow: 5,
          repHigh: 8,
          incrementKg: 2.5,
          missedPreviousSession: true);
      expect(r.recommendedWeightKg, 0);
    });

    test('bodyweight at 0 kg talks reps, not kilograms', () {
      final top = recommendProgression(
          repsPerSet: [12, 12, 12],
          weightKg: 0,
          repLow: 8,
          repHigh: 12,
          incrementKg: 2.5,
          bodyweight: true);
      expect(top.action, ProgressionAction.repeat);
      expect(top.recommendedWeightKg, 0);
      expect(top.rationale.contains('kg'), false);

      final miss = recommendProgression(
          repsPerSet: [5],
          weightKg: 0,
          repLow: 8,
          repHigh: 12,
          incrementKg: 2.5,
          bodyweight: true,
          missedPreviousSession: true);
      expect(miss.action, ProgressionAction.deload);
      expect(miss.recommendedWeightKg, 0);
      expect(miss.rationale.contains('kg'), false);
    });

    test('weighted bodyweight (belt) still progresses load', () {
      final r = recommendProgression(
          repsPerSet: [12, 12],
          weightKg: 10,
          repLow: 8,
          repHigh: 12,
          incrementKg: 2.5,
          bodyweight: true);
      expect(r.action, ProgressionAction.increaseWeight);
      expect(r.recommendedWeightKg, 12.5);
    });

    test('empty sets -> repeat current weight', () {
      final r = recommendProgression(
          repsPerSet: [],
          weightKg: 40,
          repLow: 5,
          repHigh: 8,
          incrementKg: 2.5);
      expect(r.action, ProgressionAction.repeat);
      expect(r.recommendedWeightKg, 40);
    });

    test('barbell 5 kg increment increases by 5', () {
      final r = recommendProgression(
          repsPerSet: [6, 6, 6, 6],
          weightKg: 80,
          repLow: 5,
          repHigh: 6,
          incrementKg: 5);
      expect(r.recommendedWeightKg, 85);
    });
  });

  group('roundToIncrement', () {
    test('rounds to the nearest multiple', () {
      expect(roundToIncrement(54, 2.5), 55);
      expect(roundToIncrement(53.7, 2.5), 52.5);
      expect(roundToIncrement(61, 5), 60);
    });
    test('zero increment returns the weight unchanged', () {
      expect(roundToIncrement(54, 0), 54);
    });
  });
}
