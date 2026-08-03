import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/cooldown_stretches.dart';
import 'package:spotter/data/exercise_library.dart';
import 'package:spotter/engine/cooldown.dart';

/// Cross-checks the hand-picked region → stretch links against the real
/// bundled fit library, so a wrong id fails here instead of showing a squat
/// video (or nothing) in the cool-down on the phone.
void main() {
  final library = parseExerciseLibraries(
    homeJson: File('assets/library/exercises.json').readAsStringSync(),
    fitJson: File('assets/fitlib/exercises.json').readAsStringSync(),
  );

  test('every region links a real Stretching entry with media on disk', () {
    for (final region in StretchRegion.values) {
      final id = cooldownStretchFitIds[region];
      expect(id, isNotNull, reason: '${region.name} has no stretch');
      final ex = library.fitById(id!);
      expect(ex, isNotNull, reason: '${region.name}: no fit exercise $id');
      expect(ex!.category, 'Stretching',
          reason: '${region.name}: $id (${ex.name}) is not a stretch');
      expect(File(ex.video!).existsSync(), isTrue,
          reason: '${region.name}: missing ${ex.video}');
      expect(File(ex.thumb!).existsSync(), isTrue,
          reason: '${region.name}: missing ${ex.thumb}');
    }
  });

  test('stretches need at most a band', () {
    for (final id in cooldownStretchFitIds.values) {
      final eq = library.fitById(id)!.equipment;
      expect(eq.where((e) => e != 'band'), isEmpty,
          reason: '$id needs $eq');
    }
  });

  test('every region has a label', () {
    for (final region in StretchRegion.values) {
      expect(stretchRegionLabel(region), isNotEmpty);
      // Fallback is the raw enum name; a curated label differs from it or is
      // at least capitalized.
      expect(stretchRegionLabel(region)[0].toUpperCase(),
          stretchRegionLabel(region)[0]);
    }
  });

  test('resolution keeps engine order and drops nothing for real regions', () {
    final plan = cooldownStretchesFor(
        [StretchRegion.quads, StretchRegion.chest, StretchRegion.glutes],
        library);
    expect(plan.map((s) => s.region),
        [StretchRegion.quads, StretchRegion.chest, StretchRegion.glutes]);
    expect(plan.map((s) => s.exercise.name), everyElement(isNotEmpty));
  });

  test('a typical push-day session yields a sensible plan end to end', () {
    final regions = cooldownRegions({
      'Chest': 6,
      'Upper chest': 3,
      'Triceps': 3,
      'Side delts': 3,
    });
    final plan = cooldownStretchesFor(regions, library);
    expect(plan.first.region, StretchRegion.chest);
    expect(plan.map((s) => s.region),
        containsAll([StretchRegion.triceps, StretchRegion.shoulders]));
    expect(plan.length, lessThanOrEqualTo(5));
  });
}
