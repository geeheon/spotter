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

  /// The next program day given [recent] — finished program-day ids, most
  /// recent FIRST.
  ///
  /// The last day alone is not enough to place you in the rotation: a day may
  /// repeat within one cycle (['A','B','A','C']). Matching only the last id
  /// always landed on its first occurrence, so after the second A the next day
  /// came out B and Workout C was never reachable. Walking the history
  /// backwards against the rotation disambiguates the repeats.
  ProgramDay? nextDayAfterHistory(List<String> recent) {
    if (days.isEmpty) return null;
    if (rotation.isEmpty) return days.first;
    if (recent.isEmpty) return dayById(rotation.first) ?? days.first;

    final n = rotation.length;
    var bestIdx = -1;
    var bestScore = 0;
    for (var i = 0; i < n; i++) {
      if (rotation[i] != recent.first) continue;
      // How far back does history still agree with the rotation from i? One
      // full cycle of lookback is all that can distinguish the candidates.
      var score = 0;
      while (score < recent.length &&
          score < n &&
          rotation[(i - score) % n] == recent[score]) {
        score++;
      }
      if (score > bestScore) {
        bestScore = score;
        bestIdx = i;
      }
    }
    // Last day is not in the rotation at all (ad-hoc or edited program) —
    // restart the cycle rather than guess.
    if (bestIdx < 0) return dayById(rotation.first) ?? days.first;

    final nextId = rotation[(bestIdx + 1) % n];
    return dayById(nextId) ?? days.first;
  }
}
