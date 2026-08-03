import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/exercise_guides.dart';
import 'package:spotter/data/exercise_library.dart';

/// Parses the real bundled asset and cross-checks the hand-written guides
/// against it, so a typo'd asset path or muscle key fails here instead of
/// rendering as a blank image on the phone.
void main() {
  final jsonStr =
      File('assets/library/exercises.json').readAsStringSync();
  final library = parseExerciseLibrary(jsonStr);

  test('bundled library parses in full', () {
    expect(library.all.length, 845);
    expect(library.all.where((e) => e.animation != null).length, 365);
    // Spot-check one entry end to end.
    final squats = library.byId[21]!;
    expect(squats.name, 'SQUATS');
    expect(squats.animation, 'assets/library/animations/021-squats.json');
    expect(squats.muscleMapLayers.first,
        'assets/library/muscle-maps/body.webp');
    expect(squats.instructions, isNotEmpty);
  });

  test('name lookup normalizes gym shorthand', () {
    expect(library.findByName('Squats')?.id, 21);
    expect(library.findByName('DB Side Lateral Raise')?.id, 372);
    expect(library.findByName('no such exercise'), isNull);
  });

  test('guide animation and muscle-map assets exist on disk', () {
    for (final entry in exerciseGuides.entries) {
      final g = entry.value;
      if (g.animation != null) {
        expect(File(g.animation!).existsSync(), isTrue,
            reason: '${entry.key}: missing ${g.animation}');
      }
      for (final layer in g.muscleMapLayers) {
        expect(File(layer).existsSync(), isTrue,
            reason: '${entry.key}: missing $layer');
      }
    }
  });

  test('every guide has the core sections', () {
    for (final entry in exerciseGuides.entries) {
      final g = entry.value;
      expect(g.primary, isNotEmpty, reason: entry.key);
      expect(g.steps, isNotEmpty, reason: entry.key);
      expect(g.formTips, isNotEmpty, reason: entry.key);
      expect(g.mistakes, isNotEmpty, reason: entry.key);
      expect(g.breathing, isNotEmpty, reason: entry.key);
    }
  });

  test('library animation files referenced by json exist on disk', () {
    for (final e in library.all) {
      if (e.animation == null) continue;
      expect(File(e.animation!).existsSync(), isTrue,
          reason: '${e.id} ${e.name}: missing ${e.animation}');
    }
  });
}
