/// A single exercise slot within a program day (e.g. "Squat 4 x 5-6").
class ProgramSlot {
  final String exerciseId;
  final int sets;
  final int repLow;
  final int repHigh;

  const ProgramSlot({
    required this.exerciseId,
    required this.sets,
    required this.repLow,
    required this.repHigh,
  });

  factory ProgramSlot.fromMap(Map<String, dynamic> m) => ProgramSlot(
        exerciseId: m['exercise_id'] as String? ?? '',
        sets: (m['sets'] as num?)?.toInt() ?? 3,
        repLow: (m['rep_low'] as num?)?.toInt() ?? 8,
        repHigh: (m['rep_high'] as num?)?.toInt() ?? 12,
      );

  Map<String, dynamic> toMap() => {
        'exercise_id': exerciseId,
        'sets': sets,
        'rep_low': repLow,
        'rep_high': repHigh,
      };
}

class ProgramDay {
  final String id; // 'A', 'B', 'C'
  final String name; // 'Workout A'
  final String focus; // 'Lower emphasis'
  final List<ProgramSlot> slots;

  const ProgramDay({
    required this.id,
    required this.name,
    this.focus = '',
    this.slots = const [],
  });

  factory ProgramDay.fromMap(Map<String, dynamic> m) => ProgramDay(
        id: m['id'] as String? ?? '',
        name: m['name'] as String? ?? '',
        focus: m['focus'] as String? ?? '',
        slots: ((m['slots'] as List?) ?? [])
            .map((e) => ProgramSlot.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'focus': focus,
        'slots': slots.map((e) => e.toMap()).toList(),
      };
}

class Program {
  final String id;
  final String name;
  final List<String> rotation; // e.g. ['A','B','A','C']
  final List<ProgramDay> days;

  const Program({
    required this.id,
    required this.name,
    this.rotation = const [],
    this.days = const [],
  });

  factory Program.fromMap(String id, Map<String, dynamic> m) => Program(
        id: id,
        name: m['name'] as String? ?? '',
        rotation: ((m['rotation'] as List?) ?? []).map((e) => e.toString()).toList(),
        days: ((m['days'] as List?) ?? [])
            .map((e) => ProgramDay.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'rotation': rotation,
        'days': days.map((e) => e.toMap()).toList(),
      };

  ProgramDay? dayById(String dayId) {
    for (final d in days) {
      if (d.id == dayId) return d;
    }
    return null;
  }

  /// The program day that follows [previousDayId] in the rotation, or the
  /// first day if there is no history.
  ProgramDay? nextDayAfter(String? previousDayId) {
    if (days.isEmpty) return null;
    if (rotation.isEmpty) return days.first;
    if (previousDayId == null) return dayById(rotation.first) ?? days.first;
    final idx = rotation.indexOf(previousDayId);
    final nextId = rotation[(idx + 1) % rotation.length];
    return dayById(nextId) ?? days.first;
  }
}
