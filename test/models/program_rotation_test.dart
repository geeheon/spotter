import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/models/models.dart';

/// The seeded shape: a rotation where one day repeats inside a single cycle.
const _abac = Program(
  id: 'main',
  name: '3-Day Full Body',
  rotation: ['A', 'B', 'A', 'C'],
  days: [
    ProgramDay(id: 'A', name: 'Workout A'),
    ProgramDay(id: 'B', name: 'Workout B'),
    ProgramDay(id: 'C', name: 'Workout C'),
  ],
);

void main() {
  group('Program rotation with a repeated day', () {
    test('no history starts the cycle', () {
      expect(_abac.nextDayAfterHistory(const [])?.id, 'A');
    });

    test('walks a full cycle instead of ping-ponging A/B', () {
      // History accumulates most-recent-first as sessions finish.
      final done = <String>[];
      final walked = <String>[];
      for (var i = 0; i < 8; i++) {
        final next = _abac.nextDayAfterHistory(List.of(done))!;
        walked.add(next.id);
        done.insert(0, next.id);
      }
      expect(walked, ['A', 'B', 'A', 'C', 'A', 'B', 'A', 'C']);
    });

    test('second A in the cycle is followed by C, not B', () {
      // Most recent first: did A, then B, then A again.
      expect(_abac.nextDayAfterHistory(const ['A', 'B', 'A'])?.id, 'C');
    });

    test('first A in the cycle is still followed by B', () {
      expect(_abac.nextDayAfterHistory(const ['A', 'C', 'A'])?.id, 'B');
    });

    test('an ambiguous single-day history takes the first occurrence', () {
      expect(_abac.nextDayAfterHistory(const ['A'])?.id, 'B');
      expect(_abac.nextDayAfterHistory(const ['B'])?.id, 'A');
    });

    test('a day outside the rotation restarts the cycle', () {
      expect(_abac.nextDayAfterHistory(const ['Z', 'B'])?.id, 'A');
    });

    test('history longer than one cycle does not run off the rotation', () {
      expect(
          _abac.nextDayAfterHistory(
              const ['A', 'B', 'A', 'C', 'A', 'B', 'A'])?.id,
          'C');
    });

    test('empty rotation falls back to the first day', () {
      const p = Program(
          id: 'p', name: 'p', days: [ProgramDay(id: 'X', name: 'X')]);
      expect(p.nextDayAfterHistory(const ['X'])?.id, 'X');
    });
  });
}
