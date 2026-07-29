import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/voice/set_parser.dart';

void main() {
  group('parseSetUtterance — brief examples', () {
    test('"five by five sixty five kilos rpe seven"', () {
      final p = parseSetUtterance('five by five sixty five kilos rpe seven');
      expect(p.reps, 5);
      expect(p.weightKg, 65);
      expect(p.rpe, 7);
    });

    test('"135 for 8"', () {
      final p = parseSetUtterance('135 for 8');
      expect(p.weightKg, 135);
      expect(p.reps, 8);
    });

    test('"8 reps 60 kilos felt easy"', () {
      final p = parseSetUtterance('8 reps 60 kilos felt easy');
      expect(p.reps, 8);
      expect(p.weightKg, 60);
      expect(p.rpe, isNull);
      expect(p.hasRepsAndWeight, isTrue);
    });
  });

  group('parseSetUtterance — labelled forms', () {
    test('weight unit then reps label', () {
      final p = parseSetUtterance('60 kg 8 reps rpe 8');
      expect(p.weightKg, 60);
      expect(p.reps, 8);
      expect(p.rpe, 8);
    });

    test('"60 kg for 8"', () {
      final p = parseSetUtterance('60 kg for 8');
      expect(p.weightKg, 60);
      expect(p.reps, 8);
    });

    test('"8 at 60"', () {
      final p = parseSetUtterance('8 at 60');
      expect(p.reps, 8);
      expect(p.weightKg, 60);
    });

    test('reps-first word form "five reps at one hundred kilos"', () {
      final p = parseSetUtterance('five reps at one hundred kilos');
      expect(p.reps, 5);
      expect(p.weightKg, 100);
    });

    test('"5x5 70 kilos"', () {
      final p = parseSetUtterance('5x5 70 kilos');
      expect(p.reps, 5);
      expect(p.weightKg, 70);
    });

    test('"65 by 5" is weight-by-reps, not sets-by-reps', () {
      final p = parseSetUtterance('65 by 5');
      expect(p.weightKg, 65);
      expect(p.reps, 5);
    });

    test('"5 by 5" stays sets-by-reps with no weight', () {
      final p = parseSetUtterance('5 by 5');
      expect(p.reps, 5);
      expect(p.weightKg, isNull);
    });

    test('hyphenated number words parse ("sixty-five kilos for five")', () {
      final p = parseSetUtterance('sixty-five kilos for five');
      expect(p.weightKg, 65);
      expect(p.reps, 5);
    });
  });

  group('parseSetUtterance — units and decimals', () {
    test('pounds convert to kg (nearest 0.5)', () {
      final p = parseSetUtterance('135 pounds for 5');
      expect(p.reps, 5);
      expect(p.weightKg, 61.0); // 135 lb = 61.23 kg -> 61.0
    });

    test('half weights via point', () {
      final p = parseSetUtterance('sixty two point five kilos 6 reps');
      expect(p.weightKg, 62.5);
      expect(p.reps, 6);
    });
  });

  group('parseSetUtterance — partial / low confidence', () {
    test('weight only', () {
      final p = parseSetUtterance('100 kg');
      expect(p.weightKg, 100);
      expect(p.reps, isNull);
      expect(p.hasRepsAndWeight, isFalse);
    });

    test('reps only', () {
      final p = parseSetUtterance('12 reps');
      expect(p.reps, 12);
      expect(p.weightKg, isNull);
    });

    test('no numbers -> empty, zero confidence', () {
      final p = parseSetUtterance('that felt heavy');
      expect(p.reps, isNull);
      expect(p.weightKg, isNull);
      expect(p.confidence, 0);
    });

    test('full parse is high confidence', () {
      final p = parseSetUtterance('8 reps 60 kg');
      expect(p.confidence, greaterThanOrEqualTo(0.9));
      expect(p.hasRepsAndWeight, isTrue);
    });
  });
}
