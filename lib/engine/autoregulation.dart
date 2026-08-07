enum AutoRegAction { addWeight, onTrack, backOff, stop }

class AutoRegHint {
  final AutoRegAction action;
  final String message;
  const AutoRegHint(this.action, this.message);
}

/// Intra-session guidance from the most recent working set — real personal-
/// trainer behaviour, computed deterministically. The LLM only re-phrases it
/// more warmly when a key is present.
///
/// "Add weight now" is the one call that can contradict the double-progression
/// engine, so it requires a logged RPE <= 7. Without RPE the hint holds the
/// weight instead of guessing the set was easy.
///
/// [unloaded] marks a bodyweight movement carrying no added load, where "add
/// weight" is not an available lever — chase reps instead.
AutoRegHint? autoRegulate({
  required List<int> repsDone,
  required List<double?> rpeDone,
  required int repLow,
  required int repHigh,
  required int setsDone,
  required int setsTarget,
  bool unloaded = false,
}) {
  if (repsDone.isEmpty) return null;
  final lastReps = repsDone.last;
  final lastRpe = rpeDone.isNotEmpty ? rpeDone.last : null;
  final hasMoreSets = setsDone < setsTarget;

  // Adding load mid-exercise needs POSITIVE evidence the set was easy, and RPE
  // is the only thing that carries it. A missing RPE used to count as "easy"
  // (`lastRpe == null || lastRpe <= 7`), so hitting the top of the range was
  // enough on its own — which is set 1 almost every time. That pushed the
  // lifter to ramp weight up within the exercise, and double progression then
  // graded the session on the heaviest set's reps and called it a miss.
  // Silence beats a guess: with no RPE, fall through to "keep the weight".
  if (lastReps >= repHigh && lastRpe != null && lastRpe <= 7 && hasMoreSets) {
    return AutoRegHint(
        AutoRegAction.addWeight,
        unloaded
            ? 'That looked strong — push for an extra rep on the next set.'
            : 'That looked strong — you can nudge the weight up for the next set.');
  }
  if ((lastRpe != null && lastRpe >= 9.5) || lastReps < repLow) {
    if (setsDone >= setsTarget) {
      return const AutoRegHint(AutoRegAction.stop,
          "That was a grind and your sets are done — good place to stop.");
    }
    return AutoRegHint(
        AutoRegAction.backOff,
        unloaded
            ? 'Tough set — rest a little longer before the next one.'
            : 'Tough set — drop the weight a touch or rest a little longer next set.');
  }
  // Top of the range but no RPE to say how hard it was: hold the weight and
  // bank it. Double progression adds the load next session, once every set has
  // held up — "chase the top of the range" would be nonsense here anyway,
  // since the lifter is already at it.
  if (lastReps >= repHigh) {
    return AutoRegHint(
        AutoRegAction.onTrack,
        unloaded
            ? 'Top of the range — hold here, more reps come next session.'
            : 'Top of the range — keep the weight, you go up next session.');
  }
  return AutoRegHint(
      AutoRegAction.onTrack,
      unloaded
          ? 'On track — chase the top of the range.'
          : 'On track — keep the weight and chase the top of the range.');
}
