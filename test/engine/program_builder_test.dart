import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/program_builder.dart';

/// The seeded home-gym library, which is what the builder actually runs on.
const _library = <ProgramCandidate>[
  ProgramCandidate(id: 'squat', name: 'Squat', primaryMuscle: 'Quads'),
  ProgramCandidate(id: 'seated_row', name: 'Seated Row', primaryMuscle: 'Back'),
  ProgramCandidate(
      id: 'leg_ext_curl',
      name: 'Leg Extension / Curl',
      primaryMuscle: 'Quads / Hamstrings'),
  ProgramCandidate(
      id: 'dips', name: 'Dips', primaryMuscle: 'Chest / Triceps'),
  ProgramCandidate(
      id: 'iso_bicep_curl', name: 'Iso Bicep Curl', primaryMuscle: 'Biceps'),
  ProgramCandidate(
      id: 'roman_chair',
      name: 'Roman Chair',
      primaryMuscle: 'Core / Lower back'),
  ProgramCandidate(
      id: 'bench_flat', name: 'Bench Press (Flat)', primaryMuscle: 'Chest'),
  ProgramCandidate(
      id: 'lat_pulldown', name: 'Lat Pulldown', primaryMuscle: 'Back'),
  ProgramCandidate(
      id: 'incline_db_press',
      name: 'Incline DB Press',
      primaryMuscle: 'Upper chest'),
  ProgramCandidate(
      id: 'cable_fly_mid', name: 'Cable Fly (Mid)', primaryMuscle: 'Chest'),
  ProgramCandidate(
      id: 'tricep_pulldown', name: 'Tricep Pulldown', primaryMuscle: 'Triceps'),
  ProgramCandidate(
      id: 'deadlift', name: 'Deadlift', primaryMuscle: 'Posterior chain'),
  ProgramCandidate(id: 'pullups', name: 'Pull-ups', primaryMuscle: 'Back'),
  ProgramCandidate(id: 'db_row', name: 'DB Row', primaryMuscle: 'Back'),
  ProgramCandidate(
      id: 'decline_bench', name: 'Decline Bench', primaryMuscle: 'Lower chest'),
  ProgramCandidate(
      id: 'ab_tower_knee_raise',
      name: 'Knee Raise (Ab Tower)',
      primaryMuscle: 'Abs'),
  ProgramCandidate(
      id: 'db_lateral_raise',
      name: 'DB Lateral Raise',
      primaryMuscle: 'Side delts'),
];

MovementPattern _classify(ProgramCandidate c) =>
    classifyMovement(name: c.name, primaryMuscle: c.primaryMuscle);

