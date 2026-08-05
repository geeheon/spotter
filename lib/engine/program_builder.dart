/// Rule-based program construction — Layer A.
///
/// The brief's graceful-degradation rule says the app is a full logger and
/// rule-based coach with NO API key. Program generation was the one hole in
/// that: it lived only behind the LLM, so a keyless install was stuck with
/// whatever the seed shipped. This builds a balanced full-body program from
/// the exercises the lifter actually has, deterministically.
///
/// Deliberately free of `lib/models/` imports. `models.dart` re-exports
/// `engine/session_feedback.dart`, so importing models here would turn the
/// layer boundary into a cycle; the engine speaks in primitives (the same
/// choice `standards.dart` makes matching equipment as strings) and the
/// adapter in `lib/data/rule_based_program.dart` maps to `Program`.
library;

/// The movement patterns a balanced session covers.
enum MovementPattern {
  squat,
  hinge,
  horizontalPush,
  verticalPush,
  horizontalPull,
  verticalPull,
  chestIsolation,
  lateralRaise,
  elbowFlexion,
  elbowExtension,
  isolationLower,
  core,
  other,
}

/// What a slot is for, which is what decides sets and reps.
enum SlotRole { primaryCompound, secondaryCompound, isolation, core }

/// Mirrors `Goal` in models/enums.dart. Duplicated rather than imported to
/// keep the engine standalone; the adapter maps between them with an
/// exhaustive switch, so adding a goal breaks the build rather than silently
/// falling through.
enum TrainingGoal { strength, hypertrophy, both, fatLoss }

/// One exercise the lifter has available, reduced to what the builder needs.
class ProgramCandidate {
  final String id;
  final String name;
  final String primaryMuscle;

  /// Duration-based work is never programmed into a strength slot.
  final bool cardio;

  const ProgramCandidate({
    required this.id,
    required this.name,
    this.primaryMuscle = '',
    this.cardio = false,
  });
}

class PlannedSlot {
  final String exerciseId;
  final int sets;
  final int repLow;
  final int repHigh;

  const PlannedSlot({
    required this.exerciseId,
    required this.sets,
    required this.repLow,
    required this.repHigh,
  });
}

class PlannedDay {
  final String id;
  final String name;
  final String focus;
  final List<PlannedSlot> slots;

  const PlannedDay({
    required this.id,
    required this.name,
    this.focus = '',
    this.slots = const [],
  });
}

class PlannedProgram {
  final String name;
  final List<String> rotation;
  final List<PlannedDay> days;

  const PlannedProgram({
    required this.name,
    this.rotation = const [],
    this.days = const [],
  });
}

/// Buckets an exercise by movement pattern using its name first (the most
/// specific signal) and its primary muscle as the fallback.
///
/// Order matters more than it looks. "Leg Extension / Curl" contains "curl"
/// but is not a biceps movement, "Tricep Pulldown" contains "pulldown" but is
/// not a vertical pull, and "Dips" is muscled "Chest / Triceps" but is a
/// press. The specific names are therefore checked before the generic
/// keywords they collide with.
MovementPattern classifyMovement({
  required String name,
  String primaryMuscle = '',
}) {
  final n = name.toLowerCase();
  final m = primaryMuscle.toLowerCase();
  bool has(String s) => n.contains(s);
  bool muscle(String s) => m.contains(s);

  // --- Collision-prone names, resolved first ---------------------------------
  if (has('dip')) return MovementPattern.verticalPush;
  if (has('leg press') || has('hack squat')) return MovementPattern.squat;
  // "Leg Extension", "Leg Curl", "Leg Extension / Curl".
  if (has('leg extension') || has('leg curl') || has('leg ext')) {
    return MovementPattern.isolationLower;
  }
  if (has('calf')) return MovementPattern.isolationLower;

  // --- Core ------------------------------------------------------------------
  if (has('crunch') ||
      has('plank') ||
      has('knee raise') ||
      has('leg raise') ||
      has('roman chair') ||
      has('hyperextension') ||
      has('back extension') ||
      has('ab wheel') ||
      muscle('abs') ||
      muscle('core')) {
    return MovementPattern.core;
  }

  // --- Hinge / squat ---------------------------------------------------------
  if (has('deadlift') ||
      has('rdl') ||
      has('romanian') ||
      has('good morning') ||
      has('hip thrust') ||
      has('glute bridge') ||
      has('swing') ||
      muscle('posterior chain') ||
      muscle('hamstring')) {
    return MovementPattern.hinge;
  }
  if (has('squat') ||
      has('lunge') ||
      has('step-up') ||
      has('step up') ||
      muscle('quad')) {
    return MovementPattern.squat;
  }

  // --- Shoulders / arms isolation -------------------------------------------
  if (has('lateral raise') ||
      has('side raise') ||
      has('rear delt') ||
      has('face pull') ||
      muscle('side delt') ||
      muscle('rear delt')) {
    return MovementPattern.lateralRaise;
  }
  if (has('fly') || has('flye') || has('pec deck')) {
    return MovementPattern.chestIsolation;
  }
  if (has('tricep') ||
      has('pushdown') ||
      has('skull') ||
      has('overhead extension') ||
      muscle('tricep')) {
    return MovementPattern.elbowExtension;
  }
  if (has('curl') || muscle('bicep')) return MovementPattern.elbowFlexion;

  // --- Presses and pulls -----------------------------------------------------
  if (has('pull-up') ||
      has('pullup') ||
      has('chin') ||
      has('pulldown') ||
      has('lat ')) {
    return MovementPattern.verticalPull;
  }
  if (has('row') || muscle('back')) return MovementPattern.horizontalPull;
  if (has('overhead press') ||
      has('ohp') ||
      has('shoulder press') ||
      has('military')) {
    return MovementPattern.verticalPush;
  }
  if (has('bench') || has('press') || has('push-up') || muscle('chest')) {
    return MovementPattern.horizontalPush;
  }
  if (muscle('shoulder') || muscle('delt')) return MovementPattern.verticalPush;

  return MovementPattern.other;
}

