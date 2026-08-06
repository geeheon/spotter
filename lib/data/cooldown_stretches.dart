import '../engine/cooldown.dart';
import 'exercise_library.dart';

/// Links each [StretchRegion] to one bundled fit-library stretch (category
/// "Stretching", real video demo). Hand-picked to prefer moves that need no
/// equipment; the two band entries (triceps, shoulders had none band-free)
/// still demonstrate a position that works bare-handed.

const cooldownHoldSeconds = 30;

/// Read-the-video-and-get-into-position time before a stretch's first hold.
/// Landing in a live 30 s countdown while still working out what the stretch
/// even is cost the first third of every hold.
const cooldownSetupSeconds = 10;

/// Shorter gap before the second side: the position is already understood,
/// it's just the other ankle — a full setup here reads as padding.
const cooldownSwitchSeconds = 5;

/// Stretches that only work one limb at a time — the hold has to run twice,
/// once per side, or half the body gets nothing. Hand-checked against the
/// bundled steps ("switch legs", "perform the exercise on the opposite
/// side"); the asset test keeps this list honest.
const cooldownPerSideFitIds = <int>{
  479, // Overhead triceps stretch
  887, // Seated side bend stretch
  475, // Low lunge with one arm raised
  480, // Quadriceps stretch
  886, // Seated single-leg hamstring stretch
  477, // Lying gluteal stretch
  882, // Calves stretch against the wall
};

const cooldownStretchFitIds = <StretchRegion, int>{
  StretchRegion.chest: 691, // Chest muscles stretch (arms behind back)
  StretchRegion.back: 474, // Child's pose stretch
  StretchRegion.shoulders: 890, // Seated shoulder flexor stretch
  StretchRegion.traps: 866, // Trapezoid muscle stretch
  StretchRegion.triceps: 479, // Overhead triceps stretch
  StretchRegion.forearms: 881, // Wrist flexors stretch
  StretchRegion.core: 694, // Abs and lumbar area muscle stretch
  StretchRegion.obliques: 887, // Seated side bend stretch
  StretchRegion.lowerBack: 695, // Spine extensor muscles stretch
  StretchRegion.hipFlexors: 475, // Low lunge with one arm raised
  StretchRegion.quads: 480, // Quadriceps stretch
  StretchRegion.hamstrings: 886, // Seated single-leg hamstring stretch
  StretchRegion.glutes: 477, // Lying gluteal stretch (figure four)
  StretchRegion.adductors: 473, // Butterfly stretch
  StretchRegion.calves: 882, // Calves stretch against the wall
};

const _regionLabels = <StretchRegion, String>{
  StretchRegion.chest: 'Chest',
  StretchRegion.back: 'Back',
  StretchRegion.shoulders: 'Shoulders',
  StretchRegion.traps: 'Traps & neck',
  StretchRegion.triceps: 'Triceps',
  StretchRegion.forearms: 'Forearms',
  StretchRegion.core: 'Abs',
  StretchRegion.obliques: 'Obliques',
  StretchRegion.lowerBack: 'Lower back',
  StretchRegion.hipFlexors: 'Hip flexors',
  StretchRegion.quads: 'Quads',
  StretchRegion.hamstrings: 'Hamstrings',
  StretchRegion.glutes: 'Glutes',
  StretchRegion.adductors: 'Inner thigh',
  StretchRegion.calves: 'Calves',
};

String stretchRegionLabel(StretchRegion r) => _regionLabels[r] ?? r.name;

/// One planned cool-down hold: the region it's for plus the library entry
/// carrying the video, muscles and steps.
class CooldownStretch {
  final StretchRegion region;
  final LibraryExercise exercise;
  const CooldownStretch({required this.region, required this.exercise});

  String get regionLabel => stretchRegionLabel(region);

  /// One limb at a time — the flow runs [cooldownHoldSeconds] per side.
  bool get perSide => cooldownPerSideFitIds.contains(exercise.id);

  /// Holds to run: 2 for a per-side stretch, 1 otherwise.
  int get holds => perSide ? 2 : 1;
}

/// Wall-clock length of a plan in seconds — every hold, both sides where the
/// stretch needs them, plus the countdown that precedes each (a full setup
/// for the first, the shorter switch for the second). What the summary card's
/// estimate is built on.
int cooldownPlanSeconds(List<CooldownStretch> plan) => plan.fold(
    0,
    (sum, s) =>
        sum +
        cooldownSetupSeconds +
        cooldownHoldSeconds +
        (s.perSide ? cooldownSwitchSeconds + cooldownHoldSeconds : 0));

/// Resolves engine-picked regions to their stretch entries. Regions whose id
/// is somehow missing from the bundle are dropped rather than crashing —
/// the asset test guards against that ever actually happening.
List<CooldownStretch> cooldownStretchesFor(
    List<StretchRegion> regions, ExerciseLibrary lib) {
  final out = <CooldownStretch>[];
  for (final r in regions) {
    final id = cooldownStretchFitIds[r];
    final ex = id == null ? null : lib.fitById(id);
    if (ex != null) out.add(CooldownStretch(region: r, exercise: ex));
  }
  return out;
}
