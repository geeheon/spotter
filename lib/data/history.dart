import '../engine/engine.dart';
import '../models/models.dart';
import 'db.dart';
import 'exercise_library.dart';

/// One past session and its sets, used for charts and last-performance lookups.
class SessionData {
  final Workout workout;
  final List<WorkoutSet> sets;
  const SessionData(this.workout, this.sets);

  List<WorkoutSet> setsFor(String exerciseId) =>
      sets.where((s) => s.exerciseId == exerciseId).toList();
}

class LastPerformance {
  final double workingWeightKg;
  final List<int> reps;
  final DateTime date;
  final bool belowRange;
  const LastPerformance({
    required this.workingWeightKg,
    required this.reps,
    required this.date,
    required this.belowRange,
  });
}

/// Finished sessions are immutable, so their sets are fetched once per app run
/// and reused — without this, every workouts-stream emission re-issued an N+1
/// Firestore load (~hundreds of doc reads and seconds of latency).
final Map<String, SessionData> _finishedSessionCache = {};

/// Builds SessionData for the finished workouts in [workouts] (date-desc order
/// preserved), fetching only uncached set subcollections, in parallel.
Future<List<SessionData>> sessionsForWorkouts(
    Db db, List<Workout> workouts) async {
  final futures = <Future<SessionData>>[];
  for (final w in workouts) {
    if (!w.isFinished) continue; // only completed sessions feed history
    final cached = _finishedSessionCache[w.id];
    if (cached != null) {
      futures.add(Future.value(cached));
      continue;
    }
    futures.add(() async {
      final sq = await db.setsOf(w.id).orderBy('logged_at').get();
      final sets =
          sq.docs.map((d) => WorkoutSet.fromMap(d.id, d.data())).toList();
      sets.sort((a, b) {
        final c = a.loggedAt.compareTo(b.loggedAt);
        return c != 0 ? c : a.setIndex.compareTo(b.setIndex);
      });
      final data = SessionData(w, sets);
      _finishedSessionCache[w.id] = data;
      return data;
    }());
  }
  return Future.wait(futures);
}

Future<List<SessionData>> loadRecentSessions(Db db, {int limit = 40}) async {
  final wq =
      await db.workouts.orderBy('date', descending: true).limit(limit).get();
  final workouts =
      wq.docs.map((d) => Workout.fromMap(d.id, d.data())).toList();
  return sessionsForWorkouts(db, workouts);
}

List<SetEntry> toEntries(List<WorkoutSet> sets) => sets
    .map((s) => SetEntry(
        reps: s.reps,
        weightKg: s.weightKg,
        rpe: s.rpe,
        type: s.type,
        startedAt: s.startedAt,
        loggedAt: s.loggedAt))
    .toList();

/// The load one set actually moved — dumbbell pairs doubled, bodyweight
/// movements credited with the lifter's own mass. Warm-ups and cardio move
/// nothing (for volume purposes).
double setVolumeKg(WorkoutSet s, Exercise? ex, double? bodyweightKg) {
  if (s.isWarmup || (ex?.cardio ?? false)) return 0;
  // Assisted movements log the assistance weight — the machine carries that
  // much of the lifter — so the load moved is bodyweight MINUS the logged
  // figure. Adding it would credit more volume for more assistance.
  if (ex?.loadType == LoadType.assisted) {
    final moved = (bodyweightKg ?? 0) - s.weightKg;
    return moved > 0 ? moved * s.reps : 0;
  }
  return effectiveLoad(s.weightKg,
          doubled: ex?.loadType == LoadType.dumbbell,
          bodyweightKg: (ex?.bodyweight ?? false) ? (bodyweightKg ?? 0) : 0) *
      s.reps;
}

/// Honest total volume for a list of sets spanning multiple exercises.
double honestSessionVolume(
        List<WorkoutSet> sets, Map<String, Exercise> exMap, double? bodyweightKg) =>
    sets.fold(0.0, (sum, s) => sum + setVolumeKg(s, exMap[s.exerciseId], bodyweightKg));

double _workingWeight(List<WorkoutSet> sets) {
  var w = 0.0;
  for (final s in sets) {
    if (s.isWarmup) continue;
    if (s.weightKg > w) w = s.weightKg;
  }
  return w;
}