/// Sets and reps for a slot, from its role and the lifter's goal.
///
/// Heavier and lower-rep as the goal moves toward strength; the primary
/// compound of each day always carries the most sets.
PlannedSlot prescribe({
  required String exerciseId,
  required SlotRole role,
  required TrainingGoal goal,
  MovementPattern? pattern,
}) {
  final (sets, low, high) = switch (role) {
    SlotRole.primaryCompound => switch (goal) {
        TrainingGoal.strength => (4, 4, 6),
        TrainingGoal.both => (4, 5, 6),
        TrainingGoal.hypertrophy => (4, 8, 10),
        TrainingGoal.fatLoss => (3, 10, 12),
      },
    SlotRole.secondaryCompound => switch (goal) {
        TrainingGoal.strength => (3, 6, 8),
        TrainingGoal.both => (3, 8, 10),
        TrainingGoal.hypertrophy => (3, 8, 12),
        TrainingGoal.fatLoss => (3, 12, 15),
      },
    SlotRole.isolation => switch (goal) {
        TrainingGoal.strength => (2, 8, 10),
        TrainingGoal.both => (3, 10, 12),
        TrainingGoal.hypertrophy => (3, 12, 15),
        TrainingGoal.fatLoss => (3, 15, 20),
      },
    SlotRole.core => switch (goal) {
        TrainingGoal.fatLoss => (3, 15, 20),
        _ => (2, 12, 15),
      },
  };
  // A heavy hinge costs far more to recover from than any other main lift, so
  // it carries one set fewer at the same intensity — the same call the seeded
  // program makes (deadlift 3 x 5-6 against squat and bench at 4).
  final adjusted = (pattern == MovementPattern.hinge &&
          role == SlotRole.primaryCompound &&
          sets > 3)
      ? sets - 1
      : sets;
  return PlannedSlot(
      exerciseId: exerciseId, sets: adjusted, repLow: low, repHigh: high);
}

SlotRole _roleFor(MovementPattern p) => switch (p) {
      MovementPattern.squat ||
      MovementPattern.hinge ||
      MovementPattern.horizontalPush ||
      MovementPattern.verticalPush ||
      MovementPattern.horizontalPull ||
      MovementPattern.verticalPull =>
        SlotRole.secondaryCompound,
      MovementPattern.core => SlotRole.core,
      _ => SlotRole.isolation,
    };

/// The shape of one training day: an ordered wish-list of patterns.
class _DayTemplate {
  final String id;
  final String name;
  final String focus;
  final List<MovementPattern> patterns;
  const _DayTemplate(this.id, this.name, this.focus, this.patterns);
}

/// Full-body templates for 2 and 3 days; upper/lower for 4. Each day leads
/// with its heaviest compound, which becomes the primary slot.
const _twoDay = <_DayTemplate>[
  _DayTemplate('A', 'Workout A', 'Squat emphasis', [
    MovementPattern.squat,
    MovementPattern.horizontalPush,
    MovementPattern.horizontalPull,
    MovementPattern.verticalPull,
    MovementPattern.elbowFlexion,
    MovementPattern.core,
  ]),
  _DayTemplate('B', 'Workout B', 'Hinge emphasis', [
    MovementPattern.hinge,
    MovementPattern.verticalPush,
    MovementPattern.verticalPull,
    MovementPattern.isolationLower,
    MovementPattern.lateralRaise,
    MovementPattern.core,
  ]),
];

const _threeDay = <_DayTemplate>[
  _DayTemplate('A', 'Workout A', 'Lower emphasis', [
    MovementPattern.squat,
    MovementPattern.horizontalPull,
    MovementPattern.isolationLower,
    MovementPattern.verticalPush,
    MovementPattern.elbowFlexion,
    MovementPattern.core,
  ]),
  _DayTemplate('B', 'Workout B', 'Upper emphasis', [
    MovementPattern.horizontalPush,
    MovementPattern.verticalPull,
    MovementPattern.horizontalPush,
    MovementPattern.chestIsolation,
    MovementPattern.elbowExtension,
    MovementPattern.elbowFlexion,
  ]),
  _DayTemplate('C', 'Workout C', 'Balanced', [
    MovementPattern.hinge,
    MovementPattern.verticalPull,
    MovementPattern.horizontalPull,
    MovementPattern.horizontalPush,
    MovementPattern.lateralRaise,
    MovementPattern.core,
  ]),
];

