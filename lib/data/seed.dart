import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';
import 'db.dart';

/// Seeds the owner's setup (brief §9) on first run: equipment, the exercise
/// library, the 3-day full-body program, and a default profile.
class SeedService {
  final Db db;
  SeedService(this.db);

  Future<void> ensureSeeded() async {
    final prog = await db.programs.doc('main').get();
    if (prog.exists) {
      await _syncNewLibraryEntries();
      return;
    }

    final batch = db.fs.batch();
    batch.set(db.equipmentDoc, _equipment.toMap());
    for (final e in _exercises) {
      batch.set(db.exercises.doc(e.id), e.toMap());
    }
    batch.set(db.programs.doc('main'), _program.toMap());

    final profSnap = await db.profileDoc.get();
    if (!profSnap.exists) {
      batch.set(db.profileDoc, _defaultProfile().toMap());
    }
    await batch.commit();
  }

  /// Upserts exercises/equipment added to the seed after the first install
  /// (e.g. the ab power tower). Fills gaps only, apart from the narrow
  /// migrations below — anything the owner has edited stays as-is.
  Future<void> _syncNewLibraryEntries() async {
    final batch = db.fs.batch();
    var dirty = false;

    final have = (await db.exercises.get()).docs.map((d) => d.id).toSet();
    for (final e in _exercises) {
      if (have.contains(e.id)) continue;
      batch.set(db.exercises.doc(e.id), e.toMap());
      dirty = true;
    }

    final eqSnap = await db.equipmentDoc.get();
    final eq = eqSnap.exists && eqSnap.data() != null
        ? Equipment.fromMap(eqSnap.data()!)
        : const Equipment();
    final names = eq.items.map((i) => i.name).toSet();
    final added =
        _equipment.items.where((i) => !names.contains(i.name)).toList();
    if (added.isNotEmpty) {
      batch.set(db.equipmentDoc,
          eq.copyWith(items: [...eq.items, ...added]).toMap());
      dirty = true;
    }

    if (await _migrateLateralRaiseIncrement(batch)) dirty = true;

    if (dirty) await batch.commit();
  }

  /// The wall-mounted 1–10 kg pairs let lateral raises step in 1 kg instead of
  /// 2.5 kg, but the exercise doc already exists on an installed app, so the
  /// seed change above never reaches it. Repoint it here.
  ///
  /// Only fires while the increment is still the seeded 2.5 default — if the
  /// owner has tuned it, that edit wins and this leaves the doc alone.
  Future<bool> _migrateLateralRaiseIncrement(WriteBatch batch) async {
    final doc = db.exercises.doc('db_lateral_raise');
    final snap = await doc.get();
    final data = snap.data();
    if (data == null) return false; // not installed yet — the seed handles it
    final increment = (data['increment_kg'] as num?)?.toDouble() ?? 2.5;
    if (increment != 2.5) return false;
    batch.update(doc, {
      'increment_kg': 1,
      'equipment_ref': 'Fixed dumbbells 1–10 kg',
    });
    return true;
  }
}

/// Neutral placeholder profile — the user overwrites these in Settings on
/// first run. Deliberately generic so no real body data ships in the repo.
Profile _defaultProfile() => Profile(
      name: 'Lifter',
      heightCm: 175,
      weightKg: 75,
      goal: Goal.both,
      daysPerWeek: 3,
      units: 'kg',
      createdAt: DateTime.now(),
    );

const _equipment = Equipment(items: [
  EquipmentItem(name: 'Barbell', loadType: LoadType.barbell, incrementKg: 2.5),
  EquipmentItem(
      name: 'Adjustable dumbbells',
      loadType: LoadType.dumbbell,
      incrementKg: 2.5),
  // Wall-mounted fixed pairs, 1–10 kg. Worth its own entry because the 1 kg
  // step is the point: a 2.5 kg jump on a 12–15 rep lateral raise at 8 kg is
  // +31%, which stalls immediately.
  EquipmentItem(
      name: 'Fixed dumbbells 1–10 kg',
      loadType: LoadType.dumbbell,
      incrementKg: 1),
  EquipmentItem(name: 'Cable stack', loadType: LoadType.cable, incrementKg: 2.5),
  EquipmentItem(name: 'Leg machine', loadType: LoadType.machine, incrementKg: 2.5),
  EquipmentItem(
      name: 'Curl attachment', loadType: LoadType.machine, incrementKg: 2.5),
  EquipmentItem(name: 'Bodyweight', loadType: LoadType.bodyweight, incrementKg: 2.5),
  EquipmentItem(
      name: 'Ab power tower', loadType: LoadType.bodyweight, incrementKg: 2.5),
]);

