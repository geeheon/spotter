import '../models/models.dart';
import 'history.dart';

/// Builds the full workout-history CSV — one row per logged set, oldest
/// session first. Pure Dart so it's trivially testable; sharing the file is
/// the platform layer's job.
///
/// Columns follow the Strong/Hevy convention loosely so the file imports
/// cleanly into spreadsheets: date, day, exercise, set number, type, reps,
/// weight, RPE, duration (cardio), workout notes.
String workoutHistoryCsv(
    List<SessionData> sessions, Map<String, Exercise> exMap,
    {Program? program}) {
  final b = StringBuffer()
    ..writeln('date,workout,exercise,set,type,reps,weight_kg,rpe,'
        'duration_min,workout_notes');
  // sessions arrive newest-first; export reads better oldest-first.
  for (final s in sessions.reversed) {
    if (s.sets.isEmpty) continue;
    final w = s.workout;
    final date = '${w.date.year.toString().padLeft(4, '0')}-'
        '${w.date.month.toString().padLeft(2, '0')}-'
        '${w.date.day.toString().padLeft(2, '0')}';
    final dayName =
        program?.dayById(w.programDayId)?.name ?? w.programDayId;
    var setNo = 0;
    for (final st in s.sets) {
      setNo++;
      b.writeln([
        date,
        _csv(dayName),
        _csv(exMap[st.exerciseId]?.name ?? st.exerciseId),
        '$setNo',
        st.type.name,
        '${st.reps}',
        _num(st.weightKg),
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
  if (v.contains(',') || v.contains('"') || v.contains('\n')) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

String _num(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toString();
