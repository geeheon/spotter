import 'converters.dart';
import 'enums.dart';

class Profile {
  final String name;
  final String sex;
  final int? heightCm;
  final double? weightKg;
  final Goal goal;
  final int daysPerWeek;
  final String units;
  final DateTime? createdAt;

  /// Speak coaching cues aloud between sets (Android TTS).
  final bool speakCues;

  /// Write finished workouts to Health Connect (off until enabled in
  /// Settings, where the permission is requested).
  final bool syncHealth;

  const Profile({
    required this.name,
    this.sex = '',
    this.heightCm,
    this.weightKg,
    this.goal = Goal.both,
    this.daysPerWeek = 3,
    this.units = 'kg',
    this.createdAt,
    this.speakCues = true,
    this.syncHealth = false,
  });

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        name: m['name'] as String? ?? '',
        sex: m['sex'] as String? ?? '',
        heightCm: asIntOrNull(m['height_cm']),
        weightKg: asDoubleOrNull(m['weight_kg']),
        goal: goalFromName(m['goal'] as String?),
        daysPerWeek: asInt(m['days_per_week'], 3),
        units: m['units'] as String? ?? 'kg',
        createdAt: asDateTime(m['created_at']),
        speakCues: m['speak_cues'] as bool? ?? true,
        syncHealth: m['sync_health'] as bool? ?? false,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'sex': sex,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'goal': goal.name,
        'days_per_week': daysPerWeek,
        'units': units,
        'created_at': createdAt,
        'speak_cues': speakCues,
        'sync_health': syncHealth,
      };

  Profile copyWith({
    String? name,
    String? sex,
    int? heightCm,
    double? weightKg,
    Goal? goal,
    int? daysPerWeek,
    String? units,
    DateTime? createdAt,
    bool? speakCues,
    bool? syncHealth,
  }) =>
      Profile(
        name: name ?? this.name,
        sex: sex ?? this.sex,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        goal: goal ?? this.goal,
        daysPerWeek: daysPerWeek ?? this.daysPerWeek,
        units: units ?? this.units,
        createdAt: createdAt ?? this.createdAt,
        speakCues: speakCues ?? this.speakCues,
        syncHealth: syncHealth ?? this.syncHealth,
      );
}