LastPerformance _perfFor(SessionData sess, String exerciseId, int repLow) {
  final es =
      sess.setsFor(exerciseId).where((s) => !s.isWarmup).toList();
  final ww = _workingWeight(es);
  final reps =
      es.where((s) => (s.weightKg - ww).abs() < 0.01).map((s) => s.reps).toList();
  final below =
      reps.isNotEmpty && reps.reduce((a, b) => a < b ? a : b) < repLow;
  return LastPerformance(
      workingWeightKg: ww, reps: reps, date: sess.workout.date, belowRange: below);
}

class PersonalBest {
  final String exerciseId;
  final String name;
  final double est1RM;
  final double topWeightKg;
  final int reps;
  final DateTime date;

  /// True for zero-load bodyweight movements, where the record is best reps
  /// in a set rather than an estimated 1RM.
  final bool isRepRecord;

  const PersonalBest({
    required this.exerciseId,
    required this.name,
    required this.est1RM,
    required this.topWeightKg,
    required this.reps,
    required this.date,
    this.isRepRecord = false,
  });
}

/// Best record per exercise across [sessions] merged with the all-time [prs]
/// collection, strongest first. Weighted lifts rank by est 1RM; zero-load
/// bodyweight movements get rep records and sort after the weighted lifts.
List<PersonalBest> personalBests(
    List<SessionData> sessions, Map<String, Exercise> exMap,
    {Map<String, PrRecord> prs = const {}}) {
  final byEx = <String, PersonalBest>{};
  final repsByEx = <String, PersonalBest>{};

  void offerWeighted(String exId, double e1, double weight, int reps, DateTime date) {
    final cur = byEx[exId];
    if (cur == null || e1 > cur.est1RM) {
      byEx[exId] = PersonalBest(
        exerciseId: exId,
        name: exMap[exId]?.name ?? exId,
        est1RM: e1,
        topWeightKg: weight,
        reps: reps,
        date: date,
      );
    }
  }

  void offerReps(String exId, int reps, DateTime date) {
    if (reps <= 0) return;
    final cur = repsByEx[exId];
    if (cur == null || reps > cur.reps) {
      repsByEx[exId] = PersonalBest(
        exerciseId: exId,
        name: exMap[exId]?.name ?? exId,
        est1RM: 0,
        topWeightKg: 0,
        reps: reps,
        date: date,
        isRepRecord: true,
      );
    }
  }

  for (final s in sessions) {
    for (final st in s.sets) {
      if (!st.countsFor1RM) continue; // ramp/drop work isn't a record
      final e1 = epley1RM(st.weightKg, st.reps);
      if (e1 > 0) {
        offerWeighted(st.exerciseId, e1, st.weightKg, st.reps, s.workout.date);
      } else if (st.weightKg == 0) {
        offerReps(st.exerciseId, st.reps, s.workout.date);
      }
    }
  }
  // The prs collection remembers records older than the recent-session window.
  for (final pr in prs.values) {
    if (pr.est1RM > 0) {
      offerWeighted(pr.exerciseId, pr.est1RM, pr.weightKg, pr.reps,
          pr.date ?? DateTime.fromMillisecondsSinceEpoch(0));
    }
    if (pr.bestReps > 0) {
      offerReps(pr.exerciseId, pr.bestReps,
          pr.bestRepsDate ?? DateTime.fromMillisecondsSinceEpoch(0));
    }
  }

  final weighted = byEx.values.toList()
    ..sort((a, b) => b.est1RM.compareTo(a.est1RM));
  // Rep records only for exercises with no weighted record at all.
  final repOnly = repsByEx.values
      .where((r) => !byEx.containsKey(r.exerciseId))
      .toList()
    ..sort((a, b) => b.reps.compareTo(a.reps));
  return [...weighted, ...repOnly];
}

/// The single best set for [exerciseId] across [sessions] by estimated 1RM,
/// with the weight/reps that produced it — used to seed the all-time `prs`
/// record with real numbers rather than just the 1RM figure.
({double est1RM, double weightKg, int reps, DateTime date})? bestSetFor(
    List<SessionData> sessions, String exerciseId) {
  ({double est1RM, double weightKg, int reps, DateTime date})? best;
  for (final s in sessions) {
    for (final st in s.sets) {
      if (st.exerciseId != exerciseId || !st.countsFor1RM) continue;
      final e = epley1RM(st.weightKg, st.reps);
      if (e <= 0) continue;
      if (best == null || e > best.est1RM) {
        best = (
          est1RM: e,
          weightKg: st.weightKg,
          reps: st.reps,
          date: s.workout.date
        );
      }
    }
  }
  return best;
}

