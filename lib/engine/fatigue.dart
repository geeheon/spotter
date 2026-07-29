enum FatigueSeverity { none, mild, notable }

class FatigueFlags {
  final bool droppingReps; // reps falling set-over-set this session
  final bool lengtheningRest; // rest gaps growing this session
  final bool risingRpeAtLoad; // RPE rising across sessions at the same load
  final FatigueSeverity severity;
  final List<String> notes;

  const FatigueFlags({
    required this.droppingReps,
    required this.lengtheningRest,
    required this.risingRpeAtLoad,
    required this.severity,
    required this.notes,
  });

  bool get any => droppingReps || lengtheningRest || risingRpeAtLoad;
}

FatigueFlags analyzeFatigue({
  required List<int> repsPerSet,
  required List<Duration> restPeriods,
  bool risingRpeAtLoad = false,
}) {
  final notes = <String>[];

  var dropping = false;
  if (repsPerSet.length >= 2) {
    final drop = repsPerSet.first - repsPerSet.last;
    if (drop >= 2) {
      dropping = true;
      notes.add(
          'Reps fell from ${repsPerSet.first} to ${repsPerSet.last} across the sets.');
    }
  }

  var lengthening = false;
  if (restPeriods.length >= 2) {
    final first = restPeriods.first.inSeconds;
    final last = restPeriods.last.inSeconds;
    if (first > 0 && last >= first * 1.4) {
      lengthening = true;
      notes.add('Rest stretched out toward the end of the exercise.');
    }
  }

  if (risingRpeAtLoad) {
    notes.add('RPE at this load has crept up versus recent sessions.');
  }

  final count =
      (dropping ? 1 : 0) + (lengthening ? 1 : 0) + (risingRpeAtLoad ? 1 : 0);
  final severity = count == 0
      ? FatigueSeverity.none
      : (count == 1 ? FatigueSeverity.mild : FatigueSeverity.notable);

  return FatigueFlags(
    droppingReps: dropping,
    lengtheningRest: lengthening,
    risingRpeAtLoad: risingRpeAtLoad,
    severity: severity,
    notes: notes,
  );
}

/// Cross-session helper: are RPEs at a fixed load (oldest -> newest) trending up?
bool risingRpeAtFixedLoad(List<double> rpesOldestToNewest, {double minRise = 1.0}) {
  final vals = rpesOldestToNewest.where((r) => r > 0).toList();
  if (vals.length < 2) return false;
  return (vals.last - vals.first) >= minRise;
}
