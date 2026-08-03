import 'exercise_library.dart';

/// Hand-written how-to guides for the seeded gym lifts, keyed by exercise id.
///
/// The bundled library (assets/library/) is home/bodyweight-focused, so its
/// text doesn't fit barbell and cable work — these are written for the lifts
/// as actually performed. Muscle keys must match the overlay image names in
/// assets/library/muscle-maps/ (abs, adductors, back, biceps, calves, chest,
/// forearms, glutes, hamstrings, lower-back, neck, quadriceps, shoulders,
/// traps, triceps). [animation] points at a library Lottie file only when the
/// movement genuinely matches the figure; [gymId] links the exact gym-library
/// entry whose anatomical figure illustrates the lift.
class ExerciseGuide {
  final List<String> primary; // muscle-map keys, dark highlight
  final List<String> secondary; // muscle-map keys, light highlight
  final List<String> steps; // how to perform, in order
  final List<String> formTips;
  final List<LibraryMistake> mistakes;
  final String breathing;
  final String? animation; // full asset path
  final int? gymId; // gym-library exercise id for the figure image

  const ExerciseGuide({
    required this.primary,
    this.secondary = const [],
    required this.steps,
    this.formTips = const [],
    this.mistakes = const [],
    this.breathing = '',
    this.animation,
    this.gymId,
  });

  String? get gymImage =>
      gymId == null ? null : 'assets/gymlib/images/$gymId.png';

  /// Same layer stack the library uses: grey body base, then one overlay per
  /// muscle, so the info sheet renders both sources identically.
  List<String> get muscleMapLayers => [
        'assets/library/muscle-maps/body.png',
        for (final m in primary)
          'assets/library/muscle-maps/$m-primary.png',
        for (final m in secondary)
          'assets/library/muscle-maps/$m-secondary.png',
      ];
}

