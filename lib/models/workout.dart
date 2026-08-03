import '../engine/session_feedback.dart';
import 'converters.dart';

class Workout {
  final String id;
  final DateTime date;
  final String programDayId;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final String? notes;

  /// Program exercise ids deliberately skipped this session, so a slot the
  /// lifter couldn't train doesn't leave the workout looking unfinished.
  final List<String> skipped;

  /// Per-session substitutions, original exercise id -> the one actually
  /// trained (bench tied up, shoulder complaining, etc.).
  final Map<String, String> swaps;

  /// Session-scoped superset pairs, program slot id -> partner slot id
  /// (stored one-way; resolve with [supersetPartner]).
  final Map<String, String> supersets;

  /// Quick post-session check-in (soreness / joints / difficulty), used to
  /// advise next session's volume. Null until the lifter answers at finish.
  final SessionFeedback? feedback;

  const Workout({
    required this.id,
    required this.date,
    required this.programDayId,
    this.startedAt,
    this.endedAt,
    this.notes,
    this.skipped = const [],
    this.swaps = const {},
    this.supersets = const {},
    this.feedback,
  });

  /// The slot [exerciseId] is supersetted with this session, if any.
  String? supersetPartner(String exerciseId) {
    if (supersets[exerciseId] != null) return supersets[exerciseId];
    for (final e in supersets.entries) {
      if (e.value == exerciseId) return e.key;
    }
    return null;
  }

  bool get isFinished => endedAt != null;

  /// The exercise actually trained for program slot [exerciseId].
  String effectiveExerciseId(String exerciseId) =>
      swaps[exerciseId] ?? exerciseId;

  factory Workout.fromMap(String id, Map<String, dynamic> m) => Workout(
        id: id,
        date: asDateTime(m['date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        programDayId: m['program_day_id'] as String? ?? '',
        startedAt: asDateTime(m['started_at']),
        endedAt: asDateTime(m['ended_at']),
        notes: m['notes'] as String?,
        skipped: (m['skipped'] as List?)?.map((e) => '$e').toList() ?? const [],
        swaps: (m['swaps'] as Map?)
                ?.map((k, v) => MapEntry('$k', '$v')) ??
            const {},
        supersets: (m['supersets'] as Map?)
                ?.map((k, v) => MapEntry('$k', '$v')) ??
            const {},
        feedback: m['feedback'] is Map
            ? SessionFeedback.fromMap(
                Map<String, dynamic>.from(m['feedback'] as Map))
            : null,
      );

  Map<String, dynamic> toMap() => {
        'date': date,
        'program_day_id': programDayId,
        'started_at': startedAt,
        'ended_at': endedAt,
        'notes': notes,
        'skipped': skipped,
        'swaps': swaps,
        if (supersets.isNotEmpty) 'supersets': supersets,
        if (feedback != null && !feedback!.isEmpty)
          'feedback': feedback!.toMap(),
      };

  Workout copyWith({
    DateTime? endedAt,
    String? notes,
    List<String>? skipped,
    Map<String, String>? swaps,
    Map<String, String>? supersets,
    SessionFeedback? feedback,
  }) =>
      Workout(
        id: id,
        date: date,
        programDayId: programDayId,
        startedAt: startedAt,
        endedAt: endedAt ?? this.endedAt,
        notes: notes ?? this.notes,
        skipped: skipped ?? this.skipped,
        swaps: swaps ?? this.swaps,
        supersets: supersets ?? this.supersets,
        feedback: feedback ?? this.feedback,
      );
}
