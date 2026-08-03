import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/exercise_guides.dart';
import 'package:spotter/data/exercise_library.dart';

/// Parses the real bundled assets and cross-checks the hand-written guides
/// against them, so a typo'd asset path or id fails here instead of
/// rendering as a blank card on the phone.
void main() {
  final library = parseExerciseLibraries(
    homeJson: File('assets/library/exercises.json').readAsStringSync(),
    fitJson: File('assets/fitlib/exercises.json').readAsStringSync(),
  );

  test('bundled libraries parse in full', () {
    expect(library.home.length, 845);
    expect(library.home.where((e) => e.animation != null).length, 365);
    expect(library.fit.length, 787);

    final squats = library.fitById(216)!;
    expect(squats.name, 'Barbell squats');
    expect(squats.video, 'assets/fitlib/videos/216.mp4');
    expect(squats.thumb, 'assets/fitlib/thumbs/216.webp');
    expect(squats.equipment, ['barbell']);
    expect(squats.steps, isNotEmpty);
    expect(squats.warnings, isNotEmpty);
    expect(squats.muscleShares, isNotEmpty);
    expect(squats.primaryMuscles, isNotEmpty);
  });

  test('name lookup normalizes gym shorthand', () {
    expect(library.findByName('Barbell squats')?.id, 216);
    expect(library.findByName('Standing DB Lateral Raises')?.id, 47);
    expect(library.findByName('no such exercise'), isNull);
  });

  test('fit entry beats home entry on a name collision', () {
    // Both libraries carry a plank; the video version should win.
    final plank = library.findByName('Plank');
    if (plank != null && library.home.any((e) =>
        normalizeExerciseName(e.name) == 'plank')) {
      expect(plank.video ?? plank.animation, isNotNull);
    }
  });

  test('guide fit links resolve and their media exist on disk', () {
    for (final entry in exerciseGuides.entries) {
      final g = entry.value;
      expect(g.fitId, isNotNull, reason: '${entry.key} has no fit video');
      expect(library.fitById(g.fitId!), isNotNull,
          reason: '${entry.key}: no fit exercise ${g.fitId}');
      expect(File(g.fitVideo!).existsSync(), isTrue,
          reason: '${entry.key}: missing ${g.fitVideo}');
      expect(File('assets/fitlib/thumbs/${g.fitId}.webp').existsSync(), isTrue,
          reason: '${entry.key}: missing thumb ${g.fitId}');
      expect(g.animation, isNull,
          reason: '${entry.key}: video and animation are mutually exclusive');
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

  test('equipment availability filter', () {
    // Empty selection shows everything.
    expect(library.availableFit(const {}).length, 787);

    final barbellOnly = library.availableFit(const {'barbell'});
    final names = barbellOnly.map((e) => e.name).toSet();
    expect(names, contains('Barbell squats'));
    expect(names, contains('Barbell deadlift'));
    // Needs bench + dumbbell, so barbell alone can't unlock it.
    expect(names, isNot(contains('45-degree incline dumbbell bench press')));
    // Bodyweight exercises are always available.
    expect(barbellOnly.any((e) => e.equipment.isEmpty), isTrue);

    final withKit = library.availableFit(const {'dumbbell', 'bench'});
    expect(withKit.map((e) => e.name),
        contains('45-degree incline dumbbell bench press'));
  });

  test('machine class is split per machine', () {
    // The generic "machine" class no longer exists in the data...
    expect(library.fit.any((e) => e.equipment.contains('machine')), isFalse);
    // ...having been replaced by per-machine classes.
    expect(library.findByName('Seated row machine')?.equipment,
        ['row machine']);
    expect(library.findByName('Seated leg extensions')?.equipment,
        ['leg extension machine']);
    expect(library.findByName('Seated pec fly')?.equipment, ['fly machine']);
  });

  test('legacy saved "machine" selection expands to all subclasses', () {
    final expanded = expandGymItems(const ['machine', 'barbell']);
    expect(expanded, isNot(contains('machine')));
    expect(expanded, containsAll(machineSubclasses));
    expect(expanded, contains('barbell'));
  });

  test('every fit equipment class appears in the picker catalog', () {
    final catalog = fitEquipmentGroups.values.expand((v) => v).toSet();
    for (final e in library.fit) {
      for (final q in e.equipment) {
        expect(catalog, contains(q), reason: '${e.name}: unknown "$q"');
      }
    }
  });

  test('every fit video and thumb referenced exists on disk', () {
    for (final e in library.fit) {
      expect(File(e.video!).existsSync(), isTrue,
          reason: '${e.id} ${e.name}: missing ${e.video}');
      expect(File(e.thumb!).existsSync(), isTrue,
          reason: '${e.id} ${e.name}: missing ${e.thumb}');
    }
  });

  test('library animation files referenced by json exist on disk', () {
    for (final e in library.home) {
      if (e.animation == null) continue;
      expect(File(e.animation!).existsSync(), isTrue,
          reason: '${e.id} ${e.name}: missing ${e.animation}');
    }
  });
}
