import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bundled reference libraries — read-only asset data, nothing here touches
/// Firestore. Loaded lazily the first time something needs them, then cached
/// by the provider for the app's lifetime.
///
/// Two sources share the [LibraryExercise] shape:
/// - assets/library/  — 845 home/bodyweight exercises: instructions, muscle-map
///   overlay images, 365 Lottie animations.
/// - assets/gymlib/   — 510 gym exercises: instructions, anatomical figure
///   PNGs (target muscles highlighted), equipment requirements. Its
///   equipment.json powers the my-equipment availability filter.

const _homeRoot = 'assets/library/';
const _gymRoot = 'assets/gymlib/';

class LibraryMistake {
  final String title;
  final String detail;
  const LibraryMistake({required this.title, required this.detail});
}

enum LibrarySource { home, gym }

class LibraryExercise {
  final LibrarySource source;
  final int id;
  final String name;
  final String instructions;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;

  /// Home source: full asset paths, base body figure first, then overlays.
  final List<String> muscleMapLayers;
  final List<String> formTips;

  /// Gym source: equipment names required (empty = bodyweight, always doable).
  final List<String> equipment;
  final List<String> breathing;
  final List<LibraryMistake> commonMistakes;

  /// Home source: full asset path of the Lottie animation, when one exists.
  final String? animation;

  /// Gym source: full asset path of the anatomical figure PNG.
  final String? image;
  final String? demoVideo;

  const LibraryExercise({
    required this.source,
    required this.id,
    required this.name,
    required this.instructions,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    this.muscleMapLayers = const [],
    required this.formTips,
    this.equipment = const [],
    this.breathing = const [],
    this.commonMistakes = const [],
    this.animation,
    this.image,
    this.demoVideo,
  });

  factory LibraryExercise.fromHomeMap(Map<String, dynamic> m) {
    final focus = m['focus'] as Map<String, dynamic>? ?? const {};
    final map = m['muscle_map'] as Map<String, dynamic>? ?? const {};
    // The JSON still says .webp; the bundled images were converted to PNG
    // (device-safe decoding, and renderable in widget tests).
    String png(String p) => _homeRoot + p.replaceAll('.webp', '.png');
    final layers = <String>[
      if (map['base'] is String) png(map['base'] as String),
      ..._strings(map['overlays']).map(png),
    ];
    final anim = m['animation'] as String?;

    return LibraryExercise(
      source: LibrarySource.home,
      id: (m['id'] as num?)?.toInt() ?? -1,
      name: m['name'] as String? ?? '',
      instructions: m['instructions'] as String? ?? '',
      primaryMuscles: _strings(focus['primary']),
      secondaryMuscles: _strings(focus['secondary']),
      muscleMapLayers: layers,
      formTips: _strings(m['form_tips']),
      breathing: _strings(m['breathing']),
      commonMistakes: _mistakes(m['common_mistakes']),
      animation: anim == null ? null : _homeRoot + anim,
      demoVideo: m['demo_video'] as String?,
    );
  }

  factory LibraryExercise.fromGymMap(Map<String, dynamic> m,
      {required Set<String> imageIds}) {
    final muscles = m['muscles'] as Map<String, dynamic>? ?? const {};
    final equipment = m['equipment'] as Map<String, dynamic>? ?? const {};
    final id = (m['id'] as num?)?.toInt() ?? -1;

    return LibraryExercise(
      source: LibrarySource.gym,
      id: id,
      name: m['name'] as String? ?? '',
      instructions: m['instructions'] as String? ?? '',
      primaryMuscles: _strings(muscles['primary']),
      secondaryMuscles: _strings(muscles['secondary']),
      formTips: _strings(m['form_tips']),
      equipment: _strings(equipment['all']),
      breathing: _strings(m['breathing']),
      image: imageIds.contains('$id') ? '${_gymRoot}images/$id.png' : null,
    );
  }

  static List<String> _strings(dynamic v) =>
      v is List ? v.whereType<String>().toList() : const [];

  static List<LibraryMistake> _mistakes(dynamic v) => (v as List? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map((x) => LibraryMistake(
            title: x['title'] as String? ?? '',
            detail: x['detail'] as String? ?? '',
          ))
      .toList();
}

/// One selectable piece of gym equipment (assets/gymlib/equipment.json).
class GymEquipment {
  final String name; // matches LibraryExercise.equipment entries
  final String group;
  final bool popular;
  final int priority;

  const GymEquipment({
    required this.name,
    required this.group,
    required this.popular,
    required this.priority,
  });