/// Best estimated 1RM ever recorded for [exerciseId], optionally ignoring the
/// in-progress workout so a fresh set can be compared against it for a PR.
double priorBestEst1RM(List<SessionData> sessions, String exerciseId,
    {String? excludeWorkoutId}) {
  var best = 0.0;
  for (final s in sessions) {
    if (s.workout.id == excludeWorkoutId) continue;
    for (final st in s.sets) {
      if (st.exerciseId != exerciseId || !st.countsFor1RM) continue;
      final e = epley1RM(st.weightKg, st.reps);
      if (e > best) best = e;
    }
  }
  return best;
}

/// Count of sessions with logged sets in the current week (Monday start).
int sessionsThisWeek(List<SessionData> sessions, DateTime now) {
  final monday = mondayOf(now);
  return sessions
      .where((s) => s.sets.isNotEmpty && !s.workout.date.isBefore(monday))
      .length;
}

/// Most recent session (sessions are date-desc) that trained [exerciseId].
LastPerformance? lastPerformanceFor(
    List<SessionData> sessions, String exerciseId, int repLow) {
  for (final sess in sessions) {
    // A warm-up-only appearance (ramped up, then bailed) isn't a performance —
    // it would shadow the last real session with "0 kg, no reps".
    if (!sess.setsFor(exerciseId).any((s) => !s.isWarmup)) continue;
    return _perfFor(sess, exerciseId, repLow);
  }
  return null;
}

/// Progression recommendation for a program slot, derived from history.
/// Returns null weight (0) when there is no history yet.
/// [exerciseId] overrides the slot's exercise — pass the substitute when the
/// slot has been swapped, so the recommendation comes from the lift actually
/// being trained rather than the programmed one.
ProgressionResult recommendFromHistory(
    List<SessionData> sessions, ProgramSlot slot, double incrementKg,
    {bool bodyweight = false, String? exerciseId}) {
  final exId = exerciseId ?? slot.exerciseId;
  final perf = <LastPerformance>[];
  for (final sess in sessions) {
    // Same warm-up-only guard as lastPerformanceFor: an aborted ramp must not
    // become the "previous session" the progression call reasons from.
    if (!sess.setsFor(exId).any((s) => !s.isWarmup)) continue;
    perf.add(_perfFor(sess, exId, slot.repLow));
    if (perf.length >= 2) break;
  }
  if (perf.isEmpty) {
    return const ProgressionResult(
      action: ProgressionAction.repeat,
      recommendedWeightKg: 0,
      rationale: 'No history yet — log your first session to calibrate.',
    );
  }
  final last = perf.first;
  final missedPrev = perf.length >= 2 && perf[1].belowRange;
  return recommendProgression(
    repsPerSet: last.reps,
    weightKg: last.workingWeightKg,
    repLow: slot.repLow,
    repHigh: slot.repHigh,
    incrementKg: incrementKg,
    missedPreviousSession: missedPrev,
    bodyweight: bodyweight,
  );
}

/// Whether the most recent session that trained [exerciseId] missed the low
/// end of its rep range — the "previous miss" input the deload rule needs.
bool missedLastSession(
    List<SessionData> sessions, String exerciseId, int repLow) {
  final perf = lastPerformanceFor(sessions, exerciseId, repLow);
  return perf?.belowRange ?? false;
}

/// Per-session average RPE at [weightKg] for [exerciseId], oldest -> newest,
/// across the most recent [maxSessions] sessions that logged RPE at that load.
/// Feeds risingRpeAtFixedLoad for cross-session fatigue detection.
List<double> rpesAtLoad(
    List<SessionData> sessions, String exerciseId, double weightKg,
    {int maxSessions = 4}) {
  final out = <double>[];
  for (final sess in sessions) {
    final rpes = sess
        .setsFor(exerciseId)
        .where((s) =>
            !s.isWarmup &&
            (s.weightKg - weightKg).abs() < 0.01 &&
            s.rpe != null)
        .map((s) => s.rpe!)
        .toList();
    if (rpes.isEmpty) continue;
    out.add(rpes.reduce((a, b) => a + b) / rpes.length);
    if (out.length >= maxSessions) break;
  }
  return out.reversed.toList(); // sessions are date-desc; engine wants oldest first
}

