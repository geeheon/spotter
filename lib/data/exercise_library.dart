import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';

/// Bundled reference libraries — read-only asset data, nothing here touches
/// Firestore. Loaded lazily the first time something needs them, then cached
/// by the provider for the app's lifetime.
///
/// Two sources share the [LibraryExercise] shape:
/// - assets/library/  — 845 home/bodyweight exercises: instructions, muscle-map
///   overlay images, 365 Lottie animations.
/// - assets/fitlib/   — 787 gym exercises with real video demonstrations,
///   step-by-step execution, form warnings, percentage-weighted muscle data
///   and equipment classes (prepared by tools/prepare_fitlib.py). Drives the
///   my-equipment availability filter.

const _homeRoot = 'assets/library/';
const _fitRoot = 'assets/fitlib/';

class LibraryMistake {
  final String title;
  final String detail;
  const LibraryMistake({required this.title, required this.detail});
}

/// One muscle's share of the work, e.g. ("Latissimus Dorsi", 100).
class MuscleShare {
  final String name;
  final String group;
  final int pct;
  const MuscleShare({required this.name, required this.group, required this.pct});
}

enum LibrarySource { home, fit }

class LibraryExercise {
  final LibrarySource source;
  final int id;
  final String name;

  /// Fit source: body-area/type bucket ("Chest", "Legs", "Cardio", …) —
  /// drives the library's category filter chips.
  final String category;

  /// Home: instruction prose. Fit: the descriptive intro paragraph.
  final String instructions;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;

  /// Fit source: full weighted muscle engagement, descending.
  final List<MuscleShare> muscleShares;

  /// Home source: full asset paths, base body figure first, then overlays.
  final List<String> muscleMapLayers;

  /// Fit source: numbered execution steps.
  final List<String> steps;
  final List<String> formTips;

  /// Fit source: form warnings ("watch out for" bullets).
  final List<String> warnings;

  /// Fit source: required equipment classes (empty = bodyweight).
  final List<String> equipment;
  final List<String> breathing;
  final List<LibraryMistake> commonMistakes;

  /// Home source: full asset path of the Lottie animation, when one exists.
  final String? animation;

  /// Fit source: looping demo video + list thumbnail asset paths.
  final String? video;
  final String? thumb;
  final List<int> alternatives;

