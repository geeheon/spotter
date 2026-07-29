import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/engine.dart';
import 'package:spotter/models/models.dart';
import 'package:spotter/state/providers.dart';

void main() {
  group('weekKey', () {
    test('every day of a week maps to the same Monday key', () {
      const expected = '2026-07-27';
      for (var d = 27; d <= 31; d++) {
        expect(weekKey(DateTime(2026, 7, d, 6)), expected);
      }
      expect(weekKey(DateTime(2026, 8, 1, 23, 59)), expected);
      expect(weekKey(DateTime(2026, 8, 2, 23, 59)), expected); // Sunday
    });

    test('the next Monday starts a new key', () {
      expect(weekKey(DateTime(2026, 8, 3)), '2026-08-03');
    });

    test('pads single-digit months and days', () {
      expect(weekKey(DateTime(2026, 1, 5)), '2026-01-05');
    });

    test('agrees with mondayOf', () {
      final d = DateTime(2026, 7, 30, 14, 20);
      final m = mondayOf(d);
      expect(weekKey(d),
          '${m.year}-${m.month.toString().padLeft(2, '0')}-${m.day.toString().padLeft(2, '0')}');
    });
  });

  group('WeeklyReport', () {
    test('round-trips through a map', () {
      final r = WeeklyReport(
        id: '2026-07-27',
        weekStart: DateTime(2026, 7, 27),
        text: 'Solid week.',
        source: 'llm',
        createdAt: DateTime(2026, 8, 2, 9),
        costUsd: 0.0012,
      );
      final back = WeeklyReport.fromMap(r.id, r.toMap());
      expect(back.text, 'Solid week.');
      expect(back.weekStart, DateTime(2026, 7, 27));
      expect(back.isAi, isTrue);
      expect(back.costUsd, closeTo(0.0012, 1e-9));
    });

    test('defaults to the rule-based source when unset', () {
      final r = WeeklyReport.fromMap('2026-07-27', {
        'week_start': DateTime(2026, 7, 27),
        'text': 'Summary.',
      });
      expect(r.source, 'rule');
      expect(r.isAi, isFalse);
      expect(r.costUsd, isNull);
    });
  });
}
