/// Short coaching cues per exercise id, shown during the workout. Deterministic
/// — a quick form reminder without spending an LLM call.
const exerciseCues = <String, String>{
  'squat': 'Brace your core, sit between your hips, drive through mid-foot.',
  'seated_row': 'Chest tall, pull to the stomach, squeeze the shoulder blades.',
  'leg_ext_curl': 'Controlled tempo, full range, pause and squeeze at the top.',
  'dips': 'Lean slightly forward, lower until shoulders dip below the elbows.',
  'iso_bicep_curl': 'No swinging — keep the elbows pinned, slow on the way down.',
  'roman_chair': "Move slowly, squeeze the glutes, don't hyperextend the back.",
  'bench_flat': 'Shoulder blades pinned, slight arch, bar to mid-chest, leg drive.',
  'lat_pulldown': 'Drive the elbows down, bar to the collarbone, no leaning back.',
  'incline_db_press': 'Wrists stacked, lower under control, press up and slightly in.',
  'cable_fly_mid': 'Soft elbows, hug the movement, squeeze at the midline.',
  'tricep_pulldown': 'Elbows fixed at your sides, full lockout, slow return.',
  'deadlift': 'Bar over mid-foot, lats tight, push the floor away, neutral spine.',
  'pullups': 'Start from a dead hang, drive the elbows down, chin over the bar.',
  'db_row': 'Flat back, pull the dumbbell to your hip, no torso rotation.',
  'decline_bench': 'Controlled descent to the lower chest, then drive up evenly.',
  'db_lateral_raise': 'Lead with the elbows, slight bend, stop at shoulder height.',
  'ab_tower_knee_raise':
      'Back flat against the pad, no swinging — curl the hips up, lower slow.',
};
