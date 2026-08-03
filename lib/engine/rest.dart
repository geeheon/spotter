import '../models/enums.dart';
import 'set_entry.dart';
import 'util.dart';

enum RestVerdict { rushing, onTrack, stalling }

class RestRange {
  final Duration low;
  final Duration high;
  const RestRange(this.low, this.high);
}

/// Goal-based rest targets (brief §3): strength 2.5–4 min, hypertrophy 1–2 min,
/// "both" a blended 1.5–3.5 min band. Fat loss keeps density high with short
/// 45–90 s rests.
RestRange restTargetFor(Goal goal) => switch (goal) {
      Goal.strength =>
        const RestRange(Duration(seconds: 150), Duration(seconds: 240)),
      Goal.hypertrophy =>
        const RestRange(Duration(seconds: 60), Duration(seconds: 120)),
      Goal.both =>
        const RestRange(Duration(seconds: 90), Duration(seconds: 210)),
      Goal.fatLoss =>
        const RestRange(Duration(seconds: 45), Duration(seconds: 90)),
    };

class RestFeedback {
  final RestVerdict verdict;
  final Duration avgRest;
  final RestRange target;
  final String message;

  const RestFeedback({
    required this.verdict,
    required this.avgRest,
    required this.target,
    required this.message,
  });
}

RestFeedback analyzeRest({
  required List<Duration> restPeriods,
  required Goal goal,
}) {
  final target = restTargetFor(goal);
  if (restPeriods.isEmpty) {
    return RestFeedback(
      verdict: RestVerdict.onTrack,
      avgRest: Duration.zero,
      target: target,
      message: 'Not enough sets to judge rest yet.',
    );
  }
  final avgSecs =
      restPeriods.map((d) => d.inSeconds).reduce((a, b) => a + b) /
          restPeriods.length;
  final avg = Duration(seconds: avgSecs.round());
  if (avg < target.low) {
    return RestFeedback(
      verdict: RestVerdict.rushing,
      avgRest: avg,
      target: target,
      message:
          'Averaging ${mmss(avg)} between sets — quick for this goal. Give it ${mmss(target.low)}+.',
    );
  }
  if (avg > target.high) {
    return RestFeedback(
      verdict: RestVerdict.stalling,
      avgRest: avg,
      target: target,
      message:
          'Averaging ${mmss(avg)} between sets — longer than needed. Tighten toward ${mmss(target.high)}.',
    );
  }
  return RestFeedback(
    verdict: RestVerdict.onTrack,
    avgRest: avg,
    target: target,
    message: 'Rest is on track at ${mmss(avg)}.',
  );
}

/// Rest gap between consecutive sets: start of set N+1 minus the log time of
/// set N (falls back to the log time when a start time is absent).
List<Duration> restPeriodsFromSets(List<SetEntry> sets) {
  final out = <Duration>[];
  for (var i = 1; i < sets.length; i++) {
    final prevLogged = sets[i - 1].loggedAt;
    final thisStart = sets[i].startedAt ?? sets[i].loggedAt;
    if (prevLogged == null || thisStart == null) continue;
    final d = thisStart.difference(prevLogged);
    if (d.inSeconds >= 0) out.add(d);
  }
  return out;
}
