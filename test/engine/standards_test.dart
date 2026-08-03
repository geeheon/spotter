import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/standards.dart';

void main() {
  test('grades a 1x-bodyweight male bench as intermediate', () {
    final st = strengthStanding(
        lift: StandardLift.bench, est1RM: 63, bodyweightKg: 63, sex: 'male')!;
    expect(st.level, StrengthLevel.intermediate);
    expect(st.nextLevel, StrengthLevel.advanced);
    expect(st.nextTargetKg, closeTo(94.5, 0.01)); // 1.5 × 63
  });

  test('female thresholds are lower than male for the same lift', () {
    final f = strengthStanding(
        lift: StandardLift.squat, est1RM: 80, bodyweightKg: 63, sex: 'female')!;
    final m = strengthStanding(
        lift: StandardLift.squat, est1RM: 80, bodyweightKg: 63, sex: 'male')!;
    expect(f.level.index, greaterThan(m.level.index));
  });

  test('unset sex falls back to the stricter male tables', () {
    final unset = strengthStanding(
        lift: StandardLift.deadlift, est1RM: 100, bodyweightKg: 63, sex: '')!;
    final male = strengthStanding(
        lift: StandardLift.deadlift, est1RM: 100, bodyweightKg: 63, sex: 'male')!;
    expect(unset.level, male.level);
  });

  test('below the first threshold is untrained with progress toward beginner', () {
    final st = strengthStanding(
        lift: StandardLift.bench, est1RM: 20, bodyweightKg: 63, sex: 'male')!;
    expect(st.level, StrengthLevel.untrained);
    expect(st.progress, greaterThan(0));
    expect(st.progress, lessThan(1));
  });

  test('elite has no next target and full progress', () {
    final st = strengthStanding(
        lift: StandardLift.deadlift, est1RM: 250, bodyweightKg: 63, sex: 'male')!;
    expect(st.level, StrengthLevel.elite);
    expect(st.nextLevel, isNull);
    expect(st.nextTargetKg, isNull);
    expect(st.progress, 1.0);
  });

  test('zero inputs grade as null', () {
    expect(
        strengthStanding(
            lift: StandardLift.squat, est1RM: 0, bodyweightKg: 63, sex: 'male'),
        isNull);
    expect(
        strengthStanding(
            lift: StandardLift.squat, est1RM: 100, bodyweightKg: 0, sex: 'male'),
        isNull);
  });

  group('standardLiftForName', () {
    test('matches the classic barbell lifts', () {
      expect(standardLiftForName('Barbell Back Squat'), StandardLift.squat);
      expect(standardLiftForName('Bench Press'), StandardLift.bench);
      expect(standardLiftForName('Deadlift'), StandardLift.deadlift);
      expect(
          standardLiftForName('Overhead Press'), StandardLift.overheadPress);
      expect(standardLiftForName('Barbell Row'), StandardLift.row);
      expect(standardLiftForName('Bent-Over Row'), StandardLift.row);
    });

    test('rejects variations that change the loading profile', () {
      expect(standardLiftForName('Front Squat'), isNull);
      expect(standardLiftForName('Bulgarian Split Squat'), isNull);
      expect(standardLiftForName('Incline Bench Press'), isNull);
      expect(standardLiftForName('Romanian Deadlift'), isNull);
      expect(standardLiftForName('Dumbbell Row'), isNull);
      expect(standardLiftForName('Seated Cable Row'), isNull);
      expect(standardLiftForName('Goblet Squat'), isNull);
    });
  });
}
