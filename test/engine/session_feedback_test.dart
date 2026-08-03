import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/session_feedback.dart';

void main() {
  test('no feedback means keep the plan', () {
    expect(volumeAdviceFor().advice, VolumeAdvice.keep);
    expect(volumeAdviceFor(latest: const SessionFeedback()).advice,
        VolumeAdvice.keep);
  });

  test('joint pain last time calls an easy day', () {
    final r = volumeAdviceFor(
        latest: const SessionFeedback(joints: 2, difficulty: 0));
    expect(r.advice, VolumeAdvice.easyDay);
    expect(r.message, isNotEmpty);
  });

  test('still sore AND a grind trims a set', () {
    final r = volumeAdviceFor(
        latest: const SessionFeedback(soreness: 2, difficulty: 2));
    expect(r.advice, VolumeAdvice.trimSet);
  });

  test('sore alone (without a grind) keeps the plan', () {
    final r =
        volumeAdviceFor(latest: const SessionFeedback(soreness: 2, difficulty: 1));
    expect(r.advice, VolumeAdvice.keep);
  });

  test('one easy session is not enough to add volume', () {
    final r = volumeAdviceFor(
        latest: const SessionFeedback(soreness: 0, difficulty: 0));
    expect(r.advice, VolumeAdvice.keep);
  });

  test('two easy no-soreness sessions add a set', () {
    final r = volumeAdviceFor(
      latest: const SessionFeedback(soreness: 0, difficulty: 0),
      previous: const SessionFeedback(soreness: 0, difficulty: 0),
    );
    expect(r.advice, VolumeAdvice.addSet);
  });

  test('unanswered soreness blocks the add-set call', () {
    // difficulty easy but soreness unanswered -> neutral (1), not none (0).
    final r = volumeAdviceFor(
      latest: const SessionFeedback(difficulty: 0),
      previous: const SessionFeedback(difficulty: 0),
    );
    expect(r.advice, VolumeAdvice.keep);
  });

  test('joint pain outranks the trim rule', () {
    final r = volumeAdviceFor(
        latest: const SessionFeedback(joints: 2, soreness: 2, difficulty: 2));
    expect(r.advice, VolumeAdvice.easyDay);
  });

  test('round-trips through the map form, dropping unanswered fields', () {
    const f = SessionFeedback(soreness: 1, difficulty: 2);
    final m = f.toMap();
    expect(m.containsKey('joints'), isFalse);
    final back = SessionFeedback.fromMap(m);
    expect(back.soreness, 1);
    expect(back.joints, isNull);
    expect(back.difficulty, 2);
  });
}
