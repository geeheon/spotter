/// Post-session feedback (RP-style, radically simplified) and the rule that
/// turns it into next-session volume advice. Pure Layer A.
///
/// The lifter answers up to three quick questions at finish:
/// soreness from the previous session, joint niggles, and overall difficulty.
/// Values are 0/1/2 = low/normal/high. Missing answers (null) are neutral.
library;

class SessionFeedback {
  /// 0 = none, 1 = normal muscle soreness, 2 = still sore / excessive.
  final int? soreness;

  /// 0 = fine, 1 = a little achy, 2 = joint pain.
  final int? joints;

  /// 0 = easy, 1 = about right, 2 = a grind.
  final int? difficulty;

  const SessionFeedback({this.soreness, this.joints, this.difficulty});

  bool get isEmpty => soreness == null && joints == null && difficulty == null;

  factory SessionFeedback.fromMap(Map<String, dynamic>? m) => m == null
      ? const SessionFeedback()
      : SessionFeedback(
          soreness: (m['soreness'] as num?)?.toInt(),
          joints: (m['joints'] as num?)?.toInt(),
          difficulty: (m['difficulty'] as num?)?.toInt(),
        );

  Map<String, dynamic> toMap() => {
        if (soreness != null) 'soreness': soreness,
        if (joints != null) 'joints': joints,
        if (difficulty != null) 'difficulty': difficulty,
      };
}

enum VolumeAdvice { addSet, keep, trimSet, easyDay }

class VolumeAdviceResult {
  final VolumeAdvice advice;
  final String message;
  const VolumeAdviceResult(this.advice, this.message);
}

/// Next-session volume advice from the feedback left on the previous one or
/// two sessions of the same program day ([latest] is the most recent).
///
/// Rules, most serious first:
/// - joint pain (2) last time            -> easy day: back off load, stop short
/// - still sore (2) AND a grind (2)      -> trim a set per exercise
/// - two sessions running easy (0) with
///   no soreness flag                    -> add a set to one or two lifts
/// - anything else                       -> keep the plan
/// Advice only — the lifter decides; nothing is mutated.
VolumeAdviceResult volumeAdviceFor(
    {SessionFeedback? latest, SessionFeedback? previous}) {
  if (latest == null || latest.isEmpty) {
    return const VolumeAdviceResult(VolumeAdvice.keep, '');
  }
  if (latest.joints == 2) {
    return const VolumeAdviceResult(
        VolumeAdvice.easyDay,
        'Joints were complaining last time — keep loads a touch lighter today '
        'and stop sets further from failure.');
  }
  if (latest.soreness == 2 && latest.difficulty == 2) {
    return const VolumeAdviceResult(
        VolumeAdvice.trimSet,
        'Last session was a grind and you were still sore — drop one set per '
        'exercise today and bank the recovery.');
  }
  final easyTwice = latest.difficulty == 0 &&
      (latest.soreness ?? 1) == 0 &&
      previous != null &&
      previous.difficulty == 0 &&
      (previous.soreness ?? 1) == 0;
  if (easyTwice) {
    return const VolumeAdviceResult(
        VolumeAdvice.addSet,
        'Two easy sessions in a row with no soreness — room to add a set on '
        'one or two lifts today.');
  }
  return const VolumeAdviceResult(VolumeAdvice.keep, '');
}
