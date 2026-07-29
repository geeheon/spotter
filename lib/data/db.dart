import 'package:cloud_firestore/cloud_firestore.dart';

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

  void finishWorkout(String workoutId, {String? notes}) {
    workouts.doc(workoutId).update({
      'ended_at': DateTime.now(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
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

  void setSkipped(String workoutId, List<String> skipped) {
    workouts.doc(workoutId).update({'skipped': skipped});
  }

  void setSwaps(String workoutId, Map<String, String> swaps) {
    workouts.doc(workoutId).update({'swaps': swaps});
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