  factory GymEquipment.fromMap(Map<String, dynamic> m) => GymEquipment(
        name: m['itemvalue'] as String? ?? '',
        group: m['group'] as String? ?? 'Other',
        popular: m['popular'] as bool? ?? false,
        priority: (m['priority'] as num?)?.toInt() ?? 999,
      );
}

/// Collapses a name for lookup: lowercase, alphanumeric words only, with a
/// few gym-shorthand tokens expanded so e.g. "DB Lateral Raise" can meet
/// "Lateral Raise · Dumbbell" halfway on the token level.
String normalizeExerciseName(String name) {
  const expand = {'db': 'dumbbell', 'bb': 'barbell', 'bw': 'bodyweight'};
  return name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .split(' ')
      .map((w) => expand[w] ?? w)
      .join(' ');
}

class ExerciseLibrary {
  final List<LibraryExercise> home;
  final List<LibraryExercise> gym;
  final List<GymEquipment> equipmentCatalog;
  final Map<String, LibraryExercise> _byName;

  ExerciseLibrary(
      {required this.home, required this.gym, required this.equipmentCatalog})
      : _byName = {} {
    // Name-collision priority: gym entries beat home ones (they match this
    // app's lifts), except a home entry with an animation beats a static or
    // figure-less gym entry — a moving figure teaches more.
    for (final e in home) {
      _byName[normalizeExerciseName(e.name)] = e;
    }
    for (final e in gym) {
      final key = normalizeExerciseName(e.name);
      final existing = _byName[key];
      if (existing == null || existing.animation == null) {
        _byName[key] = e;
      }
    }
  }

  LibraryExercise? gymById(int id) {
    for (final e in gym) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Exact match on the normalized name — used so exercises the owner adds
  /// later pick up library info automatically when the names line up.
  LibraryExercise? findByName(String name) =>
      _byName[normalizeExerciseName(name)];

  /// Equipment groups in catalog order, for the my-equipment picker.
  Map<String, List<GymEquipment>> get equipmentByGroup {
    final sorted = [...equipmentCatalog]
      ..sort((a, b) => a.priority.compareTo(b.priority));
    final out = <String, List<GymEquipment>>{};
    for (final e in sorted) {
      out.putIfAbsent(e.group, () => []).add(e);
    }
    return out;
  }

  /// Gym exercises doable with [owned] equipment (empty selection = show
  /// everything, so the filter never hides the library before it's set up).
  List<LibraryExercise> availableGym(Set<String> owned) => owned.isEmpty
      ? gym
      : gym.where((e) => e.equipment.every(owned.contains)).toList();
}

class _RawLibrary {
  final String homeJson;
  final String gymJson;
  final String equipmentJson;
  final Set<String> imageIds;
  const _RawLibrary(
      this.homeJson, this.gymJson, this.equipmentJson, this.imageIds);
}

/// Top-level so it can run on a background isolate via [compute] — ~2 MB of
/// JSON shouldn't be parsed on the UI thread.
ExerciseLibrary _parseLibraries(_RawLibrary raw) {
  final home = (jsonDecode(raw.homeJson) as List)
      .whereType<Map<String, dynamic>>()
      .map(LibraryExercise.fromHomeMap)
      .toList();
  final gym = (jsonDecode(raw.gymJson) as List)
      .whereType<Map<String, dynamic>>()
      .map((m) => LibraryExercise.fromGymMap(m, imageIds: raw.imageIds))
      .toList();
  final equipment = (jsonDecode(raw.equipmentJson) as List)
      .whereType<Map<String, dynamic>>()
      .map(GymEquipment.fromMap)
      .toList();
  return ExerciseLibrary(home: home, gym: gym, equipmentCatalog: equipment);
}

/// Test seam: parse from strings without the asset bundle.
ExerciseLibrary parseExerciseLibraries({
  required String homeJson,
  required String gymJson,
  required String equipmentJson,
  required Set<String> imageIds,
}) =>
    _parseLibraries(_RawLibrary(homeJson, gymJson, equipmentJson, imageIds));

final exerciseLibraryProvider = FutureProvider<ExerciseLibrary>((ref) async {
  final home = await rootBundle.loadString('${_homeRoot}exercises.json');
  final gym = await rootBundle.loadString('${_gymRoot}exercises.json');
  final equipment = await rootBundle.loadString('${_gymRoot}equipment.json');
  // The asset manifest knows which of the gym exercises have a figure.
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final imageIds = manifest
      .listAssets()
      .where((a) => a.startsWith('${_gymRoot}images/'))
      .map((a) => a.split('/').last.replaceAll('.png', ''))
      .toSet();
  return compute(
      _parseLibraries, _RawLibrary(home, gym, equipment, imageIds));
});