const _exercises = <Exercise>[
  Exercise(
      id: 'squat',
      name: 'Squat',
      primaryMuscle: 'Quads',
      equipmentRef: 'Barbell',
      repRangeLow: 5,
      repRangeHigh: 6,
      loadType: LoadType.barbell),
  Exercise(
      id: 'seated_row',
      name: 'Seated Row',
      primaryMuscle: 'Back',
      equipmentRef: 'Cable stack',
      repRangeLow: 8,
      repRangeHigh: 8,
      loadType: LoadType.cable),
  Exercise(
      id: 'leg_ext_curl',
      name: 'Leg Extension / Curl',
      primaryMuscle: 'Quads / Hamstrings',
      equipmentRef: 'Leg machine',
      repRangeLow: 10,
      repRangeHigh: 12,
      loadType: LoadType.machine),
  Exercise(
      id: 'dips',
      name: 'Dips',
      primaryMuscle: 'Chest / Triceps',
      equipmentRef: 'Bodyweight',
      repRangeLow: 6,
      repRangeHigh: 8,
      loadType: LoadType.bodyweight,
      bodyweight: true),
  Exercise(
      id: 'iso_bicep_curl',
      name: 'Iso Bicep Curl',
      primaryMuscle: 'Biceps',
      equipmentRef: 'Curl attachment',
      repRangeLow: 10,
      repRangeHigh: 12,
      loadType: LoadType.machine),
  Exercise(
      id: 'roman_chair',
      name: 'Roman Chair',
      primaryMuscle: 'Core / Lower back',
      equipmentRef: 'Bodyweight',
      repRangeLow: 12,
      repRangeHigh: 15,
      loadType: LoadType.bodyweight,
      bodyweight: true),
  Exercise(
      id: 'bench_flat',
      name: 'Bench Press (Flat)',
      primaryMuscle: 'Chest',
      equipmentRef: 'Barbell',
      repRangeLow: 5,
      repRangeHigh: 6,
      loadType: LoadType.barbell),
  Exercise(
      id: 'lat_pulldown',
      name: 'Lat Pulldown',
      primaryMuscle: 'Back',
      equipmentRef: 'Cable stack',
      repRangeLow: 8,
      repRangeHigh: 8,
      loadType: LoadType.cable),
  Exercise(
      id: 'incline_db_press',
      name: 'Incline DB Press',
      primaryMuscle: 'Upper chest',
      equipmentRef: 'Adjustable dumbbells',
      repRangeLow: 8,
      repRangeHigh: 10,
      loadType: LoadType.dumbbell),
  Exercise(
      id: 'cable_fly_mid',
      name: 'Cable Fly (Mid)',
      primaryMuscle: 'Chest',
      equipmentRef: 'Cable stack',
      repRangeLow: 12,
      repRangeHigh: 15,
      loadType: LoadType.cable),
  Exercise(
      id: 'tricep_pulldown',
      name: 'Tricep Pulldown',
      primaryMuscle: 'Triceps',
      equipmentRef: 'Cable stack',
      repRangeLow: 10,
      repRangeHigh: 12,
      loadType: LoadType.cable),
  Exercise(
      id: 'deadlift',
      name: 'Deadlift',
      primaryMuscle: 'Posterior chain',
      equipmentRef: 'Barbell',
      repRangeLow: 5,
      repRangeHigh: 6,
      loadType: LoadType.barbell),
  Exercise(
      id: 'pullups',
      name: 'Pull-ups',
      primaryMuscle: 'Back',
      equipmentRef: 'Bodyweight',
      repRangeLow: 5,
      repRangeHigh: 8,
      loadType: LoadType.assisted,
      bodyweight: true),
  Exercise(
      id: 'db_row',
      name: 'DB Row',
      primaryMuscle: 'Back',
      equipmentRef: 'Adjustable dumbbells',
      repRangeLow: 8,
      repRangeHigh: 10,
      loadType: LoadType.dumbbell),
  Exercise(
      id: 'decline_bench',
      name: 'Decline Bench',
      primaryMuscle: 'Lower chest',
      equipmentRef: 'Barbell',
      repRangeLow: 10,
      repRangeHigh: 12,
      loadType: LoadType.barbell),
  Exercise(
      id: 'ab_tower_knee_raise',
      name: 'Knee Raise (Ab Tower)',
      primaryMuscle: 'Abs',
      equipmentRef: 'Ab power tower',
      repRangeLow: 10,
      repRangeHigh: 15,
      loadType: LoadType.bodyweight,
      bodyweight: true),
  Exercise(
      id: 'db_lateral_raise',
      name: 'DB Lateral Raise',
      primaryMuscle: 'Side delts',
      equipmentRef: 'Fixed dumbbells 1–10 kg',
      repRangeLow: 12,
      repRangeHigh: 15,
      incrementKg: 1,
      loadType: LoadType.dumbbell),
];

