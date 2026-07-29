import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/coaching/set_cue.dart';
import 'package:spotter/engine/engine.dart';

const _noFatigue = FatigueFlags(
  droppingReps: false,
  lengtheningRest: false,
  risingRpeAtLoad: false,
  severity: FatigueSeverity.none,
  notes: [],
);

const _dropping = FatigueFlags(
  droppingReps: true,
  lengtheningRest: false,
  risingRpeAtLoad: false,
  severity: FatigueSeverity.mild,
  notes: ['Reps fell.'],
);

const _prog = ProgressionResult(
  action: ProgressionAction.increaseWeight,
  recommendedWeightKg: 62.5,
  rationale: 'All sets hit the top of 5–6 — add 2.5 kg to 62.5 kg.',
);

String cue({
  List<int> reps = const [6],
  List<double?> rpe = const [7],
  int setsTarget = 3,
  bool unloaded = false,
  bool isPr = false,
  FatigueFlags fatigue = _noFatigue,
}) =>
    setCue(
      exerciseName: 'Squat',
      repsDone: reps,
      rpeDone: rpe,
      repLow: 5,
      repHigh: 6,
      setsTarget: setsTarget,
      progression: _prog,
      fatigue: fatigue,
      unloaded: unloaded,
      isPr: isPr,
    );

void main() {
  group('setCue', () {
    test('no sets yet gives an opening line', () {
      expect(cue(reps: const [], rpe: const []),
          contains('first set'));
    });

    test('strong easy set at the top of the range suggests more weight', () {
      final c = cue(reps: [6], rpe: [7]);
      expect(c, contains('Strong'));
      expect(c, contains('nudge the weight up'));
      expect(c, contains('2 sets left'));
    });

    test('bodyweight lift is told to chase reps, never weight', () {
      final c = cue(reps: [6], rpe: [7], unloaded: true);
      expect(c, contains('extra rep'));
      expect(c.contains('weight up'), isFalse);
    });

    test('a grinder gets a rest instruction, not more load', () {
      final c = cue(reps: [5], rpe: [9.5]);
      expect(c, contains('grinder'));
      expect(c, contains('full rest'));
      expect(c.contains('nudge the weight up'), isFalse);
    });

    test('dropping reps also triggers the rest instruction', () {
      final c = cue(reps: [6, 3], rpe: [7, 8], fatigue: _dropping);
      expect(c, contains('full rest'));
    });

    test('missing the range advises longer rest or less weight', () {
      final c = cue(reps: [3], rpe: [9]);
      expect(c, contains('Short of 5'));
      expect(c, contains('drop the weight a touch'));
    });

    test('last set appends the next-session call', () {
      final c = cue(reps: [6, 6, 6], rpe: [7, 7, 7], setsTarget: 3);
      expect(c, contains('Squat done'));
      expect(c, contains('add 2.5 kg'));
    });

    test('mid-exercise stays short — no next-session call', () {
      final c = cue(reps: [6], rpe: [7], setsTarget: 3);
      expect(c.contains('add 2.5 kg'), isFalse);
    });

    test('a PR leads the line', () {
      expect(cue(isPr: true), startsWith('That\'s a personal best'));
    });

    test('singular phrasing with one set remaining', () {
      final c = cue(reps: [6, 6], rpe: [7, 7], setsTarget: 3);
      expect(c, contains('one more set'));
    });
  });

  group('spoken helpers', () {
    test('set confirmation reads naturally', () {
      expect(spokenSetConfirmation(60, 8), '60 kilos for 8');
      expect(spokenSetConfirmation(62.5, 5), '62.5 kilos for 5');
      expect(spokenSetConfirmation(0, 12), '12 reps');
    });

    test('rest is rounded to natural speech', () {
      expect(spokenRest(const Duration(seconds: 60)), 'about a minute');
      expect(spokenRest(const Duration(seconds: 120)), 'about 2 minutes');
      expect(spokenRest(const Duration(seconds: 150)),
          'about 2 and a half minutes');
      expect(spokenRest(const Duration(seconds: 45)), 'about a minute');
    });
  });
}
