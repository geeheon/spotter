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
    expect(lines.first,
        'date,workout,exercise,set,type,reps,weight_kg,rpe,duration_min,workout_notes');
    expect(lines.length, 3);
    expect(lines[1], startsWith('2026-07-30,Workout A,Bench Press,1,warmup,10,20'));
    expect(lines[2], startsWith('2026-08-02,Workout A,Bench Press,1,normal,8,60,8.5'));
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
