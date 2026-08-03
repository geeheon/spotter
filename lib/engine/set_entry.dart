import '../models/enums.dart';

/// The engine's minimal view of a logged set. The app maps its richer
/// `WorkoutSet` model onto this so the engine stays decoupled and trivially
/// testable.
class SetEntry {
  final int reps;
  final double weightKg;
  final double? rpe;
  final SetType type;
  final DateTime? startedAt;
  final DateTime? loggedAt;

  const SetEntry({
    required this.reps,
    required this.weightKg,
    this.rpe,
    this.type = SetType.normal,
    this.startedAt,
    this.loggedAt,
  });

  bool get isWarmup => type == SetType.warmup;
}
