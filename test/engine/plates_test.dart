import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/plates.dart';

void main() {
  test('60 kg on a 20 kg bar is one 20 per side', () {
    expect(platesPerSide(60), [20]);
  });

  test('100 kg is two 20s per side', () {
    expect(platesPerSide(100), [20, 20]);
  });

  test('62.5 kg uses a 20 and a 1.25 per side', () {
    expect(platesPerSide(62.5), [20, 1.25]);
  });

  test('bar weight or less needs no plates', () {
    expect(platesPerSide(20), isEmpty);
    expect(platesPerSide(15), isEmpty);
  });

  group('plateLoad reports what is actually achievable', () {
    test('an exact weight is not flagged as approximate', () {
      final l = plateLoad(100);
      expect(l.achievedKg, 100);
      expect(l.isApproximate, isFalse);
    });

    test('61 kg cannot be made and says so', () {
      final l = plateLoad(61);
      expect(l.perSide, [20]);
      expect(l.achievedKg, 60); // NOT 61 — the old code implied 61
      expect(l.isApproximate, isTrue);
    });

    test('bar alone reports the bar weight', () {
      final l = plateLoad(20);
      expect(l.perSide, isEmpty);
      expect(l.achievedKg, 20);
      expect(l.isApproximate, isFalse);
    });

    test('a restricted plate set reports the shortfall', () {
      final l = plateLoad(100, available: const [20]);
      expect(l.perSide, [20, 20]);
      expect(l.achievedKg, 100);

      final short = plateLoad(95, available: const [20]);
      expect(short.achievedKg, 60);
      expect(short.isApproximate, isTrue);
    });

    test('a heavier bar shifts the maths', () {
      final l = plateLoad(100, barKg: 25);
      expect(l.achievedKg, 100);
      expect(l.perSide, [20, 15, 2.5]);
    });
  });

  group('loadableWeight', () {
    test('snaps down to something the plates can make', () {
      expect(loadableWeight(61), 60);
      expect(loadableWeight(62.5), 62.5);
      expect(loadableWeight(100), 100);
    });

    test('leaves sub-bar weights alone (dumbbells, bodyweight)', () {
      expect(loadableWeight(15), 15);
    });
  });
}
