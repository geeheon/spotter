import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/metrics.dart';
import 'package:spotter/engine/set_entry.dart';

void main() {
  test('epley 1RM for a single rep equals the weight', () {
    expect(epley1RM(100, 1), 100);
  });

  test('epley 1RM follows weight * (1 + reps/30)', () {
    expect(epley1RM(100, 5), closeTo(116.67, 0.01));
  });

  test('epley 1RM with invalid reps is zero', () {
    expect(epley1RM(100, 0), 0);
  });

  test('session volume sums weight * reps', () {
    final sets = [
      const SetEntry(reps: 5, weightKg: 60),
      const SetEntry(reps: 5, weightKg: 60),
      const SetEntry(reps: 8, weightKg: 40),
    ];
    expect(sessionVolume(sets), 920);
  });

  test('best est 1RM picks the strongest set', () {
    final sets = [
      const SetEntry(reps: 8, weightKg: 50), // ~63.3
      const SetEntry(reps: 3, weightKg: 70), // 77
    ];
    expect(bestEst1RM(sets), closeTo(77, 0.01));
  });
}
