import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/fatigue.dart';

void main() {
  group('analyzeFatigue', () {
    test('reps dropping >= 2 across sets is flagged', () {
      final f = analyzeFatigue(repsPerSet: [8, 6, 5], restPeriods: []);
      expect(f.droppingReps, true);
    });

    test('stable reps are not flagged', () {
      final f = analyzeFatigue(repsPerSet: [6, 6, 6], restPeriods: []);
      expect(f.droppingReps, false);
      expect(f.severity, FatigueSeverity.none);
    });

    test('rest lengthening >= 40% is flagged', () {
      final f = analyzeFatigue(repsPerSet: [
        6,
        6
      ], restPeriods: [
        const Duration(seconds: 90),
        const Duration(seconds: 160)
      ]);
      expect(f.lengtheningRest, true);
    });

    test('two flags -> notable severity', () {
      final f = analyzeFatigue(repsPerSet: [
        8,
        6,
        4
      ], restPeriods: [
        const Duration(seconds: 90),
        const Duration(seconds: 200)
      ]);
      expect(f.severity, FatigueSeverity.notable);
      expect(f.any, true);
    });

    test('rising rpe alone -> mild', () {
      final f = analyzeFatigue(
          repsPerSet: [6, 6], restPeriods: [], risingRpeAtLoad: true);
      expect(f.risingRpeAtLoad, true);
      expect(f.severity, FatigueSeverity.mild);
    });
  });

  group('risingRpeAtFixedLoad', () {
    test('a rise of >= 1 across sessions is rising', () {
      expect(risingRpeAtFixedLoad([7, 7.5, 8.5]), true);
    });
    test('flat rpe is not rising', () {
      expect(risingRpeAtFixedLoad([8, 8, 8]), false);
    });
    test('needs at least two data points', () {
      expect(risingRpeAtFixedLoad([9]), false);
    });
  });
}
