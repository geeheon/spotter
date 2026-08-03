import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/engine/rest.dart';
import 'package:spotter/engine/set_entry.dart';
import 'package:spotter/models/enums.dart';

void main() {
  group('analyzeRest', () {
    test('hypertrophy ~95s is on track', () {
      final r = analyzeRest(
          restPeriods: [
            const Duration(seconds: 90),
            const Duration(seconds: 100)
          ],
          goal: Goal.hypertrophy);
      expect(r.verdict, RestVerdict.onTrack);
    });

    test('strength ~65s is rushing', () {
      final r = analyzeRest(
          restPeriods: [
            const Duration(seconds: 60),
            const Duration(seconds: 70)
          ],
          goal: Goal.strength);
      expect(r.verdict, RestVerdict.rushing);
    });

    test('hypertrophy 4 min is stalling', () {
      final r = analyzeRest(
          restPeriods: [const Duration(minutes: 4)], goal: Goal.hypertrophy);
      expect(r.verdict, RestVerdict.stalling);
    });

    test('fat loss ~60s is on track, 2 min is stalling', () {
      final ok = analyzeRest(
          restPeriods: [const Duration(seconds: 60)], goal: Goal.fatLoss);
      expect(ok.verdict, RestVerdict.onTrack);
      final slow = analyzeRest(
          restPeriods: [const Duration(minutes: 2)], goal: Goal.fatLoss);
      expect(slow.verdict, RestVerdict.stalling);
    });

    test('no rest periods -> neutral on-track with zero average', () {
      final r = analyzeRest(restPeriods: [], goal: Goal.both);
      expect(r.verdict, RestVerdict.onTrack);
      expect(r.avgRest, Duration.zero);
    });
  });

  group('restPeriodsFromSets', () {
    test('gap = next.startedAt - prev.loggedAt', () {
      final base = DateTime(2026, 1, 1, 10, 0, 0);
      final sets = [
        SetEntry(
            reps: 5,
            weightKg: 60,
            startedAt: base,
            loggedAt: base.add(const Duration(seconds: 30))),
        SetEntry(
            reps: 5,
            weightKg: 60,
            startedAt: base.add(const Duration(seconds: 150)),
            loggedAt: base.add(const Duration(seconds: 180))),
      ];
      final rests = restPeriodsFromSets(sets);
      expect(rests.length, 1);
      expect(rests.first, const Duration(seconds: 120));
    });

    test('a single set produces no rest periods', () {
      final rests = restPeriodsFromSets(
          [SetEntry(reps: 5, weightKg: 60, loggedAt: DateTime(2026))]);
      expect(rests, isEmpty);
    });
  });
}
