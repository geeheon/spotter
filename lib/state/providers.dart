import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../data/exercise_library.dart';
import '../data/history.dart';
import '../engine/engine.dart';
import '../models/models.dart';

/// Overridden in main() with the resolved (anonymous) auth uid.
final uidProvider = Provider<String>((ref) => throw UnimplementedError());

final firestoreProvider =
    Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);

final dbProvider = Provider<Db>(
    (ref) => Db(ref.watch(firestoreProvider), ref.watch(uidProvider)));

final profileProvider =
    StreamProvider<Profile?>((ref) => ref.watch(dbProvider).profileStream());

final exercisesProvider = StreamProvider<List<Exercise>>(
    (ref) => ref.watch(dbProvider).exercisesStream());

final exerciseMapProvider = Provider<Map<String, Exercise>>((ref) {
  final list = ref.watch(exercisesProvider).value ?? const [];
  return {for (final e in list) e.id: e};
});

final programProvider =
    StreamProvider<Program?>((ref) => ref.watch(dbProvider).programStream());

final workoutsProvider = StreamProvider<List<Workout>>(
    (ref) => ref.watch(dbProvider).workoutsStream());

final setsProvider = StreamProvider.family<List<WorkoutSet>, String>(
    (ref, workoutId) => ref.watch(dbProvider).setsStream(workoutId));

/// Recent sessions + their sets, for charts and last-performance. Refreshes
/// when the workouts list changes (e.g. after finishing a session). Awaits the
/// workouts stream's first value so it runs once per change, not once per
/// loading state, and reuses the stream's data instead of re-querying.
final recentSessionsProvider = FutureProvider<List<SessionData>>((ref) async {
  final workouts = await ref.watch(workoutsProvider.future);
  return sessionsForWorkouts(ref.watch(dbProvider), workouts);
});

/// Equipment doc, fetched once (was a FutureBuilder re-issuing a get per tap).
/// Invalidate after saving (the my-equipment picker does).
final equipmentProvider = FutureProvider<Equipment>((ref) async {
  final snap = await ref.watch(dbProvider).equipmentDoc.get();
  final data = snap.data();
  return data == null ? const Equipment() : Equipment.fromMap(data);
});

/// Gym-library equipment the owner selected in Settings. Empty set = not
/// configured, which the library treats as "show everything".
final ownedGymEquipmentProvider = Provider<Set<String>>((ref) =>
    expandGymItems(ref.watch(equipmentProvider).value?.gymItems ?? const []));

/// Dated scale-weight entries, newest first.
final bodyweightProvider = StreamProvider<List<BodyweightEntry>>(
    (ref) => ref.watch(dbProvider).bodyweightStream());

/// All-time PRs by exercise id (users/{uid}/prs).
final prMapProvider = Provider<Map<String, PrRecord>>((ref) {
  final list = ref.watch(prsProvider).value ?? const <PrRecord>[];
  return {for (final r in list) r.exerciseId: r};
});

final prsProvider =
    StreamProvider<List<PrRecord>>((ref) => ref.watch(dbProvider).prsStream());

/// Saved coach reports, most recent week first.
final weeklyReportsProvider = StreamProvider<List<WeeklyReport>>(
    (ref) => ref.watch(dbProvider).weeklyReportsStream());

/// Document id / week key for the training week containing [date].
String weekKey(DateTime date) {
  final m = mondayOf(date);
  return '${m.year.toString().padLeft(4, '0')}-'
      '${m.month.toString().padLeft(2, '0')}-'
      '${m.day.toString().padLeft(2, '0')}';
}

/// Which program day is "today" — the one after the most recent finished
/// session in the rotation.
final todayDayProvider = Provider<ProgramDay?>((ref) {
  final program = ref.watch(programProvider).value;
  if (program == null) return null;
  final workouts = ref.watch(workoutsProvider).value ?? const [];
  // Most recent first, one rotation cycle deep — enough to tell repeated days
  // in the cycle apart (see Program.nextDayAfterHistory).
  final recent = <String>[];
  for (final w in workouts) {
    if (!w.isFinished) continue;
    recent.add(w.programDayId);
    if (recent.length >= program.rotation.length) break;
  }
  return program.nextDayAfterHistory(recent);
});