const _program = Program(
  id: 'main',
  name: '3-Day Full Body',
  rotation: ['A', 'B', 'A', 'C'],
  days: [
    ProgramDay(id: 'A', name: 'Workout A', focus: 'Lower emphasis', slots: [
      ProgramSlot(exerciseId: 'squat', sets: 4, repLow: 5, repHigh: 6),
      ProgramSlot(exerciseId: 'seated_row', sets: 3, repLow: 8, repHigh: 8),
      ProgramSlot(exerciseId: 'leg_ext_curl', sets: 3, repLow: 10, repHigh: 12),
      ProgramSlot(exerciseId: 'dips', sets: 3, repLow: 6, repHigh: 8),
      ProgramSlot(exerciseId: 'iso_bicep_curl', sets: 2, repLow: 10, repHigh: 12),
      ProgramSlot(exerciseId: 'roman_chair', sets: 2, repLow: 12, repHigh: 15),
    ]),
    ProgramDay(id: 'B', name: 'Workout B', focus: 'Upper emphasis', slots: [
      ProgramSlot(exerciseId: 'bench_flat', sets: 4, repLow: 5, repHigh: 6),
      ProgramSlot(exerciseId: 'lat_pulldown', sets: 3, repLow: 8, repHigh: 8),
      ProgramSlot(exerciseId: 'incline_db_press', sets: 3, repLow: 8, repHigh: 10),
      ProgramSlot(exerciseId: 'cable_fly_mid', sets: 3, repLow: 12, repHigh: 15),
      ProgramSlot(exerciseId: 'tricep_pulldown', sets: 3, repLow: 10, repHigh: 12),
      ProgramSlot(exerciseId: 'iso_bicep_curl', sets: 2, repLow: 10, repHigh: 12),
    ]),
    ProgramDay(id: 'C', name: 'Workout C', focus: 'Balanced', slots: [
      ProgramSlot(exerciseId: 'deadlift', sets: 3, repLow: 5, repHigh: 6),
      ProgramSlot(exerciseId: 'pullups', sets: 3, repLow: 5, repHigh: 8),
      ProgramSlot(exerciseId: 'db_row', sets: 3, repLow: 8, repHigh: 10),
      ProgramSlot(exerciseId: 'decline_bench', sets: 3, repLow: 10, repHigh: 12),
      ProgramSlot(exerciseId: 'db_lateral_raise', sets: 3, repLow: 12, repHigh: 15),
      ProgramSlot(exerciseId: 'roman_chair', sets: 2, repLow: 12, repHigh: 15),
    ]),
  ],
);
