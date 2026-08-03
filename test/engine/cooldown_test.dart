import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/cooldown.dart';

void main() {
  group('regionsForMuscle', () {
    test('seeded gym shorthand maps', () {
      expect(regionsForMuscle('Quads'), [StretchRegion.quads]);
      expect(regionsForMuscle('Chest'), [StretchRegion.chest]);
      expect(regionsForMuscle('Upper chest'), [StretchRegion.chest]);
      expect(regionsForMuscle('Lower chest'), [StretchRegion.chest]);
      expect(regionsForMuscle('Back'), [StretchRegion.back]);
      expect(regionsForMuscle('Triceps'), [StretchRegion.triceps]);
      expect(regionsForMuscle('Abs'), [StretchRegion.core]);
    });

    test('compound labels credit every part', () {
      expect(regionsForMuscle('Quads / Hamstrings'),
          containsAll([StretchRegion.quads, StretchRegion.hamstrings]));
      expect(regionsForMuscle('Chest / Triceps'),
          containsAll([StretchRegion.chest, StretchRegion.triceps]));
    });

    test('lower back does not double as back', () {
      final r = regionsForMuscle('Core / Lower back');
      expect(r, containsAll([StretchRegion.core, StretchRegion.lowerBack]));
      expect(r, isNot(contains(StretchRegion.back)));
    });

    test('posterior chain expands to its three regions', () {
      expect(
          regionsForMuscle('Posterior chain'),
          containsAll([
            StretchRegion.hamstrings,
            StretchRegion.glutes,
            StretchRegion.lowerBack,
          ]));
    });

    test('side delts are shoulders, not lats', () {
      expect(regionsForMuscle('Side delts'), [StretchRegion.shoulders]);
      expect(regionsForMuscle('Lateral Deltoids'), [StretchRegion.shoulders]);
    });

    test('anatomical names from library-added exercises', () {
      expect(regionsForMuscle('Latissimus Dorsi'), [StretchRegion.back]);
      expect(regionsForMuscle('Gluteus Maximus'), [StretchRegion.glutes]);
      expect(regionsForMuscle('Rectus Femoris'), [StretchRegion.quads]);
      expect(regionsForMuscle('Erector Spinae'), [StretchRegion.lowerBack]);
      expect(regionsForMuscle('Sternal head of Pectoralis Major'),
          [StretchRegion.chest]);
    });

    test('biceps femoris is a hamstring; biceps brachii shares chest', () {
      expect(regionsForMuscle('Biceps Femoris'), [StretchRegion.hamstrings]);
      expect(regionsForMuscle('Biceps'), [StretchRegion.chest]);
      expect(
          regionsForMuscle('Biceps Femoris'), isNot(contains(StretchRegion.chest)));
    });

    test('unknown or cardio text maps to nothing', () {
      expect(regionsForMuscle(''), isEmpty);
      expect(regionsForMuscle('Cardio'), isEmpty);
      expect(regionsForMuscle('Full body conditioning'), isEmpty);
    });
  });

  group('cooldownRegions', () {
    test('orders by set count, most-trained first', () {
      final r = cooldownRegions({
        'Chest': 6,
        'Triceps': 3,
        'Quads': 9,
      });
      expect(r, [
        StretchRegion.quads,
        StretchRegion.chest,
        StretchRegion.triceps,
      ]);
    });

    test('caps the list', () {
      final r = cooldownRegions({
        'Quads': 5,
        'Hamstrings': 5,
        'Chest': 5,
        'Back': 5,
        'Side delts': 5,
        'Triceps': 5,
        'Abs': 5,
      }, max: 5);
      expect(r.length, 5);
    });

    test('compound label credits both regions with its sets', () {
      final r = cooldownRegions({'Quads / Hamstrings': 4, 'Chest': 3});
      expect(r.first, isIn([StretchRegion.quads, StretchRegion.hamstrings]));
      expect(r, contains(StretchRegion.chest));
    });

    test('deterministic tie-break on enum order', () {
      expect(cooldownRegions({'Hamstrings': 3, 'Chest': 3}),
          [StretchRegion.chest, StretchRegion.hamstrings]);
    });

    test('empty and zero-set input give an empty plan', () {
      expect(cooldownRegions({}), isEmpty);
      expect(cooldownRegions({'Chest': 0}), isEmpty);
    });
  });
}
