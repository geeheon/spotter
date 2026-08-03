import 'package:cloud_firestore/cloud_firestore.dart';

import '../engine/metrics.dart';
import '../models/models.dart';

/// Thin typed wrapper over Firestore, scoped to one user. All data lives under
/// `users/{uid}/...` (brief §5).
class Db {
  final FirebaseFirestore fs;
  final String uid;
  Db(this.fs, this.uid);

  DocumentReference<Map<String, dynamic>> get _userDoc =>
      fs.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> get profileDoc =>
      _userDoc.collection('profile').doc('main');
  DocumentReference<Map<String, dynamic>> get equipmentDoc =>
      _userDoc.collection('equipment').doc('main');
  CollectionReference<Map<String, dynamic>> get exercises =>
      _userDoc.collection('exercises');
  CollectionReference<Map<String, dynamic>> get programs =>
      _userDoc.collection('programs');
  CollectionReference<Map<String, dynamic>> get workouts =>
      _userDoc.collection('workouts');
  CollectionReference<Map<String, dynamic>> setsOf(String workoutId) =>
      workouts.doc(workoutId).collection('sets');
  CollectionReference<Map<String, dynamic>> get bodyweightCol =>
      _userDoc.collection('bodyweight');
  CollectionReference<Map<String, dynamic>> get prs =>
      _userDoc.collection('prs');
  CollectionReference<Map<String, dynamic>> get weeklyReports =>
      _userDoc.collection('weekly_reports');

  // --- Streams ---------------------------------------------------------------
  Stream<Profile?> profileStream() => profileDoc
      .snapshots()
      .map((d) => d.exists ? Profile.fromMap(d.data()!) : null);

  Stream<List<Exercise>> exercisesStream() => exercises.snapshots().map(
      (q) => q.docs.map((d) => Exercise.fromMap(d.id, d.data())).toList());

  Stream<Program?> programStream() => programs
      .doc('main')
      .snapshots()
      .map((d) => d.exists ? Program.fromMap(d.id, d.data()!) : null);

  Stream<List<Workout>> workoutsStream({int limit = 60}) => workouts
      .orderBy('date', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => q.docs.map((d) => Workout.fromMap(d.id, d.data())).toList());

  Stream<List<WorkoutSet>> setsStream(String workoutId) =>
      setsOf(workoutId).orderBy('logged_at').snapshots().map((q) {
        final list =
            q.docs.map((d) => WorkoutSet.fromMap(d.id, d.data())).toList();
        list.sort((a, b) {
          final c = a.loggedAt.compareTo(b.loggedAt);
          return c != 0 ? c : a.setIndex.compareTo(b.setIndex);
        });
        return list;
      });

  Stream<List<BodyweightEntry>> bodyweightStream({int limit = 120}) =>
      bodyweightCol.orderBy('date', descending: true).limit(limit).snapshots().map(
          (q) => q.docs
              .map((d) => BodyweightEntry.fromMap(d.id, d.data()))
              .toList());

  Stream<List<PrRecord>> prsStream() => prs.snapshots().map(
      (q) => q.docs.map((d) => PrRecord.fromMap(d.id, d.data())).toList());

  /// Saved coach reports, most recent week first.
  Stream<List<WeeklyReport>> weeklyReportsStream({int limit = 20}) =>
      weeklyReports
          .orderBy('week_start', descending: true)
          .limit(limit)
          .snapshots()
          .map((q) =>
              q.docs.map((d) => WeeklyReport.fromMap(d.id, d.data())).toList());

  // --- Writes ----------------------------------------------------------------
  // Mutations deliberately do NOT await the server ack: cloud_firestore write
  // futures only complete on backend acknowledgment, so awaiting them hangs
  // the UI whenever the garage Wi-Fi drops. The local cache applies writes
  // immediately and syncs later.

  /// Creates the workout doc (offline-safe) and returns its id synchronously.
  String startWorkout(String programDayId) {
    final now = DateTime.now();
    final doc = workouts.doc();
    doc.set({
      'date': now,
      'program_day_id': programDayId,
      'started_at': now,
      'ended_at': null,
      'notes': null,
    });
    return doc.id;
  }

