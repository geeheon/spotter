import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/history.dart';
import 'package:spotter/models/models.dart';

SessionData _session(String id, DateTime date, List<WorkoutSet> sets) =>
    SessionData(
      Workout(id: id, date: date, programDayId: 'A', endedAt: date),
      sets,
    );

WorkoutSet _set(String exId, int i, DateTime at) => WorkoutSet(
      id: '$exId-$i',
      exerciseId: exId,
      setIndex: i,
      reps: 8,
      weightKg: 40,
      loggedAt: at,
    );

void main() {
  final now = DateTime(2026, 8, 3);
  final exMap = {
    'squat': const Exercise(
        id: 'squat', name: 'Squat', primaryMuscle: 'Quads',
        repRangeLow: 5, repRangeHigh: 8),
    'curl': const Exercise(
        id: 'curl', name: 'Curl', primaryMuscle: 'Biceps',
        repRangeLow: 8, repRangeHigh: 12),
  };

  group('neglectedMuscles', () {
    test('flags a regularly trained muscle untouched for a week', () {
      final old = now.subtract(const Duration(days: 10));
      final sessions = [
        _session('recent', now.subtract(const Duration(days: 2)),
            [_set('curl', 0, now), _set('curl', 1, now)]),
        _session('old', old,
            [for (var i = 0; i < 3; i++) _set('squat', i, old)]),
      ];
      expect(neglectedMuscles(sessions, exMap, now), ['Quads']);
    });

    test('quiet when everything trained this week', () {
      final sessions = [
        _session('recent', now.subtract(const Duration(days: 1)),
            [_set('squat', 0, now), _set('curl', 0, now)]),
      ];
      expect(neglectedMuscles(sessions, exMap, now), isEmpty);
    });

    test('ignores muscles with too little prior work', () {
      final old = now.subtract(const Duration(days: 10));
      final sessions = [
        _session('old', old, [_set('squat', 0, old), _set('squat', 1, old)]),
      ];
      // Only 2 earlier sets — below the ≥3 "clearly trains this" bar.
      expect(neglectedMuscles(sessions, exMap, now), isEmpty);
    });
  });
}
