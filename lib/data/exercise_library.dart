import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bundled reference library: 845 exercises with instructions, coaching notes,
/// muscle-map images and Lottie animations (assets/library/). Read-only asset
/// data — nothing here touches Firestore. Loaded lazily the first time an
/// info sheet needs it, then cached by the provider for the app's lifetime.

const _assetRoot = 'assets/library/';

class LibraryMistake {
  final String title;
  final String detail;
  const LibraryMistake({required this.title, required this.detail});
}

class LibraryExercise {
  final int id;
  final String name;
  final String instructions;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;

  /// Full asset paths, base body figure first, then per-muscle overlays.
  final List<String> muscleMapLayers;
  final List<String> formTips;
  final List<String> equipment;
  final List<String> breathing;
  final List<LibraryMistake> commonMistakes;

  /// Full asset path of the Lottie animation, when this exercise has one.
  final String? animation;
  final String? demoVideo;

  const LibraryExercise({
    required this.id,
    required this.name,
    required this.instructions,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.muscleMapLayers,
    required this.formTips,
    required this.equipment,
    required this.breathing,
    required this.commonMistakes,
    this.animation,
    this.demoVideo,
  });

  factory LibraryExercise.fromMap(Map<String, dynamic> m) {
    List<String> strings(dynamic v) =>
        v is List ? v.whereType<String>().toList() : const [];

    final focus = m['focus'] as Map<String, dynamic>? ?? const {};
    final map = m['muscle_map'] as Map<String, dynamic>? ?? const {};
    final layers = <String>[
      if (map['base'] is String) _assetRoot + (map['base'] as String),
      ...strings(map['overlays']).map((p) => _assetRoot + p),
    ];
    final anim = m['animation'] as String?;

    return LibraryExercise(
      id: (m['id'] as num?)?.toInt() ?? -1,
      name: m['name'] as String? ?? '',
      instructions: m['instructions'] as String? ?? '',
      primaryMuscles: strings(focus['primary']),
      secondaryMuscles: strings(focus['secondary']),
      muscleMapLayers: layers,
      formTips: strings(m['form_tips']),
      equipment: strings(m['equipment']),
      breathing: strings(m['breathing']),
      commonMistakes: (m['common_mistakes'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((x) => LibraryMistake(
                title: x['title'] as String? ?? '',
                detail: x['detail'] as String? ?? '',
              ))
          .toList(),
      animation: anim == null ? null : _assetRoot + anim,
      demoVideo: m['demo_video'] as String?,
    );
  }
}

/// Collapses a name for lookup: lowercase, alphanumeric words only, with a
/// few gym-shorthand tokens expanded so e.g. "DB Lateral Raise" can meet
/// "DUMBBELL SIDE LATERAL RAISE" halfway on the token level.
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
  final List<LibraryExercise> all;
  final Map<int, LibraryExercise> byId;
  final Map<String, LibraryExercise> _byName;

  ExerciseLibrary(this.all)
      : byId = {for (final e in all) e.id: e},
        _byName = {for (final e in all) normalizeExerciseName(e.name): e};

  /// Exact match on the normalized name — used so exercises the owner adds
  /// later pick up library info automatically when the names line up.
  LibraryExercise? findByName(String name) =>
      _byName[normalizeExerciseName(name)];
}

/// Top-level so it can run on a background isolate via [compute] — the file
/// is ~1.4 MB of JSON and shouldn't be parsed on the UI thread.
ExerciseLibrary parseExerciseLibrary(String jsonStr) {
  final raw = jsonDecode(jsonStr) as List;
  return ExerciseLibrary(raw
      .whereType<Map<String, dynamic>>()
      .map(LibraryExercise.fromMap)
      .toList());
}

final exerciseLibraryProvider = FutureProvider<ExerciseLibrary>((ref) async {
  final jsonStr = await rootBundle.loadString('${_assetRoot}exercises.json');
  return compute(parseExerciseLibrary, jsonStr);
});
