import '../data/history.dart';
import '../engine/engine.dart';
import '../models/models.dart';

/// Per-exercise rollup for the weekly window.
class ExerciseProgress {
  final String exerciseId;
  final String name;
  final double topWeightKg;
  final int topReps;
  final double est1RM;
  final double volume;
  final ProgressionResult next;

  const ExerciseProgress({
    required this.exerciseId,
    required this.name,
    required this.topWeightKg,
    required this.topReps,
    required this.est1RM,
    required this.volume,
    required this.next,
  });
}

/// The deterministic Layer-A snapshot a weekly report is built from — whether
/// the narrative comes from the rule-based generator or the LLM.
class WeeklyReportData {
  final DateTime from;
  final DateTime to;
  final int sessionCount;
  final double totalVolume;
  final List<ExerciseProgress> lifts;
  final Goal goal;

  const WeeklyReportData({
    required this.from,
    required this.to,
    required this.sessionCount,
    required this.totalVolume,
    required this.lifts,
    required this.goal,
  });

  bool get isEmpty => sessionCount == 0;
}

/// Aggregates recent sessions (date-desc) into a weekly snapshot.
WeeklyReportData buildWeeklyReportData(
  List<SessionData> sessions,
  Map<String, Exercise> exMap,
  Goal goal, {
  required DateTime now,
  int days = 7,
  double? bodyweightKg,
}) {
  final from = addDays(now, -days);
  final inWindow = sessions
      .where((s) => !s.workout.date.isBefore(from) && s.sets.isNotEmpty)
      .toList();

  var totalVolume = 0.0;
  final byExercise = <String, List<WorkoutSet>>{};
  for (final s in inWindow) {
    // Honest volume — the same dumbbell-doubled / bodyweight-credited figure
    // every screen shows, so the report's tonnage matches the app.
    totalVolume += honestSessionVolume(s.sets, exMap, bodyweightKg);
    for (final st in s.sets) {
      (byExercise[st.exerciseId] ??= []).add(st);
    }
  }

  final lifts = <ExerciseProgress>[];
  byExercise.forEach((exId, sets) {
    final ex = exMap[exId];
    // Cardio has no reps/weight — a progress row would read "hold 0 kg" and
    // feed the LLM a phantom deload candidate.
    if (ex?.cardio ?? false) return;
    final entries = toEntries(sets);
    var topW = 0.0;
    var topR = 0;
    for (final st in sets) {
      if (st.isWarmup) continue; // a mistagged heavy ramp set isn't a top set
      if (st.weightKg > topW || (st.weightKg == topW && st.reps > topR)) {
        topW = st.weightKg;
        topR = st.reps;
      }
    }
    final slot = ProgramSlot(
      exerciseId: exId,
      sets: sets.length,
      repLow: ex?.repRangeLow ?? 5,
      repHigh: ex?.repRangeHigh ?? 8,
    );
    lifts.add(ExerciseProgress(
      exerciseId: exId,
      name: ex?.name ?? exId,
      topWeightKg: topW,
      topReps: topR,
      est1RM: bestEst1RM(entries),
      volume: honestSessionVolume(sets, exMap, bodyweightKg),
      next: recommendFromHistory(sessions, slot, ex?.incrementKg ?? 2.5,
          bodyweight: ex?.bodyweight ?? false),
    ));
  });
  lifts.sort((a, b) => b.volume.compareTo(a.volume));

  return WeeklyReportData(
    from: from,
    to: now,
    sessionCount: inWindow.length,
    totalVolume: totalVolume,
    lifts: lifts,
    goal: goal,
  );
}
