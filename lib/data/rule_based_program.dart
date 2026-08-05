import '../engine/program_builder.dart';
import '../models/models.dart';

/// Adapter between the Layer A program builder and the app's `Program` model.
///
/// The builder is deliberately model-free (see `engine/program_builder.dart`),
/// so the mapping lives here rather than inverting the layer dependency.
TrainingGoal trainingGoalFor(Goal g) => switch (g) {
      Goal.strength => TrainingGoal.strength,
      Goal.hypertrophy => TrainingGoal.hypertrophy,
      Goal.both => TrainingGoal.both,
      Goal.fatLoss => TrainingGoal.fatLoss,
    };

/// Builds a program from the lifter's own exercise library and profile, with
/// no API key and no network. Saved under the same `programs/main` doc the
/// LLM path writes to, so everything downstream is unchanged.
Program buildRuleBasedProgram({
  required List<Exercise> library,
  Profile? profile,
  String id = 'main',
  String name = 'Custom Program',
}) {
  final plan = buildProgram(
    candidates: library
        .map((e) => ProgramCandidate(
              id: e.id,
              name: e.name,
              primaryMuscle: e.primaryMuscle,
              cardio: e.cardio,
            ))
        .toList(),
    daysPerWeek: profile?.daysPerWeek ?? 3,
    goal: trainingGoalFor(profile?.goal ?? Goal.both),
    name: name,
  );

  return Program(
    id: id,
    name: plan.name,
    rotation: plan.rotation,
    days: plan.days
        .map((d) => ProgramDay(
              id: d.id,
              name: d.name,
              focus: d.focus,
              slots: d.slots
                  .map((s) => ProgramSlot(
                        exerciseId: s.exerciseId,
                        sets: s.sets,
                        repLow: s.repLow,
                        repHigh: s.repHigh,
                      ))
                  .toList(),
            ))
        .toList(),
  );
}
