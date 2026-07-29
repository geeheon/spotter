import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/voice/number_words.dart';

void main() {
  String n(String s) => normalizeNumberWords(s);

  test('single digits and teens', () {
    expect(n('five'), '5');
    expect(n('twelve'), '12');
    expect(n('nineteen'), '19');
  });

  test('tens plus units', () {
    expect(n('sixty five'), '65');
    expect(n('twenty'), '20');
    expect(n('ninety nine'), '99');
  });

  test('hundreds', () {
    expect(n('one hundred thirty five'), '135');
    expect(n('one hundred and thirty five'), '135');
    expect(n('two hundred twenty'), '220');
  });

  test('decimals via point', () {
    expect(n('sixty two point five'), '62.5');
    expect(n('seven point five'), '7.5');
  });

  test('and a half becomes point five', () {
    expect(n('sixty two and a half'), '62.5');
  });

  test('leaves non-number words and digits alone', () {
    expect(n('five by five sixty five kilos rpe seven'),
        '5 by 5 65 kilos rpe 7');
    expect(n('8 reps 60 kilos'), '8 reps 60 kilos');
  });
}
