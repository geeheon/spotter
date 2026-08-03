import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/exercise_guides.dart';
import 'package:spotter/data/exercise_library.dart';

/// Parses the real bundled assets and cross-checks the hand-written guides
/// against them, so a typo'd asset path or id fails here instead of
/// rendering as a blank image on the phone.
void main() {
  final imageIds = Directory('assets/gymlib/images')
      .listSync()
      .map((f) => f.uri.pathSegments.last.replaceAll('.png', ''))
      .toSet();
  final library = parseExerciseLibraries(
    homeJson: File('assets/library/exercises.json').readAsStringSync(),
    gymJson: File('assets/gymlib/exercises.json').readAsStringSync(),
    equipmentJson: File('assets/gymlib/equipment.json').readAsStringSync(),
    imageIds: imageIds,
  );

  test('bundled libraries parse in full', () {
    expect(library.home.length, 845);
    expect(library.home.where((e) => e.animation != null).length, 365);
    expect(library.gym.length, 510);
    expect(library.gym.where((e) => e.image != null).length, 503);
    expect(library.equipmentCatalog.length, 47);

    final squats = library.gymById(10436)!;
    expect(squats.name, 'Squat · Barbell');
    expect(squats.image, 'assets/gymlib/images/10436.png');
    expect(squats.equipment, ['barbell']);
    expect(squats.instructions, isNotEmpty);
  });

  test('name lookup normalizes gym shorthand and separators', () {
    expect(library.findByName('Squat · Barbell')?.id, 10436);
    expect(library.findByName('Lateral Raise - DB')?.id, 10233);
    expect(library.findByName('no such exercise'), isNull);
  });

  test('animated home entry beats gym entry on a name collision', () {
    final plank = library.findByName('Plank')!;
    expect(plank.source, LibrarySource.home);
    expect(plank.animation, isNotNull);
  });

  test('guide gym figures and animations exist on disk', () {
    for (final entry in exerciseGuides.entries) {
      final g = entry.value;
      expect(g.gymId, isNotNull, reason: '${entry.key} has no gym figure');
      expect(library.gymById(g.gymId!), isNotNull,
          reason: '${entry.key}: no gym exercise ${g.gymId}');
      expect(File(g.gymImage!).existsSync(), isTrue,
          reason: '${entry.key}: missing ${g.gymImage}');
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

  test('equipment availability filter', () {
    // Empty selection shows everything.
    expect(library.availableGym(const {}).length, 510);

    // Barbell only: barbell lifts without a bench requirement qualify,
    // bench press (needs Flat Bench) does not, bodyweight always does.
    final barbellOnly = library.availableGym(const {'barbell'});
    final names = barbellOnly.map((e) => e.name).toSet();
    expect(names, contains('Squat · Barbell'));
    expect(names, contains('Deadlift · Barbell'));
    expect(names, isNot(contains('Bench Press · Barbell')));
    expect(names, contains('Squat')); // no equipment needed

    final withBench = library.availableGym(const {'barbell', 'Flat Bench'});
    expect(withBench.map((e) => e.name), contains('Bench Press · Barbell'));
  });

  test('every gym equipment reference is in the catalog', () {
    final catalog = library.equipmentCatalog.map((e) => e.name).toSet();
    for (final e in library.gym) {
      for (final q in e.equipment) {
        expect(catalog, contains(q), reason: '${e.name}: unknown "$q"');
      }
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
