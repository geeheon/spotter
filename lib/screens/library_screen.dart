import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/exercise_library.dart';
import '../models/models.dart';
import '../state/providers.dart';
import '../widgets/exercise_info_sheet.dart';

/// Browser for the bundled fit library (video-demo gym exercises), filtered
/// to what the owner's selected equipment allows. Tap a row for the full how-to sheet; the +
/// button copies the exercise into `users/{uid}/exercises` so it can be
/// swapped into workouts.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _search = TextEditingController();
  String _category = ''; // '' = all categories

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Chip labels: data names, shortened/anglicised where the raw ones read
  /// awkwardly in a chip.
  static const _categoryLabels = <String, String>{
    'Deltoids': 'Shoulders',
    'Gluteus': 'Glutes',
    'Functional workout': 'Functional',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final libAsync = ref.watch(exerciseLibraryProvider);
    final owned = ref.watch(ownedGymEquipmentProvider);
    final mine = ref.watch(exerciseMapProvider);
    final mineByName = {
      for (final e in mine.values) normalizeExerciseName(e.name): e
    };

    final lib = libAsync.value;
    List<LibraryExercise> shown = const [];
    var total = 0;
    var categories = const <String>[];
    if (lib != null) {
      final available = lib.availableFit(owned);
      total = available.length;
      final present = {for (final e in available) e.category};
      categories = fitCategoryOrder.where(present.contains).toList();
      final q = normalizeExerciseName(_search.text);
      shown = available
          .where((e) => _category.isEmpty || e.category == _category)
          .where((e) =>
              q.isEmpty || normalizeExerciseName(e.name).contains(q))
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Exercise library')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search exercises…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _search.clear()),
                      ),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
          ),
          if (categories.length > 1)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final c in ['', ...categories])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c.isEmpty
                            ? 'All'
                            : (_categoryLabels[c] ?? c)),
                        selected: _category == c,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                owned.isEmpty
                    ? '$total exercises — select your equipment in Settings to filter'
                    : '$total exercises available with your equipment',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: libAsync.isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: shown.length,
                    itemBuilder: (_, i) =>
                        _row(theme, shown[i], mineByName),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(ThemeData theme, LibraryExercise e,
      Map<String, Exercise> mineByName) {
    final mineEx = mineByName[normalizeExerciseName(e.name)];
    final muscles = [...e.primaryMuscles, ...e.secondaryMuscles].join(', ');
    return ListTile(
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(2),
        child: e.thumb == null
            ? Icon(Icons.fitness_center,
                size: 22, color: theme.colorScheme.onSurfaceVariant)
            : Image.asset(e.thumb!,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink()),
      ),
      title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        e.equipment.isEmpty ? muscles : '$muscles · ${e.equipment.join(', ')}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: mineEx == null
          ? IconButton(
              tooltip: 'Add to my exercises',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => _add(e),
            )
          : IconButton(
              tooltip: 'Remove from my exercises',
              icon: Icon(Icons.check_circle,
                  color: theme.colorScheme.primary),
              onPressed: () => _remove(mineEx),
            ),
      onTap: () => showLibraryInfoSheet(context, e),
    );
  }

  /// Copies a library exercise into the owner's Firestore exercise list.
  /// Write is deliberately unawaited (offline-safe).
  void _add(LibraryExercise e) {
    final exercise = exerciseFromLibrary(e);
    ref.read(dbProvider).exercises.doc(exercise.id).set(exercise.toMap());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${e.name} added to your exercises'),
        duration: const Duration(seconds: 2)));
  }

  /// Takes an exercise back out of the owner's list. Logged history keeps the
  /// id and heals if the exercise is re-added (ids derive from the name), but
  /// a program slot would break — those stay until the program drops them.
  void _remove(Exercise mine) {
    // While the program stream is still loading, "not found" and "not loaded
    // yet" look identical — block rather than let a fast tap after cold start
    // delete a programmed exercise.
    final programAsync = ref.read(programProvider);
    if (!programAsync.hasValue) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Still loading your program — try again in a moment.')));
      return;
    }
    final program = programAsync.value;
    final inProgram = program?.days
            .any((d) => d.slots.any((s) => s.exerciseId == mine.id)) ??
        false;
    if (inProgram) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              '${mine.name} is in your current program — swap it out of the '
              'program first.')));
      return;
    }
    // An unfinished workout may have swapped a slot to this exercise — its
    // sets are logging under this id right now.
    final swappedIn = (ref.read(workoutsProvider).value ?? const <Workout>[])
        .any((w) => !w.isFinished && w.swaps.containsValue(mine.id));
    if (swappedIn) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${mine.name} is being trained in an open workout — '
              'finish or discard it first.')));
      return;
    }
    ref.read(dbProvider).exercises.doc(mine.id).delete();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${mine.name} removed from your exercises'),
        duration: const Duration(seconds: 2)));
  }
}

/// Grouped multi-select for the owner's gym equipment, opened from Settings.
/// Saves to the equipment doc's `gym_items` and refreshes the provider.
Future<void> showEquipmentPickerSheet(
        BuildContext context, WidgetRef ref) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _EquipmentPicker(),
    );

