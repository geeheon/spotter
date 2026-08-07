import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/autoregulation.dart';

void main() {
  test('strong set with sets remaining -> add weight', () {
    final h = autoRegulate(
        repsDone: [6],
        rpeDone: [7],
        repLow: 5,
        repHigh: 6,
        setsDone: 1,
        setsTarget: 4);
    expect(h!.action, AutoRegAction.addWeight);
  });

  test('high rpe with sets left -> back off', () {
    final h = autoRegulate(
        repsDone: [4],
        rpeDone: [9.5],
        repLow: 5,
        repHigh: 6,
        setsDone: 1,
        setsTarget: 4);
    expect(h!.action, AutoRegAction.backOff);
  });

  test('grind on the last set -> stop', () {
    final h = autoRegulate(
        repsDone: [4],
        rpeDone: [10],
        repLow: 5,
        repHigh: 6,
        setsDone: 4,
        setsTarget: 4);
    expect(h!.action, AutoRegAction.stop);
  });

  test('top of the range with NO rpe -> hold the weight, never add', () {
    // The regression that made the lifter ramp weight up within an exercise:
    // a missing RPE counted as "that was easy", so set 1 hitting the top of
    // the range was enough to be told to go up. Double progression then judged
    // the session on the heaviest set and called it a miss.
    final h = autoRegulate(
        repsDone: [12],
        rpeDone: [null],
        repLow: 8,
        repHigh: 12,
        setsDone: 1,
        setsTarget: 4);
    expect(h!.action, AutoRegAction.onTrack);
    expect(h.message, contains('next session'));
  });

  test('an easy set still earns more load when the rpe says so', () {
    final h = autoRegulate(
        repsDone: [12],
        rpeDone: [6.5],
        repLow: 8,
        repHigh: 12,
        setsDone: 1,
        setsTarget: 4);
    expect(h!.action, AutoRegAction.addWeight);
  });

  test('top of the range at a hard rpe holds rather than adding', () {
    final h = autoRegulate(
        repsDone: [12],
        rpeDone: [9],
        repLow: 8,
        repHigh: 12,
        setsDone: 1,
        setsTarget: 4);
    expect(h!.action, AutoRegAction.onTrack);
  });

  test('within range -> on track', () {
    final h = autoRegulate(
        repsDone: [5],
        rpeDone: [8],
        repLow: 5,
        repHigh: 6,
        setsDone: 1,
        setsTarget: 4);
    expect(h!.action, AutoRegAction.onTrack);
  });

  test('unloaded bodyweight strong set talks reps, not weight', () {
    final h = autoRegulate(
        repsDone: [12],
        rpeDone: [7],
        repLow: 8,
        repHigh: 12,
        setsDone: 1,
        setsTarget: 3,
        unloaded: true);
    expect(h!.action, AutoRegAction.addWeight);
    expect(h.message.contains('weight'), isFalse);
    expect(h.message.contains('rep'), isTrue);
  });

  test('unloaded bodyweight back-off does not say drop the weight', () {
    final h = autoRegulate(
        repsDone: [4],
        rpeDone: [9.5],
        repLow: 8,
        repHigh: 12,
        setsDone: 1,
        setsTarget: 3,
        unloaded: true);
    expect(h!.action, AutoRegAction.backOff);
    expect(h.message.contains('weight'), isFalse);
  });

  test('no sets logged -> no hint', () {
    expect(
        autoRegulate(
            repsDone: [],
            rpeDone: [],
            repLow: 5,
            repHigh: 6,
            setsDone: 0,
            setsTarget: 4),
        isNull);
  });
}
