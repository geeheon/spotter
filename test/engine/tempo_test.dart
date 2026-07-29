import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/set_entry.dart';
import 'package:spotter/engine/tempo.dart';

void main() {
  test('steady set durations -> no drift', () {
    final t = analyzeTempo(setDurations: [
      const Duration(seconds: 30),
      const Duration(seconds: 32),
      const Duration(seconds: 31),
    ]);
    expect(t.driftFlag, false);
  });

  test('back half much longer -> drift flagged', () {
    final t = analyzeTempo(setDurations: [
      const Duration(seconds: 20),
      const Duration(seconds: 20),
      const Duration(seconds: 40),
      const Duration(seconds: 45),
    ]);
    expect(t.driftFlag, true);
  });

  test('fewer than two timed sets -> no drift', () {
    final t = analyzeTempo(setDurations: [const Duration(seconds: 30)]);
    expect(t.driftFlag, false);
  });

  test('setDurationsFromSets uses logged - started', () {
    final base = DateTime(2026, 1, 1, 10, 0, 0);
    final sets = [
      SetEntry(
          reps: 5,
          weightKg: 60,
          startedAt: base,
          loggedAt: base.add(const Duration(seconds: 35))),
    ];
    expect(setDurationsFromSets(sets).single, const Duration(seconds: 35));
  });
}
