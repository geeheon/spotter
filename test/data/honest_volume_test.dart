import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/exercise_library.dart';
import 'package:spotter/data/history.dart';
import 'package:spotter/models/models.dart';

void main() {
  const bench = Exercise(
      id: 'bench',
      name: 'Bench Press',
      primaryMuscle: 'Chest',
      repRangeLow: 5,
      repRangeHigh: 8,
      loadType: LoadType.barbell);
  const dbRow = Exercise(
      id: 'db_row',
      name: 'Dumbbell Row',
      primaryMuscle: 'Back',
      repRangeLow: 8,
      repRangeHigh: 12,
      loadType: LoadType.dumbbell);
  const dips = Exercise(
      id: 'dips',
      name: 'Dips',
      primaryMuscle: 'Chest',
      repRangeLow: 6,
      repRangeHigh: 10,
      loadType: LoadType.bodyweight,
      bodyweight: true);
  final exMap = {'bench': bench, 'db_row': dbRow, 'dips': dips};

  WorkoutSet set(String exId, int reps, double kg,
          {SetType type = SetType.normal}) =>
      WorkoutSet(
          id: '$exId-$reps-$kg-${type.name}',
          exerciseId: exId,
          setIndex: 0,
          reps: reps,
          weightKg: kg,
          type: type,
          loggedAt: DateTime(2026, 8, 1));

  group('setVolumeKg', () {
    test('barbell sets count the logged weight', () {
      expect(setVolumeKg(set('bench', 8, 60), bench, 63), 480);
    });

    test('dumbbell pairs are doubled', () {
      expect(setVolumeKg(set('db_row', 10, 20), dbRow, 63), 400);
    });

    test('bodyweight movements credit the lifter\'s mass plus added load', () {
      expect(setVolumeKg(set('dips', 8, 10), dips, 63), (63 + 10) * 8);
    });

    test('no bodyweight on record means added load only', () {
      expect(setVolumeKg(set('dips', 8, 10), dips, null), 80);
    });

    test('warm-ups move nothing', () {
      expect(setVolumeKg(set('bench', 10, 20, type: SetType.warmup), bench, 63), 0);
    });

    test('assisted movements subtract the assistance, never add it', () {
      const pullups = Exercise(
          id: 'pullups',
          name: 'Pull-ups',
          primaryMuscle: 'Back',
          repRangeLow: 5,
          repRangeHigh: 8,
          loadType: LoadType.assisted,
          bodyweight: true);
      // 63 kg lifter with 20 kg of assistance moves 43 kg per rep — the old
      // code credited 83 kg, rewarding MORE assistance with MORE volume.
      expect(setVolumeKg(set('pullups', 8, 20), pullups, 63), (63 - 20) * 8);
      // Assistance beyond bodyweight (or unknown bodyweight) credits nothing.
      expect(setVolumeKg(set('pullups', 8, 70), pullups, 63), 0);
      expect(setVolumeKg(set('pullups', 8, 20), pullups, null), 0);
    });
  });

  test('honestSessionVolume sums across mixed exercises', () {
    final sets = [
      set('bench', 8, 60), // 480
      set('db_row', 10, 20), // 400
      set('dips', 8, 0), // 63 × 8 = 504
      set('bench', 10, 20, type: SetType.warmup), // 0
    ];
    expect(honestSessionVolume(sets, exMap, 63), 480 + 400 + 504);
  });

  group('weightedSetsPerMuscle', () {
    SessionData sess(List<WorkoutSet> sets) => SessionData(
        Workout(
            id: 'w',
            date: DateTime(2026, 8, 1),
            programDayId: 'A',
            endedAt: DateTime(2026, 8, 1)),
        sets);

    const benchLib = LibraryExercise(
      source: LibrarySource.fit,
      id: 1,
      name: 'Bench Press',
      instructions: '',
      primaryMuscles: ['Pectoralis Major'],
      secondaryMuscles: ['Triceps'],
      muscleShares: [
        MuscleShare(name: 'Pectoralis Major', group: 'Chest', pct: 60),
        MuscleShare(name: 'Triceps', group: 'Arms', pct: 40),
      ],
    );

    test('distributes each set by the library share percentages', () {
      final out = weightedSetsPerMuscle(
        [
          sess([set('bench', 8, 60), set('bench', 8, 60)])
        ],
        exMap,
        (name) => name == 'bench press' ||
                normalizeExerciseName(name) == 'bench press'
            ? benchLib
            : null,
        DateTime(2026, 8, 2),
      );
      expect(out['Pectoralis Major'], closeTo(1.2, 0.001)); // 2 × 0.6
      expect(out['Triceps'], closeTo(0.8, 0.001));
    });

    test('falls back to the coarse primary muscle without library data', () {
      final out = weightedSetsPerMuscle(
        [
          sess([set('db_row', 10, 20)])
        ],
        exMap,
        (_) => null,
        DateTime(2026, 8, 2),
      );
      expect(out['Back'], 1);
    });

    test('warm-ups and out-of-window sessions are excluded', () {
      final out = weightedSetsPerMuscle(
        [
          sess([set('bench', 10, 20, type: SetType.warmup)])
        ],
        exMap,
        (_) => null,
        DateTime(2026, 8, 2),
      );
      expect(out, isEmpty);
    });
  });

  group('Workout model round-trips the new fields', () {
    test('supersets and feedback survive toMap/fromMap', () {
      final w = Workout(
        id: 'w1',
        date: DateTime(2026, 8, 1),
        programDayId: 'A',
        supersets: const {'bench': 'db_row'},
        feedback: const SessionFeedback(soreness: 0, difficulty: 2),
      );
      final back = Workout.fromMap('w1', w.toMap());
      expect(back.supersets, {'bench': 'db_row'});
      expect(back.supersetPartner('bench'), 'db_row');
      expect(back.supersetPartner('db_row'), 'bench'); // reverse lookup
      expect(back.supersetPartner('dips'), isNull);
      expect(back.feedback?.soreness, 0);
      expect(back.feedback?.difficulty, 2);
    });

    test('a plain workout omits the additive fields entirely', () {
      final w = Workout(id: 'w', date: DateTime(2026, 8, 1), programDayId: 'A');
      final m = w.toMap();
      expect(m.containsKey('supersets'), isFalse);
      expect(m.containsKey('feedback'), isFalse);
    });

    test('WorkoutSet type round-trips and defaults to normal', () {
      final s = WorkoutSet(
          id: 's',
          exerciseId: 'bench',
          setIndex: 0,
          reps: 5,
          weightKg: 60,
          type: SetType.drop,
          loggedAt: DateTime(2026, 8, 1));
      final back = WorkoutSet.fromMap('s', s.toMap());
      expect(back.type, SetType.drop);

      final plain = WorkoutSet(
          id: 'p',
          exerciseId: 'bench',
          setIndex: 0,
          reps: 5,
          weightKg: 60,
          loggedAt: DateTime(2026, 8, 1));
      expect(plain.toMap().containsKey('type'), isFalse);
      expect(WorkoutSet.fromMap('p', plain.toMap()).type, SetType.normal);
    });
  });
}
