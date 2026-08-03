import 'converters.dart';
import 'enums.dart';

/// One logged working set. Rest time is DERIVED from consecutive
/// [loggedAt]/[startedAt] timestamps, never stored.
class WorkoutSet {
  final String id;
  final String exerciseId;
  final int setIndex;
  final int reps;
  final double weightKg;
  final double? rpe;

  /// Warm-up / drop / failure marker (additive `type` field; missing = normal).
  final SetType type;

  /// Optional note on this specific set ("grip slipped", "paused reps").
  final String? note;

  /// Cardio only: time under way in seconds. Rep/weight fields stay 0 so the
  /// strength engine (volume, 1RM, progression) ignores these sets.
  final int? durationSec;
  final DateTime? startedAt;
  final DateTime loggedAt;

  const WorkoutSet({
    required this.id,
    required this.exerciseId,
    required this.setIndex,
    required this.reps,
    required this.weightKg,
    this.rpe,
    this.type = SetType.normal,
    this.note,
    this.durationSec,
    this.startedAt,
    required this.loggedAt,
  });

  bool get isWarmup => type == SetType.warmup;

  /// Mirrors [SetEntry.countsFor1RM]: drop sets are volume-only and must not
  /// feed est-1RM or PR records.
  bool get countsFor1RM => type == SetType.normal || type == SetType.failure;

  factory WorkoutSet.fromMap(String id, Map<String, dynamic> m) => WorkoutSet(
        id: id,
        exerciseId: m['exercise_id'] as String? ?? '',
        setIndex: (m['set_index'] as num?)?.toInt() ?? 0,
        reps: (m['reps'] as num?)?.toInt() ?? 0,
        weightKg: (m['weight_kg'] as num?)?.toDouble() ?? 0,
        rpe: (m['rpe'] as num?)?.toDouble(),
        type: setTypeFromName(m['type'] as String?),
        note: m['note'] as String?,
        durationSec: (m['duration_sec'] as num?)?.toInt(),
        startedAt: asDateTime(m['started_at']),
        loggedAt:
            asDateTime(m['logged_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      );

  Map<String, dynamic> toMap() => {
        'exercise_id': exerciseId,
        'set_index': setIndex,
        'reps': reps,
        'weight_kg': weightKg,
        'rpe': rpe,
        if (type != SetType.normal) 'type': type.name,
        if (note != null) 'note': note,
        'duration_sec': durationSec,
        'started_at': startedAt,
        'logged_at': loggedAt,
      };
}
