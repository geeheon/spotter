import '../engine/progression.dart';
import '../engine/util.dart';
import 'report_data.dart';

/// Generates a clean weekly summary with NO LLM — the graceful-degradation
/// path used when no API key is present. Pure, deterministic, testable.
String ruleBasedWeeklyReport(WeeklyReportData d) {
  if (d.isEmpty) {
    return 'No sessions logged in the last 7 days. Log a workout and your '
        'weekly summary will appear here.';
  }

  final b = StringBuffer();
  final sess = d.sessionCount == 1 ? 'session' : 'sessions';
  b.writeln(
      'You trained ${d.sessionCount} $sess this week, moving ${d.totalVolume.round()} kg '
      'of total volume.');
  b.writeln();

  final progressing =
      d.lifts.where((l) => l.next.action == ProgressionAction.increaseWeight);
  if (progressing.isNotEmpty) {
    b.writeln('Ready to add weight next time:');
    for (final l in progressing) {
      b.writeln('• ${l.name} → ${fmtKg(l.next.recommendedWeightKg)} kg '
          '(you topped the range).');
    }
    b.writeln();
  }

  final holding =
      d.lifts.where((l) => l.next.action == ProgressionAction.repeat);
  if (holding.isNotEmpty) {
    b.writeln('Keep the weight, chase more reps:');
    for (final l in holding) {
      b.writeln(
          '• ${l.name}: ${fmtKg(l.topWeightKg)} kg, est 1RM ${l.est1RM.round()} kg.');
    }
    b.writeln();
  }

  final watch = d.lifts.where((l) =>
      l.next.action == ProgressionAction.hold ||
      l.next.action == ProgressionAction.deload);
  if (watch.isNotEmpty) {
    b.writeln('Worth watching:');
    for (final l in watch) {
      b.writeln('• ${l.name}: ${l.next.rationale}');
    }
    b.writeln();
  }

  b.write('Consistency is the whole game — keep showing up.');
  return b.toString().trim();
}