const exerciseGuides = <String, ExerciseGuide>{
  'squat': ExerciseGuide(
    gymId: 10436,
    primary: ['quadriceps', 'glutes'],
    secondary: ['hamstrings', 'lower-back', 'abs'],
    steps: [
      'Bar on the upper traps, hands just outside the shoulders, feet about shoulder width with toes slightly out.',
      'Brace your core, then sit down and back between your hips, knees tracking over the toes.',
      'Descend until the hip crease is at or just below knee level.',
      'Drive up through mid-foot, keeping the chest up and the bar over mid-foot the whole way.',
    ],
    formTips: [
      'Big breath and brace before every rep, not during it.',
      'Knees out — they should track over the toes, never cave inward.',
      'Keep the whole foot planted; the weight stays over mid-foot.',
      'Same depth every rep — a consistent depth makes progression honest.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Knees caving in',
          detail:
              'Valgus collapse under load stresses the knee ligaments. Push the knees out over the toes, and drop the weight if you can\'t hold that.'),
      LibraryMistake(
          title: 'Rising hips-first',
          detail:
              'If the hips shoot up out of the hole the bar tips you forward and the back takes over. Chest and hips rise together.'),
      LibraryMistake(
          title: 'Cutting depth as weight goes up',
          detail:
              'Half squats at a heavier load are a fake PR. If depth is slipping, the weight is too heavy — hold or deload.'),
    ],
    breathing:
        'Inhale and brace at the top, hold through the descent and the drive, exhale at lockout.',
  ),
  'seated_row': ExerciseGuide(
    gymId: 10389,
    primary: ['back'],
    secondary: ['biceps', 'shoulders', 'forearms'],
    steps: [
      'Sit tall, feet braced, knees soft, and grab the handle with arms long.',
      'Pull the handle to your stomach, driving the elbows back and squeezing the shoulder blades together.',
      'Pause a beat at the stomach, then let the arms straighten fully under control.',
    ],
    formTips: [
      'Chest stays tall — the torso moves only a few degrees, it\'s not a rocking chair.',
      'Lead with the elbows, not the hands.',
      'Full stretch at the front: let the blades protract before the next pull.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Rocking the torso',
          detail:
              'Swinging back turns the row into a lower-back exercise and cheats the lats. Keep the torso near vertical and let the arms do the travel.'),
      LibraryMistake(
          title: 'Shrugging into the pull',
          detail:
              'Shoulders creeping toward the ears puts the traps in charge. Pull the blades down and back instead.'),
    ],
    breathing: 'Exhale as you pull to the stomach, inhale on the return.',
  ),
  'leg_ext_curl': ExerciseGuide(
    gymId: 10240,
    primary: ['quadriceps', 'hamstrings'],
    steps: [
      'Extensions: sit with the pad on the shins, knees lined up with the machine\'s pivot; straighten the legs fully and squeeze the quads at the top.',
      'Curls: with the pad behind the ankles, bend the knees and pull the heels toward you as far as the machine allows.',
      'Lower back under control both ways — the slow return is half the exercise.',
    ],
    formTips: [
      'Set the seat so the knee joint lines up with the machine pivot.',
      'Pause and squeeze for a second at the top of each rep.',
      'Hips stay glued to the seat — no lifting to cheat the last reps.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Kicking with momentum',
          detail:
              'Flinging the weight up and letting it drop skips the tension that makes this exercise work. Two seconds up, squeeze, two-plus seconds down.'),
      LibraryMistake(
          title: 'Partial range',
          detail:
              'Stopping short of full extension (or a full curl) leaves the hardest, most productive part of the rep on the table.'),
    ],
    breathing: 'Exhale as you extend or curl, inhale on the way back.',
  ),
  'dips': ExerciseGuide(
    gymId: 10174,
    primary: ['chest', 'triceps'],
    secondary: ['shoulders'],
    steps: [
      'Support yourself on the bars with elbows locked, then lean the torso slightly forward.',
      'Bend the elbows and lower until the shoulders dip just below the elbows.',
      'Press back up to a full lockout without swinging.',
    ],
    formTips: [
      'More forward lean = more chest; upright = more triceps.',
      'Keep the elbows tracking back, not flaring straight out.',
      'Shoulders down away from the ears at the top — don\'t hang on slack shoulders.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Diving too deep',
          detail:
              'Sinking far past shoulder level under load strains the front of the shoulder. Shoulders just below elbows is deep enough.'),
      LibraryMistake(
          title: 'Half lockouts',
          detail:
              'Stopping short at the top shortchanges the triceps. Finish every rep with straight arms.'),
      LibraryMistake(
          title: 'Swinging the legs',
          detail:
              'Kipping robs tension and makes reps inconsistent. Cross the ankles and keep the body quiet.'),
    ],
    breathing: 'Inhale on the way down, exhale as you press up.',
  ),
  'iso_bicep_curl': ExerciseGuide(
    gymId: 10031,
    primary: ['biceps'],
    secondary: ['forearms'],
    steps: [
      'Set the seat so the upper arms rest fully on the pad with armpits snug against its top edge.',
      'Curl the handles up until the forearms are just short of vertical and squeeze.',
      'Lower slowly all the way to a full stretch.',
    ],
    formTips: [
      'The pad exists to stop cheating — keep the upper arms welded to it.',
      'Control the negative; three seconds down builds more than a fast extra rep.',
      'Full stretch at the bottom, but don\'t bounce out of it.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Lifting the elbows off the pad',
          detail:
              'Letting the elbows rise turns the curl into a front raise and unloads the biceps right at the top.'),
      LibraryMistake(
          title: 'Dropping the negative',
          detail:
              'Letting the stack yank the arms down wastes the strongest half of the rep and risks the elbow at full stretch.'),
    ],
    breathing: 'Exhale as you curl up, inhale on the way down.',
  ),
  'roman_chair': ExerciseGuide(
    gymId: 10015,
    primary: ['lower-back'],
    secondary: ['glutes', 'hamstrings'],
    steps: [
      'Set the pad at the hip crease so the hips can hinge freely, ankles locked under the rollers.',
      'Hinge down slowly until the torso is roughly vertical, back staying long.',
      'Squeeze the glutes and raise the torso until the body forms one straight line.',
    ],
    formTips: [
      'Stop at a straight line — this is an extension back to neutral, not a back-bend.',
      'Drive the movement with the glutes, not by yanking with the lower back.',
      'Slow tempo; add a pause at the top as the reps get easy.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Hyperextending at the top',
          detail:
              'Arching past a straight body line jams the lumbar spine. Finish flat — head, back and heels in one line.'),
      LibraryMistake(
          title: 'Rounding and bouncing',
          detail:
              'Collapsing at the bottom and rebounding uses spinal flex instead of muscle. Descend under control and keep the spine long.'),
    ],
    breathing: 'Inhale on the way down, exhale as you rise.',
    animation: 'assets/library/animations/183-hyperextension.json',
  ),
  'bench_flat': ExerciseGuide(
    gymId: 10079,
    primary: ['chest'],
    secondary: ['triceps', 'shoulders'],
    steps: [
      'Lie with eyes under the bar, pin the shoulder blades back and down, slight arch, feet planted.',
      'Unrack and hold the bar over the shoulders with wrists stacked.',
      'Lower to the mid-chest with elbows about 45° from the torso.',
      'Press up and slightly back toward the face, keeping the blades pinned.',
    ],
    formTips: [
      'Shoulder blades stay pinched the entire set — including the unrack.',
      'Touch the same spot on the chest every rep.',
      'Push the floor away with your legs; leg drive stabilises without lifting the hips.',
      'No bounce — touch, then press.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Flaring the elbows to 90°',
          detail:
              'Elbows straight out from the shoulders grind the shoulder joint. Keep them at roughly 45° so the upper arm makes an arrow, not a T.'),
      LibraryMistake(
          title: 'Losing the shoulder pinch',
          detail:
              'If the blades slip loose the shoulders roll forward and take the load. Re-set between reps if you have to.'),
      LibraryMistake(
          title: 'Hips leaving the bench',
          detail:
              'Bridging shortens the range and turns it into a fake decline press. Glutes stay in contact.'),
    ],
    breathing:
        'Inhale and brace at the top, hold through the descent, exhale as you press through the sticking point.',
  ),
  'lat_pulldown': ExerciseGuide(
    gymId: 10305,
    primary: ['back'],
    secondary: ['biceps', 'forearms'],
    steps: [
      'Grip the bar a bit wider than shoulders, thighs locked under the pads.',
      'Pull the bar to the collarbone by driving the elbows down and back.',
      'Squeeze at the bottom, then let the bar rise to a full stretch under control.',
    ],
    formTips: [
      'Think "elbows to hips", not "hands to chest".',
      'Slight lean back is fine; rowing backward for momentum is not.',
      'Full hang at the top of every rep — let the lats stretch.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Pulling behind the neck',
          detail:
              'Behind-the-neck pulldowns force the shoulder into a cranky position for no extra lat work. Pull to the front, to the collarbone.'),
      LibraryMistake(
          title: 'Leaning back and heaving',
          detail:
              'Turning the pulldown into a lying row lets bodyweight do the work. If you must swing, the stack is too heavy.'),
    ],
    breathing: 'Exhale as you pull down, inhale on the way up.',
  ),
  'incline_db_press': ExerciseGuide(
    gymId: 10095,
    primary: ['chest'],
    secondary: ['shoulders', 'triceps'],
    steps: [
      'Set the bench to roughly 30°, kick the dumbbells up and lie back with them over the shoulders.',
      'Lower with elbows about 45° from the body until you feel a full chest stretch.',
      'Press up and slightly in, finishing with the dumbbells over the upper chest.',
    ],
    formTips: [
      'Wrists stacked over elbows the whole rep.',
      'Lower to a genuine stretch — dumbbells exist for the range a bar can\'t give.',
      'Don\'t clang the bells at the top; stop just short of touching.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Bench set too steep',
          detail:
              'Past ~45° the front delts take over from the upper chest. Keep it around 30°.'),
      LibraryMistake(
          title: 'Uneven pressing',
          detail:
              'One arm drifting or lagging means the load is above control. Both bells travel together or the weight comes down.'),
    ],
    breathing: 'Inhale on the descent, exhale as you press.',
  ),
  'cable_fly_mid': ExerciseGuide(
    gymId: 10072,
    primary: ['chest'],
    secondary: ['shoulders'],
    steps: [
      'Set both pulleys at chest height, take a handle in each hand and step forward into a staggered stance.',
      'With a soft bend in the elbows, sweep the hands together in a wide hug until they meet at the midline.',
      'Squeeze the chest for a beat, then open back up under control to a comfortable stretch.',
    ],
    formTips: [
      'Fix the elbow angle at the start and never change it — a fly, not a press.',
      'Squeeze an extra second at the midline; peak contraction is the point of cables.',
      'Small step forward, shoulders down, chest proud.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Turning it into a press',
          detail:
              'Bending and straightening the elbows recruits the triceps and drops chest tension. If the elbow angle changes, the weight is too heavy.'),
      LibraryMistake(
          title: 'Overstretching at the back',
          detail:
              'Letting the hands drift far behind the shoulder line strains the shoulder capsule under load. Stop at a comfortable stretch.'),
    ],
    breathing: 'Exhale as the hands come together, inhale as they open.',
  ),
  'tricep_pulldown': ExerciseGuide(
    gymId: 10335,
    primary: ['triceps'],
    steps: [
      'Stand tall at the high pulley, elbows pinned to your sides, forearms holding the attachment at chest height.',
      'Press down to a full lockout, keeping the upper arms motionless.',
      'Let the attachment rise until the forearms pass parallel, then repeat.',
    ],
    formTips: [
      'Elbows are the hinge — they stay glued to your ribs.',
      'Lock out fully and squeeze; the last few degrees are the triceps\' job.',
      'Stand tall — a slight forward lean is fine if it doesn\'t become a crunch.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Elbows drifting forward',
          detail:
              'When the elbows rise on the return, the lats and shoulders start helping. Pin them and shorten the range if needed.'),
      LibraryMistake(
          title: 'Leaning body weight onto the cable',
          detail:
              'Hunching over the stack presses it down with your torso, not your triceps. If you need to lean hard, drop a plate.'),
    ],
    breathing: 'Exhale as you press down, inhale on the return.',
  ),
  'deadlift': ExerciseGuide(
    gymId: 10147,
    primary: ['lower-back', 'glutes', 'hamstrings'],
    secondary: ['back', 'traps', 'forearms', 'quadriceps'],
    steps: [
      'Bar over mid-foot, feet hip width. Hinge down and grip just outside the legs.',
      'Pull the slack out: chest up, lats tight, spine long, hips between knee and shoulder height.',
      'Push the floor away and stand up, bar dragging up the legs.',
      'Lock out by squeezing the glutes — then return the bar down the same path.',
    ],
    formTips: [
      'The bar starts and stays over mid-foot; if it drifts forward, everything gets harder.',
      'Take the slack out of the bar before it leaves the floor — you should hear the click.',
      'Lock out with the glutes, not by leaning back.',
      'Reset your brace every rep; don\'t rush rep-to-rep off a soft spine.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Rounding the lower back',
          detail:
              'A flexed lumbar spine under a heavy pull is the classic injury. Keep the spine long; if it rounds on video, the weight is too heavy.'),
      LibraryMistake(
          title: 'Hips shooting up first',
          detail:
              'When the hips rise before the bar moves, it becomes a stiff-leg pull the back must finish. Hips and shoulders rise together.'),
      LibraryMistake(
          title: 'Jerking the bar off the floor',
          detail:
              'Snatching at a slack bar shock-loads the spine. Tension first, then push.'),
    ],
    breathing:
        'Big inhale and brace before the pull, hold through the rep, exhale at the top or after setting the bar down.',
  ),
  'pullups': ExerciseGuide(
    gymId: 10329,
    primary: ['back'],
    secondary: ['biceps', 'forearms', 'shoulders'],
    steps: [
      'Hang from the bar, hands just outside the shoulders, arms fully straight.',
      'Pull the shoulder blades down first, then drive the elbows toward your hips until the chin clears the bar.',
      'Lower all the way back to a dead hang under control.',
    ],
    formTips: [
      'Every rep starts from a dead hang — straight arms, engaged shoulders.',
      'Chin over the bar without a neck reach; the chest leads, not the face.',
      'Hollow body: ribs down, glutes on, legs quiet.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Half reps at the bottom',
          detail:
              'Never straightening the arms keeps the tension easy and the count dishonest. Dead hang between reps.'),
      LibraryMistake(
          title: 'Kipping and swinging',
          detail:
              'Momentum robs the lats of the work. If strict reps run out, run out — or use the assisted setting.'),
    ],
    breathing: 'Exhale as you pull up, inhale on the way down.',
  ),
  'db_row': ExerciseGuide(
    gymId: 10395,
    primary: ['back'],
    secondary: ['biceps', 'shoulders', 'forearms'],
    steps: [
      'Knee and hand on the bench, other foot planted, back flat and parallel to the floor.',
      'Let the dumbbell hang at full stretch, then pull it up to your hip, elbow skimming the ribs.',
      'Squeeze the blade at the top and lower to a full stretch.',
    ],
    formTips: [
      'Pull to the hip, not the shoulder — high pulls become shrugs.',
      'The torso stays square; the rib cage doesn\'t rotate open.',
      'Full stretch at the bottom of every rep, letting the blade slide forward.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Twisting the torso',
          detail:
              'Rotating open to heave the bell up uses momentum instead of the lat. The chest stays parallel to the floor.'),
      LibraryMistake(
          title: 'Rowing to the armpit',
          detail:
              'Pulling high with a flared elbow turns it into a rear-delt row. Elbow tracks close to the body, dumbbell to the hip.'),
    ],
    breathing: 'Exhale as you row up, inhale on the way down.',
    animation: 'assets/library/animations/516-bent-over-dumbbell-rows-left.json',
  ),
  'decline_bench': ExerciseGuide(
    gymId: 10087,
    primary: ['chest'],
    secondary: ['triceps'],
    steps: [
      'Hook the legs into the decline bench and lie back, shoulder blades pinned.',
      'Unrack and lower the bar to the lower chest with elbows about 45° from the torso.',
      'Press up until the arms are locked out over the shoulders.',
    ],
    formTips: [
      'Same rules as flat bench: blades pinned, wrists stacked, controlled touch.',
      'The bar path is shorter here — resist the urge to bounce the extra weight.',
      'Have the rack hooks set right; failing on a decline is awkward, so stop a rep early.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Bouncing off the chest',
          detail:
              'The decline\'s short range invites a rebound. Touch under control — the chest presses the bar, not the ribcage.'),
      LibraryMistake(
          title: 'Grinding to failure without a spotter',
          detail:
              'Head-down and pinned is the worst place to fail a lift. Leave a rep in the tank on this one.'),
    ],
    breathing: 'Inhale on the descent, exhale as you press.',
  ),
  'ab_tower_knee_raise': ExerciseGuide(
    gymId: 10119,
    primary: ['abs'],
    secondary: ['forearms'],
    steps: [
      'Forearms on the pads, back flat against the backrest, legs hanging straight.',
      'Curl the hips up as you raise the knees toward the chest — the pelvis tilts, not just the thighs.',
      'Lower the legs slowly back to a dead hang.',
    ],
    formTips: [
      'The rep is a curl, not a lift: think "roll the pelvis up", not "raise the knees".',
      'Slow negatives — most of the ab work is on the way down.',
      'Shoulders down, no shrugging into the pads.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Swinging the legs',
          detail:
              'Pendulum reps come from momentum, not abs. Pause at the bottom until the body is still, then curl.'),
      LibraryMistake(
          title: 'Lifting only the thighs',
          detail:
              'Raising the knees without tilting the pelvis is all hip flexor. Curl the hips up off the backrest at the top of each rep.'),
    ],
    breathing: 'Exhale as the knees come up, inhale on the way down.',
  ),
  'db_lateral_raise': ExerciseGuide(
    gymId: 10233,
    primary: ['shoulders'],
    steps: [
      'Stand tall with a dumbbell at each side, slight bend in the elbows.',
      'Raise the arms out to the sides, leading with the elbows, until they reach shoulder height.',
      'Pause briefly, then lower under control back to the sides.',
    ],
    formTips: [
      'Lead with the elbows; hands stay just below elbow height, like pouring a jug.',
      'Stop at shoulder height — higher just shifts load to the traps.',
      'Light weight, strict reps: this lift rewards control, not tonnage.',
    ],
    mistakes: [
      LibraryMistake(
          title: 'Swinging with the hips',
          detail:
              'A little body-english on the last rep becomes the whole set at heavier weight. If you\'re bouncing to start each rep, go lighter.'),
      LibraryMistake(
          title: 'Shrugging into the raise',
          detail:
              'Traps taking over means the delts give up the load. Keep the shoulders pressed down as the arms rise.'),
    ],
    breathing: 'Exhale as you raise, inhale as you lower.',
    animation: 'assets/library/animations/372-dumbbell-side-lateral-raise.json',
  ),
};
