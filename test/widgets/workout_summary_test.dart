import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/models/models.dart';
import 'package:spotter/widgets/workout_summary_sheet.dart';

const _day = ProgramDay(
  id: 'A',
  name: 'Workout A',
  focus: 'lower',
  slots: [
    ProgramSlot(exerciseId: 'squat', sets: 4, repLow: 5, repHigh: 6),
    ProgramSlot(exerciseId: 'roman_chair', sets: 3, repLow: 12, repHigh: 15),
  ],
);

const _exMap = {
  'squat': Exercise(id: 'squat', name: 'Squat', repRangeLow: 5, repRangeHigh: 6),
  'roman_chair': Exercise(
      id: 'roman_chair', name: 'Roman Chair', repRangeLow: 12, repRangeHigh: 15),
  'db_squat': Exercise(
      id: 'db_squat', name: 'Goblet Squat', repRangeLow: 8, repRangeHigh: 12),
};

WorkoutSet _set(String ex, int i, {double w = 60, int reps = 5}) => WorkoutSet(
      id: '$ex$i',
      exerciseId: ex,
      setIndex: i,
      reps: reps,
      weightKg: w,
      loggedAt: DateTime(2026, 7, 28, 18, i),
    );

WorkoutSummaryData build(
  List<WorkoutSet> sets, {
  List<String> skipped = const [],
  Map<String, String> swaps = const {},
}) =>
    buildWorkoutSummary(
      day: _day,
      sets: sets,
      exMap: _exMap,
      sessions: const [],
      prs: const {},
      startedAt: DateTime(2026, 7, 28, 18),
      skipped: skipped,
      swaps: swaps,
    );

void main() {
  group('set accounting', () {
    test('counts every planned set when nothing is skipped', () {
      final d = build([
        for (var i = 0; i < 4; i++) _set('squat', i),
        for (var i = 0; i < 3; i++) _set('roman_chair', i, w: 0, reps: 12),
      ]);
      expect(d.setsPlanned, 7);
      expect(d.setsDone, 7);
      expect(d.complete, isTrue);
    });

    test('a skipped slot leaves its sets out of BOTH sides', () {
      // 2 roman chair sets logged, then the slot is skipped, and squats are
      // one set short. Done must not exceed planned, and the incomplete
      // warning must still fire.
      final d = build(
        [
          for (var i = 0; i < 3; i++) _set('squat', i),
          for (var i = 0; i < 2; i++) _set('roman_chair', i, w: 0, reps: 12),
        ],
        skipped: const ['roman_chair'],
      );
      expect(d.setsPlanned, 4); // squat only
      expect(d.setsDone, 3); // NOT 5
      expect(d.complete, isFalse);
    });

    test('extra sets beyond the plan never overshoot', () {
      final d = build([
        for (var i = 0; i < 6; i++) _set('squat', i),
        for (var i = 0; i < 3; i++) _set('roman_chair', i, w: 0, reps: 12),
      ]);
      expect(d.setsDone, 7);
      expect(d.setsDone, lessThanOrEqualTo(d.setsPlanned));
      expect(d.complete, isTrue);
    });

    test('a swapped slot counts the substitute\'s sets', () {
      final d = build(
        [
          for (var i = 0; i < 4; i++) _set('db_squat', i, w: 30),
          for (var i = 0; i < 3; i++) _set('roman_chair', i, w: 0, reps: 12),
        ],
        swaps: const {'squat': 'db_squat'},
      );
      expect(d.setsPlanned, 7);
      expect(d.setsDone, 7);
      expect(d.complete, isTrue);
    });
  });

  group('exercise lines', () {
    test('reports the top set per exercise', () {
      final d = build([
        _set('squat', 0, w: 60),
        _set('squat', 1, w: 70),
      ]);
      final squat = d.exercises.firstWhere((e) => e.name == 'Squat');
      expect(squat.topSet, '70 kg × 5');
    });

    test('bodyweight lines read as reps, not 0 kg', () {
      final d = build([_set('roman_chair', 0, w: 0, reps: 14)]);
      final rc = d.exercises.firstWhere((e) => e.name == 'Roman Chair');
      expect(rc.topSet, '14 reps');
    });

    test('each exercise appears exactly once', () {
      final d = build([
        for (var i = 0; i < 4; i++) _set('squat', i),
      ]);
      expect(d.exercises.where((e) => e.name == 'Squat').length, 1);
    });
  });
}
