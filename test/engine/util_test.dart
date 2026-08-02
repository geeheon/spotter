import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/util.dart';

void main() {
  group('mmss', () {
    test('formats minutes and padded seconds', () {
      expect(mmss(const Duration(seconds: 98)), '1:38');
      expect(mmss(const Duration(seconds: 5)), '0:05');
    });
  });

  group('hms', () {
    test('seconds only', () {
      expect(hms(const Duration(seconds: 38)), '38s');
    });

    test('minutes and seconds', () {
      expect(hms(const Duration(minutes: 45, seconds: 12)), '45m 12s');
    });

    test('hours, minutes and seconds', () {
      expect(hms(const Duration(hours: 1, minutes: 24, seconds: 29)),
          '1h 24m 29s');
    });

    test('a left-open overnight session reads sanely', () {
      // 1424:29 in the old m:ss format.
      expect(hms(const Duration(minutes: 1424, seconds: 29)), '23h 44m 29s');
    });

    test('zero', () {
      expect(hms(Duration.zero), '0s');
    });
  });
}