class _EquipmentPicker extends ConsumerStatefulWidget {
  const _EquipmentPicker();

  @override
  ConsumerState<_EquipmentPicker> createState() => _EquipmentPickerState();
}

class _EquipmentPickerState extends ConsumerState<_EquipmentPicker> {
  Set<String>? _selected; // null until loaded from the equipment doc

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lib = ref.watch(exerciseLibraryProvider).value;
    final eq = ref.watch(equipmentProvider).value;
    if (lib == null || eq == null) {
      return const SizedBox(
          height: 300, child: Center(child: CircularProgressIndicator()));
    }
    final selected = _selected ??= expandGymItems(eq.gymItems);
    final available = lib.availableFit(selected).length;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (_, scroll) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              children: [
                Text('My equipment',
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  selected.isEmpty
                      ? 'Nothing selected — the library shows all exercises'
                      : '${selected.length} selected · $available exercises available',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                for (final entry in fitEquipmentGroups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 18, bottom: 4),
                    child: Text(entry.key.toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            letterSpacing: 1.2)),
                  ),
                  for (final item in entry.value)
                    CheckboxListTile(
                      value: selected.contains(item),
                      onChanged: (v) => setState(() => v == true
                          ? selected.add(item)
                          : selected.remove(item)),
                      controlAffinity: ListTileControlAffinity.trailing,
                      contentPadding: EdgeInsets.zero,
                      // A still of someone using the apparatus beats a name —
                      // half these machines are unrecognisable by label alone.
                      secondary: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        padding: const EdgeInsets.all(2),
                        child: _classThumb(lib, item) == null
                            ? Icon(Icons.fitness_center,
                                size: 22,
                                color: theme.colorScheme.onSurfaceVariant)
                            : Image.asset(_classThumb(lib, item)!,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink()),
                      ),
                      title: Text(_itemLabel(item)),
                      subtitle: _classDescriptions[item] == null
                          ? null
                          : Text(_classDescriptions[item]!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                    ),
                ],
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20,
                12 + MediaQuery.viewPaddingOf(context).bottom),
            child: FilledButton.icon(
              onPressed: () => _save(context),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save equipment'),
            ),
          ),
        ],
      ),
    );
  }

  void _save(BuildContext context) {
    final eq = ref.read(equipmentProvider).value ?? const Equipment();
    ref
        .read(dbProvider)
        .equipmentDoc
        .set(eq.copyWith(gymItems: (_selected ?? {}).toList()..sort()).toMap());
    ref.invalidate(equipmentProvider);
    Navigator.of(context).pop();
  }

  String _itemLabel(String name) => gymClassLabel(name);

  /// A representative exercise still per equipment class: the first exercise
  /// that needs exactly this one item, else the first that needs it at all.
  String? _classThumb(ExerciseLibrary lib, String item) {
    final cached = _thumbCache[item];
    if (cached != null) return cached;
    LibraryExercise? pick;
    for (final e in lib.fit) {
      if (e.equipment.length == 1 && e.equipment.single == item) {
        pick = e;
        break;
      }
      pick ??= e.equipment.contains(item) ? e : null;
    }
    return _thumbCache[item] = pick?.thumb;
  }

  final _thumbCache = <String, String?>{};

  static const _classDescriptions = <String, String>{
    'barbell':
        'Bar + plates. Also covers squat rack / power cage work — no separate rack option needed.',
    'leg extension machine':
        'Padded roller you kick up against — a bench leg-developer attachment counts.',
    'leg curl machine':
        'Seated, lying or standing hamstring curl — a bench leg-developer counts.',
    'row machine': 'Chest-supported or lever seated row station, or a T-bar.',
    'shoulder machine': 'Seated overhead press or lateral raise machine.',
    'arm machine': 'Preacher curl, triceps press or weighted dip machine.',
    'hip abduction machine': 'Seated or standing inner/outer thigh machine.',
    'glute machine': 'Kickback, glute bridge or hip thrust machine.',
    'squat machine': 'Belt squat or pendulum squat station.',
    'sled': 'Push/drag sled (prowler).',
    'cable':
        'Adjustable pulley with a weight stack — cable rows, flys, pushdowns. Count a rack amended with pulleys as this.',
    'smith machine': 'Barbell fixed on vertical rails.',
    'assisted machine': 'Counterweighted platform that helps pull-ups and dips.',
    'leg press': 'Sled you press away with your feet.',
    'hack squat machine': 'Angled shoulder-pad sled you squat on rails.',
    'cardio machine': 'Treadmill, bike, rower or elliptical.',
    'bench': 'Flat or adjustable weight bench.',
    'hyperextension bench': 'Angled pad for back extensions (roman chair).',
    "captain's chair": 'Upright frame with forearm pads for knee raises (ab tower).',
    'dip bars': 'Parallel bars at hip height.',
    'pull-up bar': 'Any overhead bar you can hang from.',
    'push-up bars': 'Low handles for push-ups.',
    'band': 'Elastic resistance bands, any strength.',
    'trx': 'Straps that hang from an anchor point.',
    'plyo box': 'Sturdy box or platform for jumps and step-ups.',
    'ankle weights': 'Strap-on wrist or ankle weights.',
  };
}
