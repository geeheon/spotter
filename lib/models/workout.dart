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

  const Workout({
    required this.id,
    required this.date,
    required this.programDayId,
    this.startedAt,
    this.endedAt,
    this.notes,
    this.skipped = const [],
    this.swaps = const {},
  });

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
      );

  Map<String, dynamic> toMap() => {
        'date': date,
        'program_day_id': programDayId,
        'started_at': startedAt,
        'ended_at': endedAt,
        'notes': notes,
        'skipped': skipped,
        'swaps': swaps,
      };

  Workout copyWith({
    DateTime? endedAt,
    String? notes,
    List<String>? skipped,
    Map<String, String>? swaps,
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
      );
}
