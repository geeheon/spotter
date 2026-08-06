import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/export_csv.dart';
import 'package:spotter/data/history.dart';
import 'package:spotter/models/models.dart';

void main() {
  final exMap = {
    'bench': const Exercise(
        id: 'bench', name: 'Bench Press', repRangeLow: 5, repRangeHigh: 8),
    'run': const Exercise(
        id: 'run',
        name: 'Treadmill, easy',
        repRangeLow: 8,
        repRangeHigh: 12,
        cardio: true),
    'dips': const Exercise(
        id: 'dips',
        name: 'Dips',
        repRangeLow: 5,
        repRangeHigh: 10,
        bodyweight: true),
    'incline': const Exercise(
        id: 'incline',
        name: 'Incline DB Press',
        repRangeLow: 8,
        repRangeHigh: 12,
        loadType: LoadType.dumbbell),
  };
  final program = const Program(id: 'main', name: 'P', days: [
    ProgramDay(id: 'A', name: 'Workout A'),
  ]);

  SessionData session(String id, DateTime date, List<WorkoutSet> sets) =>
      SessionData(
          Workout(
              id: id,
              date: date,
              programDayId: 'A',
              startedAt: date,
              endedAt: date.add(const Duration(hours: 1)),
              notes: 'felt good, solid session'),
          sets);

  test('exports one row per set, oldest session first, with header', () {
    final newer = session('w2', DateTime(2026, 8, 2), [
      WorkoutSet(
          id: 's2',
          exerciseId: 'bench',
          setIndex: 0,
          reps: 8,
          weightKg: 60,
          rpe: 8.5,
          loggedAt: DateTime(2026, 8, 2)),
    ]);
    final older = session('w1', DateTime(2026, 7, 30), [
      WorkoutSet(
          id: 's1',
          exerciseId: 'bench',
          setIndex: 0,
          reps: 10,
          weightKg: 20,
          type: SetType.warmup,
          loggedAt: DateTime(2026, 7, 30)),
    ]);

    final csv = workoutHistoryCsv([newer, older], exMap, program: program);
    final lines = csv.trim().split('\n');
    expect(
        lines.first,
        'date,workout,exercise,set,type,reps,weight_kg,load_kg,volume_kg,rpe,'
            'duration_min,workout_notes');
    expect(lines.length, 3);
    // Warm-up: logged weight kept, but it moves no counted volume.
    expect(lines[1],
        startsWith('2026-07-30,Workout A,Bench Press,1,warmup,10,20,0,0'));
    expect(lines[2],
        startsWith('2026-08-02,Workout A,Bench Press,1,normal,8,60,60,480,8.5'));
  });

  test('bodyweight lifts export the mass they actually moved', () {
    final s = session('w1', DateTime(2026, 8, 1), [
      // Unloaded dips: logged 0 kg, but 63 kg of lifter went up and down.
      WorkoutSet(
          id: 's1',
          exerciseId: 'dips',
          setIndex: 0,
          reps: 6,
          weightKg: 0,
          loggedAt: DateTime(2026, 8, 1)),
      // Belt-loaded dips add to bodyweight rather than replacing it.
      WorkoutSet(
          id: 's2',
          exerciseId: 'dips',
          setIndex: 1,
          reps: 5,
          weightKg: 5,
          loggedAt: DateTime(2026, 8, 1)),
      // Dumbbells are logged per hand; both hands did the work.
      WorkoutSet(
          id: 's3',
          exerciseId: 'incline',
          setIndex: 0,
          reps: 10,
          weightKg: 7.5,
          loggedAt: DateTime(2026, 8, 1)),
    ]);
    final rows =
        workoutHistoryCsv([s], exMap, program: program, bodyweightKg: 63)
            .trim()
            .split('\n');
    expect(rows[1], contains(',6,0,63,378,')); // reps, logged, load, volume
    expect(rows[2], contains(',5,5,68,340,'));
    expect(rows[3], contains(',10,7.5,15,150,'));
  });

  test('without a profile bodyweight, bodyweight lifts stay at zero', () {
    // No weight on file means no credit to give — better a visible 0 than an
    // invented number the app never used.
    final s = session('w1', DateTime(2026, 8, 1), [
      WorkoutSet(
          id: 's1',
          exerciseId: 'dips',
          setIndex: 0,
          reps: 6,
          weightKg: 0,
          loggedAt: DateTime(2026, 8, 1)),
    ]);
    final rows = workoutHistoryCsv([s], exMap, program: program)
        .trim()
        .split('\n');
    expect(rows[1], contains(',6,0,0,0,'));
  });

  test('cardio duration lands in duration_min', () {
    final s = session('w1', DateTime(2026, 8, 1), [
      WorkoutSet(
          id: 's1',
          exerciseId: 'run',
          setIndex: 0,
          reps: 0,
          weightKg: 0,
          durationSec: 1200,
          loggedAt: DateTime(2026, 8, 1)),
    ]);
    final csv = workoutHistoryCsv([s], exMap, program: program);
    final row = csv.trim().split('\n')[1];
    // Exercise name contains a comma -> quoted.
    expect(row, contains('"Treadmill, easy"'));
    expect(row, contains(',20,')); // 1200 s = 20 min
  });

  test('quotes fields containing commas and doubles embedded quotes', () {
    final s = SessionData(
        Workout(
            id: 'w',
            date: DateTime(2026, 8, 1),
            programDayId: 'A',
            notes: 'shoulder "clicky", watch it'),
        [
          WorkoutSet(
              id: 's',
              exerciseId: 'bench',
              setIndex: 0,
              reps: 5,
              weightKg: 60,
              loggedAt: DateTime(2026, 8, 1)),
        ]);
    final csv = workoutHistoryCsv([s], exMap, program: program);
    expect(csv, contains('"shoulder ""clicky"", watch it"'));
  });

  test('sessions with no sets are skipped', () {
    final empty = session('w0', DateTime(2026, 7, 1), const []);
    final csv = workoutHistoryCsv([empty], exMap, program: program);
    expect(csv.trim().split('\n').length, 1); // header only
  });
}
