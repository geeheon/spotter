import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/engine.dart';
import 'package:spotter/models/enums.dart';

void main() {
  test('squat 60x6,6,6 in 5-6 -> increase to 62.5, volume 1080', () {
    final sets = [
      const SetEntry(reps: 6, weightKg: 60),
      const SetEntry(reps: 6, weightKg: 60),
      const SetEntry(reps: 6, weightKg: 60),
    ];
    final s = summarizeExercise(
        sets: sets,
        repLow: 5,
        repHigh: 6,
        incrementKg: 2.5,
        goal: Goal.both);
    expect(s.progression.action, ProgressionAction.increaseWeight);
    expect(s.progression.recommendedWeightKg, 62.5);
    expect(s.volume, 1080);
    expect(s.workingWeightKg, 60);
  });

  test('working reps ignore a lighter set when judging progression', () {
    final sets = [
      const SetEntry(reps: 10, weightKg: 40),
      const SetEntry(reps: 6, weightKg: 60),
      const SetEntry(reps: 6, weightKg: 60),
    ];
    final s = summarizeExercise(
        sets: sets,
        repLow: 5,
        repHigh: 6,
        incrementKg: 2.5,
        goal: Goal.both);
    expect(s.workingWeightKg, 60);
    expect(s.workingReps, [6, 6]);
    expect(s.progression.action, ProgressionAction.increaseWeight);
  });
}
