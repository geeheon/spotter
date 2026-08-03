/// Post-workout cool-down planner. Static stretching goes AFTER training
/// (pre-workout it acutely costs force output); what it buys long-term is
/// range of motion, and the driver is consistency — so the app suggests a
/// short stretch list matched to what the session actually trained.
///
/// Muscle input is the free-text `Exercise.primaryMuscle` label, which mixes
/// gym shorthand ("Quads", "Side delts", "Posterior chain") with anatomical
/// names from library-added exercises ("Latissimus Dorsi", "Biceps Femoris"),
/// so matching is keyword-based and deliberately forgiving.
library;

/// Body regions the bundled stretch catalog can cover, one stretch each.
enum StretchRegion {
  chest,
  back,
  shoulders,
  traps,
  triceps,
  forearms,
  core,
  obliques,
  lowerBack,
  hipFlexors,
  quads,
  hamstrings,
  glutes,
  adductors,
  calves,
}

/// Keyword → regions, checked in order; every matching rule contributes.
/// Ordering and lookarounds resolve the ambiguous names: "lower back" must
/// not also count as plain "back", "Biceps Femoris" is a hamstring rather
/// than an arm, "Side delts"/"lateral" must not hit the `lat` rule.
final _rules = <(RegExp, List<StretchRegion>)>[
  // "lumborum" catches Quadratus Lumborum, which would otherwise substring-
  // match the quad rule below.
  (
    RegExp(r'lower back|erector|spinae|lumbar|lumborum'),
    [StretchRegion.lowerBack]
  ),
  (
    RegExp(r'posterior chain'),
    [StretchRegion.hamstrings, StretchRegion.glutes, StretchRegion.lowerBack]
  ),
  (
    RegExp(r'biceps femoris|hamstring|semitendinosus|semimembranosus'),
    [StretchRegion.hamstrings]
  ),
  (RegExp(r'quad(?!ratus)|vastus|rectus femoris'), [StretchRegion.quads]),
  (RegExp(r'glute|piriformis'), [StretchRegion.glutes]),
  (RegExp(r'\bcalf\b|calves|gastrocnemius|soleus'), [StretchRegion.calves]),
  (RegExp(r'adductor|inner thigh|gracilis'), [StretchRegion.adductors]),
  (RegExp(r'hip flexor|iliopsoas|psoas'), [StretchRegion.hipFlexors]),
  (RegExp(r'chest|pector|\bpecs?\b'), [StretchRegion.chest]),
  (
    RegExp(r'\blats?\b|latissimus|dorsi|upper back|rhomboid|teres'),
    [StretchRegion.back]
  ),
  (RegExp(r'(?<!lower )\bback\b'), [StretchRegion.back]),
  (RegExp(r'\btraps?\b|trapezius|neck'), [StretchRegion.traps]),
  (RegExp(r'delt|shoulder'), [StretchRegion.shoulders]),
  (RegExp(r'tricep'), [StretchRegion.triceps]),
  // Biceps brachii stretches in shoulder extension with the arm straight —
  // the same position as the arms-behind-back chest stretch, so it shares
  // that region. (Biceps femoris was consumed above.)
  (RegExp(r'\bbiceps?\b(?! femoris)'), [StretchRegion.chest]),
  (
    RegExp(r'forearm|wrist|flexor group|extensor group|grip'),
    [StretchRegion.forearms]
  ),
  (RegExp(r'\babs?\b|abdomin|core'), [StretchRegion.core]),
  (RegExp(r'oblique'), [StretchRegion.obliques]),
];

/// Regions a primary-muscle label maps to; empty when nothing matches
/// (cardio, unknown text) — the cool-down simply has nothing to say then.
List<StretchRegion> regionsForMuscle(String primaryMuscle) {
  final text = primaryMuscle.toLowerCase();
  final out = <StretchRegion>{};
  for (final (re, regions) in _rules) {
    if (re.hasMatch(text)) out.addAll(regions);
  }
  return out.toList();
}

/// Regions worth stretching after a session, most-trained first.
///
/// [setsPerMuscle] is hard sets keyed by primary-muscle label (the same shape
/// as the weekly muscle tally). A label that maps to several regions credits
/// each in full. Ties break on enum order so the result is deterministic.
List<StretchRegion> cooldownRegions(Map<String, int> setsPerMuscle,
    {int max = 5}) {
  final weight = <StretchRegion, int>{};
  for (final e in setsPerMuscle.entries) {
    if (e.value <= 0) continue;
    for (final r in regionsForMuscle(e.key)) {
      weight[r] = (weight[r] ?? 0) + e.value;
    }
  }
  final out = weight.keys.toList()
    ..sort((a, b) {
      final d = weight[b]! - weight[a]!;
      return d != 0 ? d : a.index - b.index;
    });
  return out.take(max).toList();
}
