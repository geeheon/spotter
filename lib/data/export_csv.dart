import '../models/models.dart';
import 'history.dart';

/// Builds the full workout-history CSV — one row per logged set, oldest
/// session first. Pure Dart so it's trivially testable; sharing the file is
/// the platform layer's job.
///
/// Columns follow the Strong/Hevy convention loosely so the file imports
/// cleanly into spreadsheets: date, day, exercise, set number, type, reps,
/// weight, RPE, duration (cardio), workout notes.
///
/// `weight_kg` stays exactly what was logged — the load you added, which is
/// what you'd read back to reproduce the set. `load_kg` and `volume_kg` carry
/// what the app actually counts, via the same [setVolumeKg] every screen uses:
/// dumbbell pairs doubled, bodyweight movements credited with [bodyweightKg],
/// assisted machines credited with bodyweight MINUS the assistance, warm-ups
/// and cardio at zero. Without those two columns a bodyweight lift exports as
/// `0` and the spreadsheet can't reach the tonnage the app reports.
String workoutHistoryCsv(
    List<SessionData> sessions, Map<String, Exercise> exMap,
    {Program? program, double? bodyweightKg}) {
  final b = StringBuffer()
    ..writeln('date,workout,exercise,set,type,reps,weight_kg,load_kg,'
        'volume_kg,rpe,duration_min,workout_notes');
  // sessions arrive newest-first; export reads better oldest-first.
  for (final s in sessions.reversed) {
    if (s.sets.isEmpty) continue;
    final w = s.workout;
    final date = '${w.date.year.toString().padLeft(4, '0')}-'
        '${w.date.month.toString().padLeft(2, '0')}-'
        '${w.date.day.toString().padLeft(2, '0')}';
    final dayName =
        program?.dayById(w.programDayId)?.name ?? w.programDayId;
    // Set numbers restart per exercise (the Strong/Hevy convention) — a
    // running per-workout counter would label the second exercise's first
    // set "4" and interleave numbers across a superset.
    final setNo = <String, int>{};
    for (final st in s.sets) {
      final n = (setNo[st.exerciseId] ?? 0) + 1;
      setNo[st.exerciseId] = n;
      final volume = setVolumeKg(st, exMap[st.exerciseId], bodyweightKg);
      // Per-rep load is the volume back-calculated, so the two columns can
      // never disagree with each other or with the app.
      final load = st.reps > 0 ? volume / st.reps : 0.0;
      b.writeln([
        date,
        _csv(dayName),
        _csv(exMap[st.exerciseId]?.name ?? st.exerciseId),
        '$n',
        st.type.name,
        '${st.reps}',
        _num(st.weightKg),
        _num(load),
        _num(volume),
        st.rpe == null ? '' : _num(st.rpe!),
        st.durationSec == null ? '' : '${(st.durationSec! / 60).round()}',
        _csv(w.notes ?? ''),
      ].join(','));
    }
  }
  return b.toString();
}

/// RFC-4180 escaping: quote when the value contains a comma, quote or
/// newline; double any embedded quotes.
String _csv(String v) {
  if (v.contains(',') || v.contains('"') || v.contains('\n') || v.contains('\r')) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

String _num(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toString();