/// Hard sets per primary muscle over the trailing 7 days.
Map<String, int> setsPerMuscleThisWeek(
    List<SessionData> sessions, Map<String, Exercise> exMap, DateTime now) {
  final cutoff = now.subtract(const Duration(days: 7));
  final out = <String, int>{};
  for (final s in sessions) {
    if (s.workout.date.isBefore(cutoff)) continue;
    for (final st in s.sets) {
      if (st.isWarmup) continue;
      final ex = exMap[st.exerciseId];
      // Cardio "sets" aren't hard sets — 20 min of cycling must not read as
      // a quad set (weightedSetsPerMuscle already excludes cardio).
      if (ex == null || ex.cardio) continue;
      final muscle = ex.primaryMuscle;
      if (muscle.isEmpty) continue;
      out[muscle] = (out[muscle] ?? 0) + 1;
    }
  }
  return out;
}

/// Fractional hard sets per *specific* muscle over the trailing [days] days,
/// using the fit library's percentage-weighted muscle engagement where
/// available ("Rear delts 3.5" instead of "Shoulders 12"). [lookup] resolves
/// an exercise name to its library entry; exercises with no weighted data
/// fall back to their coarse primaryMuscle at weight 1.
Map<String, double> weightedSetsPerMuscle(
  List<SessionData> sessions,
  Map<String, Exercise> exMap,
  LibraryExercise? Function(String name) lookup,
  DateTime now, {
  int days = 7,
}) {
  final cutoff = now.subtract(Duration(days: days));
  final out = <String, double>{};
  void add(String muscle, double w) {
    if (muscle.isEmpty || w <= 0) return;
    out[muscle] = (out[muscle] ?? 0) + w;
  }

  for (final s in sessions) {
    if (s.workout.date.isBefore(cutoff)) continue;
    for (final st in s.sets) {
      if (st.isWarmup) continue;
      final ex = exMap[st.exerciseId];
      if (ex == null || ex.cardio) continue;
      final shares = lookup(ex.name)?.muscleShares ?? const [];
      if (shares.isEmpty) {
        add(ex.primaryMuscle, 1);
      } else {
        for (final m in shares) {
          add(m.name, m.pct / 100);
        }
      }
    }
  }
  return out;
}

/// Feedback left on the most recent one/two finished sessions of
/// [programDayId] — the inputs [volumeAdviceFor] wants.
({SessionFeedback? latest, SessionFeedback? previous}) recentFeedbackForDay(
    List<SessionData> sessions, String programDayId) {
  SessionFeedback? latest, previous;
  for (final s in sessions) {
    if (s.workout.programDayId != programDayId) continue;
    final f = s.workout.feedback;
    if (f == null || f.isEmpty) continue;
    if (latest == null) {
      latest = f;
    } else {
      previous = f;
      break;
    }
  }
  return (latest: latest, previous: previous);
}

/// Muscles the lifter clearly trains (≥3 sets in the 7–35-day window) but has
/// not touched in the last 7 days — the rule-based "don't forget" nudge.
/// Ordered by how much prior work they were getting, biggest omission first.
List<String> neglectedMuscles(
    List<SessionData> sessions, Map<String, Exercise> exMap, DateTime now) {
  final weekAgo = now.subtract(const Duration(days: 7));
  final windowStart = now.subtract(const Duration(days: 35));
  final recent = setsPerMuscleThisWeek(sessions, exMap, now);

  final earlier = <String, int>{};
  for (final s in sessions) {
    if (s.workout.date.isBefore(windowStart) ||
        !s.workout.date.isBefore(weekAgo)) {
      continue;
    }
    for (final st in s.sets) {
      if (st.isWarmup) continue;
      final ex = exMap[st.exerciseId];
      if (ex == null || ex.cardio) continue; // match setsPerMuscleThisWeek
      final muscle = ex.primaryMuscle;
      if (muscle.isEmpty) continue;
      earlier[muscle] = (earlier[muscle] ?? 0) + 1;
    }
  }

  final out = earlier.entries
      .where((e) => e.value >= 3 && (recent[e.key] ?? 0) == 0)
      .toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in out) e.key];
}