  const LibraryExercise({
    required this.source,
    required this.id,
    required this.name,
    this.category = '',
    required this.instructions,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    this.muscleShares = const [],
    this.muscleMapLayers = const [],
    this.steps = const [],
    this.formTips = const [],
    this.warnings = const [],
    this.equipment = const [],
    this.breathing = const [],
    this.commonMistakes = const [],
    this.animation,
    this.video,
    this.thumb,
    this.alternatives = const [],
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
      commonMistakes: (m['common_mistakes'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((x) => LibraryMistake(
                title: x['title'] as String? ?? '',
                detail: x['detail'] as String? ?? '',
              ))
          .toList(),
      animation: anim == null ? null : _homeRoot + anim,
    );
  }

  /// Parses tools/prepare_fitlib.py output: {id, name, category, description,
  /// steps, warnings, muscles: [{name, group, pct}], equipment, location,
  /// alternatives}.
  factory LibraryExercise.fromFitMap(Map<String, dynamic> m) {
    final id = (m['id'] as num?)?.toInt() ?? -1;
    final shares = (m['muscles'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map((x) => MuscleShare(
              name: x['name'] as String? ?? '',
              group: x['group'] as String? ?? '',
              pct: (x['pct'] as num?)?.toInt() ?? 0,
            ))
        .toList();

    return LibraryExercise(
      source: LibrarySource.fit,
      id: id,
      name: m['name'] as String? ?? '',
      category: m['category'] as String? ?? '',
      instructions: m['description'] as String? ?? '',
      primaryMuscles: [for (final s in shares.where((s) => s.pct >= 50)) s.name],
      secondaryMuscles: [
        for (final s in shares.where((s) => s.pct < 50)) s.name
      ],
      muscleShares: shares,
      steps: _strings(m['steps']),
      warnings: _strings(m['warnings']),
      equipment: _strings(m['equipment']),
      alternatives: (m['alternatives'] as List? ?? const [])
          .whereType<num>()
          .map((n) => n.toInt())
          .toList(),
      video: '${_fitRoot}videos/$id.mp4',
      thumb: '${_fitRoot}thumbs/$id.webp',
    );
  }

  static List<String> _strings(dynamic v) =>
      v is List ? v.whereType<String>().toList() : const [];
}

/// Equipment classes the fit library resolves to, grouped for the picker.
/// Class names must match tools/prepare_fitlib.py output exactly.
const fitEquipmentGroups = <String, List<String>>{
  'Free weights': ['barbell', 'dumbbell', 'kettlebell', 'ankle weights'],
  'Machines & stations': [
    'cable',
    'smith machine',
    'leg press',
    'hack squat machine',
    'assisted machine',
    'cardio machine',
  ],
  'Weight machines': machineSubclasses,
  'Bars & benches': [
    'pull-up bar',
    'dip bars',
    "captain's chair",
    'bench',
    'hyperextension bench',
    'push-up bars',
  ],
  'Accessories': [
    'band',
    'trx',
    'medicine ball',
    'stability ball',
    'plyo box',
    'jump rope',
    'ab wheel',
    'battle ropes',
    'bosu',
    'sled',
    'sledgehammer',
    'hand gripper',
    'bicycle',
  ],
};

/// Per-machine classes that replaced the old generic "machine" class
/// (tools/prepare_fitlib.py MACHINE_SUBTYPES). Order = picker order.
const machineSubclasses = <String>[
  'chest press machine',
  'fly machine',
  'row machine',
  'lat pulldown machine',
  'shoulder machine',
  'arm machine',
  'leg extension machine',
  'leg curl machine',
  'calf machine',
  'hip abduction machine',
  'glute machine',
  'ab machine',
  'back extension machine',
  'squat machine',
];

/// Saved equipment selections from before the machine split may contain the
/// legacy 'machine' class; expand it so those users keep seeing everything
/// they used to until they re-save the picker.
Set<String> expandGymItems(Iterable<String> raw) {
  final out = raw.toSet();
  if (out.remove('machine')) out.addAll(machineSubclasses);
  return out;
}

/// Friendlier wording for the class names that are cryptic on their own;
/// anything unlisted is just shown capitalized.
const _gymClassLabels = <String, String>{
  'cable': 'Cable machine / pulley',
  'assisted machine': 'Assisted pull-up / dip machine',
  'trx': 'TRX / suspension straps',
  'smith machine': 'Smith machine (guided bar)',
  'bosu': 'Bosu balance trainer',
  'fly machine': 'Pec deck / fly machine',
  'row machine': 'Row machine (seated / T-bar)',
  'shoulder machine': 'Shoulder press machine',
  'arm machine': 'Arm machine (curl / dips)',
  'calf machine': 'Calf raise machine',
  'hip abduction machine': 'Hip abduction / adduction machine',
  'glute machine': 'Glute machine (kickback / thrust)',
  'ab machine': 'Ab crunch machine',
  'back extension machine': 'Back extension machine (seated)',
  'squat machine': 'Squat machine (belt / pendulum)',
};

String gymClassLabel(String cls) {
  final l = _gymClassLabels[cls] ?? cls;
  return l[0].toUpperCase() + l.substring(1);
}

/// Rigs you load with bodyweight only — used to pick a default load type when
/// a library exercise is copied into the owner's exercise list.
const _bodyweightRigs = {
  'pull-up bar', 'dip bars', "captain's chair", 'bench',
  'hyperextension bench', 'push-up bars', 'plyo box',
};

LoadType _loadTypeForEquipment(List<String> equipment) {
  if (equipment.isEmpty || equipment.every(_bodyweightRigs.contains)) {
    return LoadType.bodyweight;
  }
  if (equipment.contains('barbell') || equipment.contains('smith machine')) {
    return LoadType.barbell;
  }
  if (equipment.contains('dumbbell') || equipment.contains('kettlebell')) {
    return LoadType.dumbbell;
  }
  if (equipment.contains('cable')) return LoadType.cable;
  return LoadType.machine;
}

/// Copies a library exercise into the owner's exercise shape with sensible
/// defaults (8–12 reps, 2.5 kg steps) — editable later like any seeded one.
Exercise exerciseFromLibrary(LibraryExercise e) {
  final id = normalizeExerciseName(e.name).replaceAll(' ', '_');
  return Exercise(
    id: id,
    name: e.name,
    primaryMuscle: e.primaryMuscles.join(' / '),
    equipmentRef: e.equipment.isEmpty ? 'Bodyweight' : e.equipment.first,
    repRangeLow: 8,
    repRangeHigh: 12,
    loadType: _loadTypeForEquipment(e.equipment),
    bodyweight:
        e.equipment.isEmpty || e.equipment.every(_bodyweightRigs.contains),
    cardio: e.category == 'Cardio',
  );
}

/// Fit-library categories in picker order (body areas first, then the
/// non-lifting buckets). Categories absent from the current filter simply
/// don't render a chip.
const fitCategoryOrder = <String>[
  'Chest',
  'Back',
  'Deltoids',
  'Biceps',
  'Triceps',
  'Forearm',
  'Abs',
  'Legs',
  'Gluteus',
  'Cardio',
  'Functional workout',
  'Stretching',
];

/// Collapses a name for lookup: lowercase, alphanumeric words only, with a
/// few gym-shorthand tokens expanded so e.g. "DB Lateral Raise" can meet
/// "Dumbbell lateral raises" halfway on the token level.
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
  final List<LibraryExercise> fit;
  final Map<String, LibraryExercise> _byName;
  final Map<int, LibraryExercise> _fitById;

  ExerciseLibrary({required this.home, required this.fit})
      : _byName = {},
        _fitById = {for (final e in fit) e.id: e} {
    // Name-collision priority: fit entries (real video) beat home ones.
    for (final e in home) {
      _byName[normalizeExerciseName(e.name)] = e;
    }
    for (final e in fit) {
      _byName[normalizeExerciseName(e.name)] = e;
    }
  }

  LibraryExercise? fitById(int id) => _fitById[id];

  /// Exact match on the normalized name — used so exercises the owner adds
  /// later pick up library info automatically when the names line up.
  LibraryExercise? findByName(String name) =>
      _byName[normalizeExerciseName(name)];

  /// Fit exercises doable with [owned] equipment (empty selection = show
  /// everything, so the filter never hides the library before it's set up).
  List<LibraryExercise> availableFit(Set<String> owned) => owned.isEmpty
      ? fit
      : fit.where((e) => e.equipment.every(owned.contains)).toList();
}

class _RawLibrary {
  final String homeJson;
  final String fitJson;
  const _RawLibrary(this.homeJson, this.fitJson);
}

/// Top-level so it can run on a background isolate via [compute] — ~3 MB of
/// JSON shouldn't be parsed on the UI thread.
ExerciseLibrary _parseLibraries(_RawLibrary raw) {
  final home = (jsonDecode(raw.homeJson) as List)
      .whereType<Map<String, dynamic>>()
      .map(LibraryExercise.fromHomeMap)
      .toList();
  final fit = (jsonDecode(raw.fitJson) as List)
      .whereType<Map<String, dynamic>>()
      .map(LibraryExercise.fromFitMap)
      .toList();
  return ExerciseLibrary(home: home, fit: fit);
}

/// Test seam: parse from strings without the asset bundle.
ExerciseLibrary parseExerciseLibraries({
  required String homeJson,
  required String fitJson,
}) =>
    _parseLibraries(_RawLibrary(homeJson, fitJson));

final exerciseLibraryProvider = FutureProvider<ExerciseLibrary>((ref) async {
  final home = await rootBundle.loadString('${_homeRoot}exercises.json');
  final fit = await rootBundle.loadString('${_fitRoot}exercises.json');
  return compute(_parseLibraries, _RawLibrary(home, fit));
});