void main() {
  group('classifyMovement', () {
    test('buckets the seeded library correctly', () {
      const expected = <String, MovementPattern>{
        'squat': MovementPattern.squat,
        'seated_row': MovementPattern.horizontalPull,
        'leg_ext_curl': MovementPattern.isolationLower,
        'dips': MovementPattern.verticalPush,
        'iso_bicep_curl': MovementPattern.elbowFlexion,
        'roman_chair': MovementPattern.core,
        'bench_flat': MovementPattern.horizontalPush,
        'lat_pulldown': MovementPattern.verticalPull,
        'incline_db_press': MovementPattern.horizontalPush,
        'cable_fly_mid': MovementPattern.chestIsolation,
        'tricep_pulldown': MovementPattern.elbowExtension,
        'deadlift': MovementPattern.hinge,
        'pullups': MovementPattern.verticalPull,
        'db_row': MovementPattern.horizontalPull,
        'decline_bench': MovementPattern.horizontalPush,
        'ab_tower_knee_raise': MovementPattern.core,
        'db_lateral_raise': MovementPattern.lateralRaise,
      };
      for (final c in _library) {
        expect(_classify(c), expected[c.id], reason: '${c.name} misclassified');
      }
    });

    // The three name collisions the ordering exists to resolve.
    test('"Leg Extension / Curl" is lower-body isolation, not a biceps curl',
        () {
      expect(
          classifyMovement(
              name: 'Leg Extension / Curl', primaryMuscle: 'Quads / Hamstrings'),
          MovementPattern.isolationLower);
    });

    test('"Tricep Pulldown" is elbow extension, not a vertical pull', () {
      expect(
          classifyMovement(name: 'Tricep Pulldown', primaryMuscle: 'Triceps'),
          MovementPattern.elbowExtension);
    });

    test('"Dips" is a press despite being muscled Chest / Triceps', () {
      expect(classifyMovement(name: 'Dips', primaryMuscle: 'Chest / Triceps'),
          MovementPattern.verticalPush);
    });

    test('unknown movements fall through to other', () {
      expect(classifyMovement(name: 'Sled Drag'), MovementPattern.other);
    });
  });

  group('prescribe', () {
    test('the primary compound carries more sets than isolation work', () {
      final primary = prescribe(
          exerciseId: 'x',
          role: SlotRole.primaryCompound,
          goal: TrainingGoal.both);
      final iso = prescribe(
          exerciseId: 'x', role: SlotRole.isolation, goal: TrainingGoal.both);
      expect(primary.sets, greaterThan(iso.sets));
      expect(primary.repHigh, lessThan(iso.repLow));
    });

    test('strength prescribes lower reps than hypertrophy', () {
      final s = prescribe(
          exerciseId: 'x',
          role: SlotRole.primaryCompound,
          goal: TrainingGoal.strength);
      final h = prescribe(
          exerciseId: 'x',
          role: SlotRole.primaryCompound,
          goal: TrainingGoal.hypertrophy);
      expect(s.repHigh, lessThan(h.repLow));
    });

    test('every rep range is ascending and positive', () {
      for (final role in SlotRole.values) {
        for (final goal in TrainingGoal.values) {
          final p = prescribe(exerciseId: 'x', role: role, goal: goal);
          expect(p.sets, greaterThan(0));
          expect(p.repLow, greaterThan(0));
          expect(p.repHigh, greaterThanOrEqualTo(p.repLow));
        }
      }
    });
  });

  group('buildProgram', () {
    test('three days produces an A/B/C rotation of full sessions', () {
      final p = buildProgram(candidates: _library, daysPerWeek: 3);
      expect(p.days.length, 3);
      expect(p.rotation, ['A', 'B', 'C']);
      for (final d in p.days) {
        expect(d.slots.length, greaterThanOrEqualTo(3));
      }
    });

    test('each day leads with a compound at primary volume', () {
      final p = buildProgram(candidates: _library, daysPerWeek: 3);
      expect(p.days[0].slots.first.exerciseId, 'squat');
      expect(p.days[2].slots.first.exerciseId, 'deadlift');
      expect(p.days[0].slots.first.sets, 4); // primaryCompound at goal 'both'
      expect(p.days[1].slots.first.sets, 4);
      // The hinge day is the deliberate exception — see below.
      expect(p.days[2].slots.first.sets, 3);
    });

    test('the primary hinge carries one set fewer than other main lifts', () {
      final squat = prescribe(
          exerciseId: 'squat',
          role: SlotRole.primaryCompound,
          goal: TrainingGoal.both,
          pattern: MovementPattern.squat);
      final deadlift = prescribe(
          exerciseId: 'deadlift',
          role: SlotRole.primaryCompound,
          goal: TrainingGoal.both,
          pattern: MovementPattern.hinge);
      expect(deadlift.sets, squat.sets - 1);
      // Same intensity, only the volume differs.
      expect(deadlift.repLow, squat.repLow);
      expect(deadlift.repHigh, squat.repHigh);
      // Never below three working sets, and only when it leads the day.
      final secondary = prescribe(
          exerciseId: 'deadlift',
          role: SlotRole.secondaryCompound,
          goal: TrainingGoal.both,
          pattern: MovementPattern.hinge);
      expect(secondary.sets, 3);
      final fatLoss = prescribe(
          exerciseId: 'deadlift',
          role: SlotRole.primaryCompound,
          goal: TrainingGoal.fatLoss,
          pattern: MovementPattern.hinge);
      expect(fatLoss.sets, 3);
    });

    test('no exercise appears twice within one day', () {
      final p = buildProgram(candidates: _library, daysPerWeek: 3);
      for (final d in p.days) {
        final ids = d.slots.map((s) => s.exerciseId).toList();
        expect(ids.toSet().length, ids.length, reason: 'duplicate in ${d.id}');
      }
    });

    test('spreads the library instead of reusing the same lifts every day', () {
      final p = buildProgram(candidates: _library, daysPerWeek: 3);
      final used = <String>{};
      for (final d in p.days) {
        used.addAll(d.slots.map((s) => s.exerciseId));
      }
      // Both rows, both vertical pulls and both core lifts should get work.
      expect(used, containsAll(['seated_row', 'db_row']));
      expect(used, containsAll(['lat_pulldown', 'pullups']));
      expect(used, containsAll(['roman_chair', 'ab_tower_knee_raise']));
    });

    test('only programs exercises that exist in the library', () {
      final p = buildProgram(candidates: _library, daysPerWeek: 3);
      final known = _library.map((c) => c.id).toSet();
      for (final d in p.days) {
        for (final s in d.slots) {
          expect(known, contains(s.exerciseId));
        }
      }
    });

    test('goal drives the prescription', () {
      final strength = buildProgram(
          candidates: _library, daysPerWeek: 3, goal: TrainingGoal.strength);
      final hypertrophy = buildProgram(
          candidates: _library, daysPerWeek: 3, goal: TrainingGoal.hypertrophy);
      expect(strength.days.first.slots.first.repHigh,
          lessThan(hypertrophy.days.first.slots.first.repLow));
    });

    test('day count follows daysPerWeek', () {
      expect(buildProgram(candidates: _library, daysPerWeek: 2).days.length, 2);
      expect(buildProgram(candidates: _library, daysPerWeek: 4).days.length, 4);
      // Out-of-range values clamp to the nearest template rather than crash.
      expect(buildProgram(candidates: _library, daysPerWeek: 1).days.length, 2);
      expect(buildProgram(candidates: _library, daysPerWeek: 7).days.length, 4);
    });

    test('is deterministic', () {
      final a = buildProgram(candidates: _library, daysPerWeek: 3);
      final b = buildProgram(candidates: _library, daysPerWeek: 3);
      String flatten(PlannedProgram p) => p.days
          .map((d) =>
              '${d.id}:${d.slots.map((s) => "${s.exerciseId}/${s.sets}x${s.repLow}-${s.repHigh}").join(",")}')
          .join('|');
      expect(flatten(a), flatten(b));
    });

    test('an empty library yields no days rather than an empty shell', () {
      final p = buildProgram(candidates: const []);
      expect(p.days, isEmpty);
      expect(p.rotation, isEmpty);
    });

    test('cardio is never programmed into a strength slot', () {
      const cardioOnly = [
        ProgramCandidate(
            id: 'treadmill', name: 'Treadmill', primaryMuscle: '', cardio: true),
      ];
      expect(buildProgram(candidates: cardioOnly).days, isEmpty);
    });

    test('a thin library still produces sessions worth doing', () {
      const thin = [
        ProgramCandidate(id: 'squat', name: 'Squat', primaryMuscle: 'Quads'),
        ProgramCandidate(
            id: 'pushup', name: 'Push-up', primaryMuscle: 'Chest'),
        ProgramCandidate(id: 'row', name: 'DB Row', primaryMuscle: 'Back'),
      ];
      final p = buildProgram(candidates: thin, daysPerWeek: 3);
      expect(p.days, isNotEmpty);
      for (final d in p.days) {
        expect(d.slots.length, greaterThanOrEqualTo(3));
      }
    });
  });
}
