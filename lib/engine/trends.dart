/// Week-over-week training aggregates — pure Dart, unit-tested. Feeds the
/// Progress screen's consistency heatmap and weekly tonnage chart.
library;

/// One session's contribution to the trends, decoupled from the data layer.
class SessionStat {
  final DateTime date;
  final double tonnageKg;
  final int sets;
  const SessionStat({
    required this.date,
    required this.tonnageKg,
    required this.sets,
  });
}

/// One calendar week (Monday start) of training.
class WeeklyAggregate {
  final DateTime weekStart; // Monday, midnight
  final double tonnageKg;
  final int sessionCount;
  final int setCount;
  const WeeklyAggregate({
    required this.weekStart,
    required this.tonnageKg,
    required this.sessionCount,
    required this.setCount,
  });
}

/// Midnight on the Monday of [d]'s week.
///
/// Uses calendar arithmetic rather than `subtract(Duration(days: n))`: across a
/// daylight-saving change a duration of N days is not N calendar days, which
/// would return 23:00 the previous day and bucket sessions into the wrong week.
DateTime mondayOf(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Whole calendar days from [from] to [to], DST-proof (a "day" may be 23 or 25
/// hours long, so round rather than truncate).
int daysBetween(DateTime from, DateTime to) {
  final f = DateTime(from.year, from.month, from.day);
  final t = DateTime(to.year, to.month, to.day);
  return (t.difference(f).inHours / 24).round();
}

/// [count] calendar days after [d], preserving midnight across DST.
DateTime addDays(DateTime d, int count) =>
    DateTime(d.year, d.month, d.day + count);

/// Buckets [sessions] into the [weeks] calendar weeks ending with [now]'s
/// week, oldest first. Weeks with no training are included with zeros so
/// charts show the gaps honestly. Sessions outside the window are ignored.
List<WeeklyAggregate> weeklyAggregates({
  required List<SessionStat> sessions,
  required DateTime now,
  int weeks = 8,
}) {
  final firstMonday = addDays(mondayOf(now), -7 * (weeks - 1));

  final tonnage = List<double>.filled(weeks, 0);
  final sessionCounts = List<int>.filled(weeks, 0);
  final setCounts = List<int>.filled(weeks, 0);

  for (final s in sessions) {
    final idx = daysBetween(firstMonday, mondayOf(s.date)) ~/ 7;
    if (idx < 0 || idx >= weeks) continue;
    tonnage[idx] += s.tonnageKg;
    sessionCounts[idx] += 1;
    setCounts[idx] += s.sets;
  }

  return List.generate(
    weeks,
    (i) => WeeklyAggregate(
      weekStart: addDays(firstMonday, 7 * i),
      tonnageKg: tonnage[i],
      sessionCount: sessionCounts[i],
      setCount: setCounts[i],
    ),
  );
}

/// The distinct calendar days trained, as date-only DateTimes — heatmap input.
Set<DateTime> trainedDays(Iterable<DateTime> sessionDates) => sessionDates
    .map((d) => DateTime(d.year, d.month, d.day))
    .toSet();