const _fourDay = <_DayTemplate>[
  _DayTemplate('A', 'Workout A', 'Lower', [
    MovementPattern.squat,
    MovementPattern.hinge,
    MovementPattern.isolationLower,
    MovementPattern.core,
  ]),
  _DayTemplate('B', 'Workout B', 'Upper push', [
    MovementPattern.horizontalPush,
    MovementPattern.verticalPush,
    MovementPattern.chestIsolation,
    MovementPattern.elbowExtension,
  ]),
  _DayTemplate('C', 'Workout C', 'Lower', [
    MovementPattern.hinge,
    MovementPattern.squat,
    MovementPattern.isolationLower,
    MovementPattern.core,
  ]),
  _DayTemplate('D', 'Workout D', 'Upper pull', [
    MovementPattern.verticalPull,
    MovementPattern.horizontalPull,
    MovementPattern.lateralRaise,
    MovementPattern.elbowFlexion,
  ]),
];

List<_DayTemplate> _templatesFor(int daysPerWeek) => switch (daysPerWeek) {
      <= 2 => _twoDay,
      3 => _threeDay,
      _ => _fourDay,
    };

/// Fewer than this and a day is not worth calling a session; the builder
/// backfills from whatever is left rather than shipping a two-slot day.
const _minSlotsPerDay = 3;

/// Builds a balanced program from [candidates].
///
/// Deterministic: same inputs always give the same program, which is what
/// makes it testable and what lets the preview screen show the real thing
/// before the lifter commits. Exercises are spread across days by usage count,
/// so a large library does not put the same lift in every session.
///
/// Returns a program with no days only when [candidates] has nothing
/// programmable.
PlannedProgram buildProgram({
  required List<ProgramCandidate> candidates,
  int daysPerWeek = 3,
  TrainingGoal goal = TrainingGoal.both,
  String name = 'Custom Program',
}) {
  final usable = candidates.where((c) => !c.cardio).toList();
  if (usable.isEmpty) return PlannedProgram(name: name, rotation: const []);

  final byPattern = <MovementPattern, List<ProgramCandidate>>{};
  for (final c in usable) {
    final p = classifyMovement(name: c.name, primaryMuscle: c.primaryMuscle);
    byPattern.putIfAbsent(p, () => []).add(c);
  }

  // How many days each exercise is already in — the tie-breaker that spreads
  // a big library out instead of reusing the first match every day.
  final uses = <String, int>{for (final c in usable) c.id: 0};

  final templates = _templatesFor(daysPerWeek);
  final days = <PlannedDay>[];

  for (final t in templates) {
    final chosen = <String>{};
    final slots = <PlannedSlot>[];
    var primaryTaken = false;

    for (final pattern in t.patterns) {
      final pool = byPattern[pattern];
      if (pool == null || pool.isEmpty) continue; // nothing for this pattern
      ProgramCandidate? pick;
      for (final c in pool) {
        if (chosen.contains(c.id)) continue; // never twice in one day
        if (pick == null || uses[c.id]! < uses[pick.id]!) pick = c;
      }
      if (pick == null) continue;

      var role = _roleFor(pattern);
      // The first compound of the day is the day's main lift.
      if (!primaryTaken && role == SlotRole.secondaryCompound) {
        role = SlotRole.primaryCompound;
        primaryTaken = true;
      }
      slots.add(prescribe(
          exerciseId: pick.id, role: role, goal: goal, pattern: pattern));
      chosen.add(pick.id);
      uses[pick.id] = uses[pick.id]! + 1;
    }

    // A thin library can leave a day too short to be worth doing — backfill
    // with the least-used exercises rather than ship a two-slot session.
    if (slots.length < _minSlotsPerDay) {
      final rest = usable.where((c) => !chosen.contains(c.id)).toList()
        ..sort((a, b) => uses[a.id]!.compareTo(uses[b.id]!));
      for (final c in rest) {
        if (slots.length >= _minSlotsPerDay) break;
        final pattern =
            classifyMovement(name: c.name, primaryMuscle: c.primaryMuscle);
        slots.add(prescribe(
            exerciseId: c.id,
            role: _roleFor(pattern),
            goal: goal,
            pattern: pattern));
        chosen.add(c.id);
        uses[c.id] = uses[c.id]! + 1;
      }
    }

    if (slots.isNotEmpty) {
      days.add(PlannedDay(
          id: t.id, name: t.name, focus: t.focus, slots: slots));
    }
  }

  return PlannedProgram(
    name: name,
    rotation: days.map((d) => d.id).toList(),
    days: days,
  );
}
