import 'set_entry.dart';
import 'util.dart';

class TempoFeedback {
  final Duration avgSetDuration;
  final bool driftFlag;
  final String message;

  const TempoFeedback({
    required this.avgSetDuration,
    required this.driftFlag,
    required this.message,
  });
}

/// Uses set duration (logged - started) as a rough proxy for time-under-tension.
/// Flags when the back-half of an exercise's sets take markedly longer than the
/// front-half — a sign of accumulating fatigue.
TempoFeedback analyzeTempo({
  required List<Duration> setDurations,
  double driftThreshold = 1.5,
}) {
  if (setDurations.length < 2) {
    return TempoFeedback(
      avgSetDuration:
          setDurations.isEmpty ? Duration.zero : setDurations.first,
      driftFlag: false,
      message: 'Not enough timed sets to judge tempo.',
    );
  }
  double avg(List<Duration> l) =>
      l.map((d) => d.inSeconds).reduce((a, b) => a + b) / l.length;
  final n = setDurations.length;
  final half = (n ~/ 2).clamp(1, n);
  final firstHalf = setDurations.sublist(0, half);
  final secondHalf = setDurations.sublist(n - half);
  final a1 = avg(firstHalf);
  final ratio = a1 == 0 ? 1.0 : avg(secondHalf) / a1;
  final avgDur = Duration(seconds: avg(setDurations).round());
  final drift = ratio >= driftThreshold;
  return TempoFeedback(
    avgSetDuration: avgDur,
    driftFlag: drift,
    message: drift
        ? 'Sets are taking longer as you go (${mmss(avgDur)} avg) — accumulating fatigue.'
        : 'Set durations are steady (${mmss(avgDur)} avg).',
  );
}

/// Set duration proxy = logged time minus start time, per set.
List<Duration> setDurationsFromSets(List<SetEntry> sets) {
  final out = <Duration>[];
  for (final s in sets) {
    final st = s.startedAt;
    final lg = s.loggedAt;
    if (st != null && lg != null) {
      final d = lg.difference(st);
      if (d.inSeconds >= 0) out.add(d);
    }
  }
  return out;
}
