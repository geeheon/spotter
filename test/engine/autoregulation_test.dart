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
