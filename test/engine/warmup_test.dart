import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/warmup.dart';

void main() {
  test('barbell working weight produces a ramp from the bar', () {
    final w = warmupSets(workingWeightKg: 100, incrementKg: 2.5);
    expect(w.first.weightKg, 20); // empty bar
    expect(w.last.weightKg, lessThan(100));
    // strictly ascending, all below the working weight
    for (var i = 1; i < w.length; i++) {
      expect(w[i].weightKg, greaterThan(w[i - 1].weightKg));
      expect(w[i].weightKg, lessThan(100));
    }
  });

  test('light working weight needs no warm-up', () {
    expect(warmupSets(workingWeightKg: 20, incrementKg: 2.5), isEmpty);
    expect(warmupSets(workingWeightKg: 15, incrementKg: 2.5), isEmpty);
  });

  group('loadedWarmupSets (dumbbell / machine / cable)', () {
    test('ramps by percentage with no empty-bar set', () {
      final w = loadedWarmupSets(workingWeightKg: 30, incrementKg: 2.5);
      expect(w, isNotEmpty);
      expect(w.first.weightKg, 15); // 50%
      expect(w.last.weightKg, 22.5); // 75%
      for (final s in w) {
        expect(s.weightKg, lessThan(30));
        expect(s.weightKg, greaterThan(0));
      }
    });

    test('is strictly ascending', () {
      final w = loadedWarmupSets(workingWeightKg: 40, incrementKg: 2.5);
      for (var i = 1; i < w.length; i++) {
        expect(w[i].weightKg, greaterThan(w[i - 1].weightKg));
      }
    });

    test('a near-empty load needs no ramp', () {
      expect(loadedWarmupSets(workingWeightKg: 5, incrementKg: 2.5), isEmpty);
      expect(loadedWarmupSets(workingWeightKg: 0, incrementKg: 2.5), isEmpty);
    });

    test('coarse increments never duplicate a step', () {
      final w = loadedWarmupSets(workingWeightKg: 24, incrementKg: 8);
      final weights = w.map((s) => s.weightKg).toList();
      expect(weights.toSet().length, weights.length);
    });
  });

  group('warmupFor dispatches on load kind', () {
    test('barbell starts at the bar', () {
      final w = warmupFor(
          kind: LoadKind.barbell, workingWeightKg: 100, incrementKg: 2.5);
      expect(w.first.weightKg, 20);
    });

    test('loaded skips the bar', () {
      final w = warmupFor(
          kind: LoadKind.loaded, workingWeightKg: 30, incrementKg: 2.5);
      expect(w.first.weightKg, 15);
    });

    test('bodyweight gets no ramp', () {
      expect(
          warmupFor(
              kind: LoadKind.unloaded, workingWeightKg: 0, incrementKg: 2.5),
          isEmpty);
    });
  });
}
