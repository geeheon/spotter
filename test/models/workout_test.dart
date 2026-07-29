import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/models/models.dart';

void main() {
  group('Workout skip/swap', () {
    test('defaults to no skips or swaps', () {
      final w = Workout(id: 'w', date: DateTime(2026, 7, 28), programDayId: 'A');
      expect(w.skipped, isEmpty);
      expect(w.swaps, isEmpty);
      expect(w.effectiveExerciseId('bench'), 'bench');
    });

    test('effectiveExerciseId resolves a swap', () {
      final w = Workout(
        id: 'w',
        date: DateTime(2026, 7, 28),
        programDayId: 'A',
        swaps: const {'bench': 'db_press'},
      );
      expect(w.effectiveExerciseId('bench'), 'db_press');
      expect(w.effectiveExerciseId('squat'), 'squat');
    });

    test('round-trips skips and swaps through a map', () {
      final w = Workout(
        id: 'w',
        date: DateTime(2026, 7, 28),
        programDayId: 'A',
        skipped: const ['rows'],
        swaps: const {'bench': 'db_press'},
      );
      final back = Workout.fromMap('w', w.toMap());
      expect(back.skipped, ['rows']);
      expect(back.swaps, {'bench': 'db_press'});
      expect(back.effectiveExerciseId('bench'), 'db_press');
    });

    test('reads legacy documents that predate the fields', () {
      final w = Workout.fromMap('w', {
        'date': DateTime(2026, 7, 1),
        'program_day_id': 'A',
      });
      expect(w.skipped, isEmpty);
      expect(w.swaps, isEmpty);
    });

    test('tolerates loosely typed Firestore values', () {
      final w = Workout.fromMap('w', {
        'date': DateTime(2026, 7, 1),
        'program_day_id': 'A',
        'skipped': <dynamic>['rows', 'dips'],
        'swaps': <dynamic, dynamic>{'bench': 'db_press'},
      });
      expect(w.skipped, ['rows', 'dips']);
      expect(w.effectiveExerciseId('bench'), 'db_press');
    });

    test('copyWith preserves skips and swaps when not overridden', () {
      final w = Workout(
        id: 'w',
        date: DateTime(2026, 7, 28),
        programDayId: 'A',
        skipped: const ['rows'],
        swaps: const {'bench': 'db_press'},
      );
      final finished = w.copyWith(endedAt: DateTime(2026, 7, 28, 18));
      expect(finished.skipped, ['rows']);
      expect(finished.swaps, {'bench': 'db_press'});
      expect(finished.isFinished, isTrue);
    });
  });
}
