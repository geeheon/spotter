/// Strength standards: where an estimated 1RM sits against population
/// benchmarks for the big barbell lifts, expressed as bodyweight ratios.
/// Pure Layer A — a static table, no I/O, no LLM.
///
/// Thresholds are ballpark strength-standards numbers (strengthlevel-style
/// community data): the ratio of est-1RM to bodyweight at which each level
/// starts. They are motivation, not measurement.
library;

enum StandardLift { squat, bench, deadlift, overheadPress, row }

String standardLiftLabel(StandardLift l) => switch (l) {
      StandardLift.squat => 'Squat',
      StandardLift.bench => 'Bench press',
      StandardLift.deadlift => 'Deadlift',
      StandardLift.overheadPress => 'Overhead press',
      StandardLift.row => 'Barbell row',
    };

enum StrengthLevel { untrained, beginner, novice, intermediate, advanced, elite }

String strengthLevelLabel(StrengthLevel l) => switch (l) {
      StrengthLevel.untrained => 'Untrained',
      StrengthLevel.beginner => 'Beginner',
      StrengthLevel.novice => 'Novice',
      StrengthLevel.intermediate => 'Intermediate',
      StrengthLevel.advanced => 'Advanced',
      StrengthLevel.elite => 'Elite',
    };

/// Bodyweight-ratio thresholds where beginner/novice/intermediate/advanced/
/// elite begin, per lift.
const _maleThresholds = <StandardLift, List<double>>{
  StandardLift.squat: [0.75, 1.25, 1.5, 2.0, 2.5],
  StandardLift.bench: [0.5, 0.75, 1.0, 1.5, 2.0],
  StandardLift.deadlift: [1.0, 1.5, 2.0, 2.5, 3.0],
  StandardLift.overheadPress: [0.35, 0.55, 0.8, 1.05, 1.3],
  StandardLift.row: [0.5, 0.75, 1.0, 1.5, 1.75],
};

const _femaleThresholds = <StandardLift, List<double>>{
  StandardLift.squat: [0.5, 0.75, 1.25, 1.5, 2.0],
  StandardLift.bench: [0.25, 0.5, 0.75, 1.0, 1.5],
  StandardLift.deadlift: [0.5, 1.0, 1.25, 1.75, 2.5],
  StandardLift.overheadPress: [0.2, 0.35, 0.5, 0.75, 1.0],
  StandardLift.row: [0.25, 0.4, 0.65, 0.9, 1.2],
};

class StrengthStanding {
  final StandardLift lift;
  final StrengthLevel level;

  /// est-1RM / bodyweight.
  final double ratio;

  /// Next level up, or null at elite.
  final StrengthLevel? nextLevel;

  /// est-1RM (kg) where [nextLevel] starts, or null at elite.
  final double? nextTargetKg;

  /// 0..1 progress from the current level's floor to the next level's floor.
  /// 1.0 at elite.
  final double progress;

  const StrengthStanding({
    required this.lift,
    required this.level,
    required this.ratio,
    this.nextLevel,
    this.nextTargetKg,
    required this.progress,
  });
}

/// Grades [est1RM] on [lift] for a lifter of [bodyweightKg]. [sex] is
/// 'female' or 'male'; anything else (unset) uses male thresholds, which are
/// the stricter grading.
StrengthStanding? strengthStanding({
  required StandardLift lift,
  required double est1RM,
  required double bodyweightKg,
  required String sex,
}) {
  if (est1RM <= 0 || bodyweightKg <= 0) return null;
  final table =
      (sex == 'female' ? _femaleThresholds : _maleThresholds)[lift]!;
  final ratio = est1RM / bodyweightKg;

  var levelIdx = 0; // 0 = untrained
  for (var i = 0; i < table.length; i++) {
    if (ratio >= table[i]) levelIdx = i + 1;
  }
  final level = StrengthLevel.values[levelIdx];

  if (level == StrengthLevel.elite) {
    return StrengthStanding(
        lift: lift, level: level, ratio: ratio, progress: 1.0);
  }
  final floor = levelIdx == 0 ? 0.0 : table[levelIdx - 1];
  final ceiling = table[levelIdx];
  return StrengthStanding(
    lift: lift,
    level: level,
    ratio: ratio,
    nextLevel: StrengthLevel.values[levelIdx + 1],
    nextTargetKg: ceiling * bodyweightKg,
    progress: ((ratio - floor) / (ceiling - floor)).clamp(0.0, 1.0),
  );
}

/// Which standard lift an exercise name refers to, or null when it isn't one
/// of the graded barbell movements. Deliberately conservative: variations that
/// change the loading profile (front squat, incline bench, sumo…) don't grade
/// against the standard tables.
StandardLift? standardLiftForName(String name) {
  final n = name.toLowerCase();
  bool has(String w) => n.contains(w);
  // Exclusions before matches: "Bulgarian split squat" is not a squat.
  if (has('squat') &&
      !has('front') &&
      !has('split') &&
      !has('goblet') &&
      !has('hack') &&
      !has('pistol') &&
      !has('smith')) {
    return StandardLift.squat;
  }
  if (has('bench') &&
      has('press') &&
      !has('incline') &&
      !has('decline') &&
      !has('close') &&
      !has('dumbbell') &&
      !has('smith')) {
    return StandardLift.bench;
  }
  if (has('deadlift') &&
      !has('romanian') &&
      !has('stiff') &&
      !has('sumo') &&
      !has('smith') &&
      !has('trap bar') &&
      !has('hex bar')) {
    return StandardLift.deadlift;
  }
  if ((has('overhead press') || has('military press') || n == 'ohp') &&
      !has('dumbbell') &&
      !has('seated')) {
    return StandardLift.overheadPress;
  }
  if (has('row') &&
      (has('barbell') || has('bent over') || has('bent-over')) &&
      !has('dumbbell') &&
      !has('smith')) {
    return StandardLift.row;
  }
  return null;
}
