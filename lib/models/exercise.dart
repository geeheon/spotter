import 'enums.dart';

class Exercise {
  final String id;
  final String name;
  final String primaryMuscle;
  final String? equipmentRef;
  final int repRangeLow;
  final int repRangeHigh;
  final double incrementKg;
  final LoadType loadType;
  final bool bodyweight;

  /// Duration-based movement (treadmill, bike…) — logged in minutes, not
  /// reps × kg, and excluded from progression/1RM.
  final bool cardio;

  /// Persistent note that carries forward between sessions ("seat at 4",
  /// "thumbless grip") — shown every time the exercise comes up.
  final String? note;

  const Exercise({
    required this.id,
    required this.name,
    this.primaryMuscle = '',
    this.equipmentRef,
    required this.repRangeLow,
    required this.repRangeHigh,
    this.incrementKg = 2.5,
    this.loadType = LoadType.machine,
    this.bodyweight = false,
    this.cardio = false,
    this.note,
  });

  factory Exercise.fromMap(String id, Map<String, dynamic> m) => Exercise(
        id: id,
        name: m['name'] as String? ?? '',
        primaryMuscle: m['primary_muscle'] as String? ?? '',
        equipmentRef: m['equipment_ref'] as String?,
        repRangeLow: (m['rep_range_low'] as num?)?.toInt() ?? 5,
        repRangeHigh: (m['rep_range_high'] as num?)?.toInt() ?? 8,
        incrementKg: (m['increment_kg'] as num?)?.toDouble() ?? 2.5,
        loadType: loadTypeFromName(m['load_type'] as String?),
        bodyweight: m['bodyweight'] as bool? ?? false,
        cardio: m['cardio'] as bool? ?? false,
        note: m['note'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'primary_muscle': primaryMuscle,
        'equipment_ref': equipmentRef,
        'rep_range_low': repRangeLow,
        'rep_range_high': repRangeHigh,
        'increment_kg': incrementKg,
        'load_type': loadType.name,
        'bodyweight': bodyweight,
        'cardio': cardio,
        if (note != null) 'note': note,
      };
}
