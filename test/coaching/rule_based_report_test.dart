import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/coaching/report_data.dart';
import 'package:spotter/coaching/rule_based_report.dart';
import 'package:spotter/data/history.dart';
import 'package:spotter/engine/progression.dart';
import 'package:spotter/models/models.dart';

SessionData _session(DateTime date, List<WorkoutSet> sets) => SessionData(
    Workout(
        id: 'w',
        date: date,
        programDayId: 'A',
        startedAt: date,
        endedAt: date),
    sets);

WorkoutSet _set(String ex, int reps, double w, DateTime t) => WorkoutSet(
    id: '${ex}_${reps}_${w.toInt()}',
    exerciseId: ex,
    setIndex: 0,
    reps: reps,
    weightKg: w,
    loggedAt: t);

const _exMap = {
  'squat': Exercise(
      id: 'squat', name: 'Squat', repRangeLow: 5, repRangeHigh: 6),
};

void main() {
  final now = DateTime(2026, 6, 23, 12);
  final yesterday = now.subtract(const Duration(days: 1));

  List<SessionData> sampleSquat() => [
        _session(yesterday, [
          _set('squat', 6, 60, yesterday),
          _set('squat', 6, 60, yesterday),
        ]),
      ];

  test('buildWeeklyReportData aggregates volume and lifts', () {
    final d = buildWeeklyReportData(sampleSquat(), _exMap, Goal.both, now: now);
    expect(d.sessionCount, 1);
    expect(d.totalVolume, 720); // 60 * 6 * 2
    expect(d.lifts.length, 1);
    expect(d.lifts.first.name, 'Squat');
    expect(d.lifts.first.next.action, ProgressionAction.increaseWeight);
  });

  test('rule-based report names the lift and the next weight', () {
    final d = buildWeeklyReportData(sampleSquat(), _exMap, Goal.both, now: now);
    final text = ruleBasedWeeklyReport(d);
    expect(text, contains('1 session'));
    expect(text, contains('Squat'));
    expect(text, contains('62.5 kg'));
  });

  test('personalBests picks the strongest est 1RM per lift', () {
    final older = now.subtract(const Duration(days: 5));
    final sessions = [
      _session(yesterday, [_set('squat', 5, 80, yesterday)]), // ~93 est 1RM
      _session(older, [_set('squat', 8, 70, older)]), // ~89 est 1RM
    ];
    final pbs = personalBests(sessions, _exMap);
    expect(pbs.length, 1);
    expect(pbs.first.exerciseId, 'squat');
    expect(pbs.first.topWeightKg, 80);
    expect(pbs.first.date, yesterday);
  });

  test('sessions outside the 7-day window are excluded', () {
    final old = now.subtract(const Duration(days: 10));
    final d = buildWeeklyReportData(
        [
          _session(old, [_set('squat', 6, 60, old)])
        ],
        _exMap,
        Goal.both,
        now: now);
    expect(d.isEmpty, isTrue);
    expect(ruleBasedWeeklyReport(d), contains('No sessions logged'));
  });
}