  void finishWorkout(String workoutId,
      {String? notes, SessionFeedback? feedback}) {
    workouts.doc(workoutId).update({
      'ended_at': DateTime.now(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (feedback != null && !feedback.isEmpty) 'feedback': feedback.toMap(),
    });
  }

  /// Deletes a workout AND its sets subcollection (Firestore never cascades).
  Future<void> deleteWorkout(String workoutId) async {
    final sets = await setsOf(workoutId).get();
    final batch = fs.batch();
    for (final d in sets.docs) {
      batch.delete(d.reference);
    }
    batch.delete(workouts.doc(workoutId));
    batch.commit();
  }

  /// Recomputes every PR record from the remaining finished workouts.
  /// Needed after deleting a session: PRs otherwise only ratchet upward, so
  /// a best set logged in the deleted workout would live on forever. This is
  /// a rare, user-initiated operation — reading every set is acceptable.
  Future<void> rebuildPrs() async {
    final wSnap = await workouts.get();
    final byExercise = <String, List<WorkoutSet>>{};
    for (final d in wSnap.docs) {
      final w = Workout.fromMap(d.id, d.data());
      if (!w.isFinished) continue;
      final sSnap = await setsOf(d.id).get();
      for (final sd in sSnap.docs) {
        final s = WorkoutSet.fromMap(sd.id, sd.data());
        byExercise.putIfAbsent(s.exerciseId, () => []).add(s);
      }
    }

    final existing = await prs.get();
    final batch = fs.batch();
    final kept = <String>{};
    byExercise.forEach((exId, sets) {
      var bestEst = 0.0, bestW = 0.0;
      var bestR = 0, bestReps = 0;
      DateTime? estDate, repsDate;
      for (final s in sets) {
        if (!s.countsFor1RM) continue; // ramp/drop work isn't a record
        final e = epley1RM(s.weightKg, s.reps);
        if (e > bestEst) {
          bestEst = e;
          bestW = s.weightKg;
          bestR = s.reps;
          estDate = s.loggedAt;
        }
        if (s.weightKg == 0 && s.reps > bestReps) {
          bestReps = s.reps;
          repsDate = s.loggedAt;
        }
      }
      // Nothing record-worthy (cardio, warm-up-only) → no doc; writing a
      // zeroed record would just litter the collection.
      if (bestEst <= 0 && bestReps <= 0) return;
      kept.add(exId);
      // Full overwrite, not merge — stale bests are exactly what we're here
      // to remove.
      batch.set(
          prs.doc(exId),
          PrRecord(
            exerciseId: exId,
            est1RM: bestEst,
            weightKg: bestW,
            reps: bestR,
            date: estDate,
            bestReps: bestReps,
            bestRepsDate: repsDate,
          ).toMap());
    });
    for (final d in existing.docs) {
      if (!kept.contains(d.id)) batch.delete(d.reference);
    }
    // Fire-and-forget like every other write: commit() only completes on
    // server ack, so awaiting it would hang the delete flow offline. The
    // local cache applies the batch instantly.
    batch.commit();
  }

  void setSkipped(String workoutId, List<String> skipped) {
    workouts.doc(workoutId).update({'skipped': skipped});
  }

  void setSwaps(String workoutId, Map<String, String> swaps) {
    workouts.doc(workoutId).update({'swaps': swaps});
  }

  void setSupersets(String workoutId, Map<String, String> supersets) {
    workouts.doc(workoutId).update({'supersets': supersets});
  }

  /// Persistent per-exercise note ("seat at 4"); null/empty clears it.
  void saveExerciseNote(String exerciseId, String? note) {
    final trimmed = note?.trim();
    exercises.doc(exerciseId).set(
        {'note': (trimmed == null || trimmed.isEmpty) ? null : trimmed},
        SetOptions(merge: true));
  }

  void saveBodyweight(BodyweightEntry e) {
    bodyweightCol.doc(e.id).set(e.toMap());
  }

  void deleteBodyweight(String id) {
    bodyweightCol.doc(id).delete();
  }

  void saveWeeklyReport(WeeklyReport r) {
    weeklyReports.doc(r.id).set(r.toMap());
  }

  void savePr(PrRecord r) {
    prs.doc(r.exerciseId).set(r.toMap(), SetOptions(merge: true));
  }

  Future<void> addSet(String workoutId, WorkoutSet s) =>
      setsOf(workoutId).doc(s.id).set(s.toMap());

  Future<void> updateSet(String workoutId, WorkoutSet s) =>
      setsOf(workoutId).doc(s.id).set(s.toMap());

  Future<void> deleteSet(String workoutId, String setId) =>
      setsOf(workoutId).doc(setId).delete();

  Future<void> saveProfile(Profile p) =>
      profileDoc.set(p.toMap(), SetOptions(merge: true));

  Future<void> saveProgram(Program p) => programs.doc('main').set(p.toMap());
}
