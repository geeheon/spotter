import 'dart:math' as math;

import '../engine/engine.dart';

/// A short, spoken-style reaction to the set that was just logged — the
/// rule-based twin of the DeepSeek coach line.
///
/// This is what makes the no-API-key mode still feel coached rather than
/// merely logged, and it fills the second or two before the LLM line lands.
/// Pure and deterministic so it can be unit-tested and spoken aloud verbatim.
String setCue({
  required String exerciseName,
  required List<int> repsDone,
  required List<double?> rpeDone,
  required int repLow,
  required int repHigh,
  required int setsTarget,
  required ProgressionResult progression,
  required FatigueFlags fatigue,
  bool unloaded = false,
  bool isPr = false,
}) {
  if (repsDone.isEmpty) return 'Log your first set and I\'ll call it from there.';

  final setsDone = repsDone.length;
  final lastReps = repsDone.last;
  final lastRpe = rpeDone.isNotEmpty ? rpeDone.last : null;
  final remaining = setsTarget - setsDone;
  final done = remaining <= 0;

  // 1. Reaction to the set just finished.
  final String reaction;
  if (isPr) {
    reaction = 'That\'s a personal best on $exerciseName.';
  } else if (lastRpe != null && lastRpe >= 9.5) {
    reaction = 'That was a grinder.';
  } else if (lastReps >= repHigh && (lastRpe == null || lastRpe <= 7)) {
    reaction = 'Strong — $lastReps reps and plenty left.';
  } else if (lastReps >= repHigh) {
    reaction = 'Top of the range, $lastReps reps.';
  } else if (lastReps < repLow) {
    reaction = 'Short of $repLow that time.';
  } else {
    reaction = '$lastReps reps, right in the range.';
  }

  // 2. What to do next.
  final String instruction;
  if (done) {
    instruction = unloaded
        ? 'That\'s your sets on $exerciseName — next exercise.'
        : 'That\'s $exerciseName done. Move on when you\'re ready.';
  } else {
    final setsWord = remaining == 1 ? 'one more set' : '$remaining sets left';
    if (fatigue.droppingReps || (lastRpe != null && lastRpe >= 9.5)) {
      instruction = 'Take the full rest, then $setsWord.';
    } else if (lastReps >= repHigh && (lastRpe == null || lastRpe <= 7)) {
      instruction = unloaded
          ? 'Chase an extra rep on the next one — $setsWord.'
          : 'You can nudge the weight up — $setsWord.';
    } else if (lastReps < repLow) {
      instruction = unloaded
          ? 'Rest a little longer and hold the reps — $setsWord.'
          : 'Rest a little longer, or drop the weight a touch — $setsWord.';
    } else {
      instruction = 'Same again — $setsWord.';
    }
  }

  // 3. The forward-looking call, only once the exercise is finished, so the
  //    line stays short mid-exercise.
  final tail = done ? ' ${progression.rationale}' : '';

  return '$reaction $instruction$tail'.trim();
}

/// Very short spoken confirmation of a logged set, e.g. "60 by 8".
String spokenSetConfirmation(double weightKg, int reps) =>
    weightKg <= 0 ? '$reps reps' : '${fmtKg(weightKg)} kilos for $reps';

/// Rounds [seconds] to a natural spoken rest instruction.
String spokenRest(Duration target) {
  final mins = target.inSeconds / 60.0;
  final rounded = (mins * 2).round() / 2; // nearest half minute
  if (rounded <= 1) return 'about a minute';
  if (rounded == rounded.roundToDouble()) {
    return 'about ${rounded.round()} minutes';
  }
  return 'about ${math.max(1, rounded.floor())} and a half minutes';
}
