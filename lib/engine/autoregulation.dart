enum AutoRegAction { addWeight, onTrack, backOff, stop }

class AutoRegHint {
  final AutoRegAction action;
  final String message;
  const AutoRegHint(this.action, this.message);
}

/// Intra-session guidance from the most recent working set — real personal-
/// trainer behaviour, computed deterministically. The LLM only re-phrases it
/// more warmly when a key is present.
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

  if (lastReps >= repHigh && (lastRpe == null || lastRpe <= 7) && hasMoreSets) {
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
  return AutoRegHint(
      AutoRegAction.onTrack,
      unloaded
          ? 'On track — chase the top of the range.'
          : 'On track — keep the weight and chase the top of the range.');
}
