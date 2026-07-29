import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/trends.dart';

void main() {
  group('mondayOf', () {
    test('returns midnight Monday for any weekday', () {
      expect(mondayOf(DateTime(2026, 7, 28, 18, 30)), DateTime(2026, 7, 27));
      expect(mondayOf(DateTime(2026, 7, 27)), DateTime(2026, 7, 27));
      expect(mondayOf(DateTime(2026, 8, 2, 23, 59)), DateTime(2026, 7, 27));
    });

    test('crosses a month boundary backwards', () {
      // Wed 1 Jul 2026 -> Mon 29 Jun 2026
      expect(mondayOf(DateTime(2026, 7, 1)), DateTime(2026, 6, 29));
    });

    test('stays at midnight across a DST change', () {
      // Whatever the local zone, the result must be an exact local midnight.
      for (final d in [
        DateTime(2026, 3, 29, 12),
        DateTime(2026, 3, 30, 12),
        DateTime(2026, 10, 25, 12),
        DateTime(2026, 11, 3, 12),
      ]) {
        final m = mondayOf(d);
        expect(m.hour, 0, reason: 'midnight for $d');
        expect(m.minute, 0);
        expect(m.weekday, DateTime.monday);
      }
    });
  });

  group('daysBetween / addDays', () {
    test('counts whole calendar days across DST', () {
      expect(daysBetween(DateTime(2026, 3, 25), DateTime(2026, 4, 1)), 7);
      expect(daysBetween(DateTime(2026, 10, 22), DateTime(2026, 10, 29)), 7);
      expect(daysBetween(DateTime(2026, 7, 28), DateTime(2026, 7, 27)), -1);
    });

    test('addDays keeps midnight and rolls months', () {
      expect(addDays(DateTime(2026, 6, 29), 7), DateTime(2026, 7, 6));
      expect(addDays(DateTime(2026, 7, 6), -7), DateTime(2026, 6, 29));
      expect(addDays(DateTime(2026, 3, 29), 1).hour, 0);
    });
  });

  group('weeklyAggregates', () {
    final now = DateTime(2026, 7, 28); // Tuesday; week starts Mon 27 Jul

    test('buckets sessions into the right weeks, oldest first', () {
      final out = weeklyAggregates(
        sessions: [
          SessionStat(date: DateTime(2026, 7, 27), tonnageKg: 1000, sets: 10),
          SessionStat(date: DateTime(2026, 7, 22), tonnageKg: 800, sets: 8),
          SessionStat(date: DateTime(2026, 7, 20), tonnageKg: 700, sets: 7),
        ],
        now: now,
        weeks: 3,
      );
      expect(out.length, 3);
      expect(out.first.weekStart, DateTime(2026, 7, 13));
      expect(out.last.weekStart, DateTime(2026, 7, 27));
      expect(out[0].tonnageKg, 0);
      expect(out[1].tonnageKg, 1500);
      expect(out[1].sessionCount, 2);
      expect(out[1].setCount, 15);
      expect(out[2].tonnageKg, 1000);
    });

    test('empty weeks are present with zeros', () {
      final out = weeklyAggregates(sessions: const [], now: now, weeks: 4);
      expect(out.length, 4);
      expect(out.every((w) => w.tonnageKg == 0 && w.sessionCount == 0), true);
    });

    test('sessions outside the window are ignored', () {
      final out = weeklyAggregates(
        sessions: [
          SessionStat(date: DateTime(2026, 1, 1), tonnageKg: 999, sets: 9),
        ],
        now: now,
        weeks: 2,
      );
      expect(out.every((w) => w.tonnageKg == 0), true);
    });
  });

  group('trainedDays', () {
    test('collapses to distinct date-only days', () {
      final days = trainedDays([
        DateTime(2026, 7, 27, 6, 30),
        DateTime(2026, 7, 27, 18, 0),
        DateTime(2026, 7, 25, 9, 0),
      ]);
      expect(days, {DateTime(2026, 7, 27), DateTime(2026, 7, 25)});
    });
  });
}
