import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/exercise_library.dart';
import '../models/models.dart';
import '../state/providers.dart';
import '../widgets/exercise_info_sheet.dart';

/// Browser for the bundled gym library, filtered to what the owner's
/// selected equipment allows. Tap a row for the full how-to sheet; the +
/// button copies the exercise into `users/{uid}/exercises` so it can be
/// swapped into workouts.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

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
    if (lib != null) {
      final available = lib.availableGym(owned);
      total = available.length;
      final q = normalizeExerciseName(_search.text);
      shown = q.isEmpty
          ? available
          : available
              .where((e) => normalizeExerciseName(e.name).contains(q))
              .toList();
      shown = [...shown]..sort((a, b) => a.name.compareTo(b.name));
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
    final added = mineByName.containsKey(normalizeExerciseName(e.name));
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
        child: e.image == null
            ? Icon(Icons.fitness_center,
                size: 22, color: theme.colorScheme.onSurfaceVariant)
            : Image.asset(e.image!,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink()),
      ),
      title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        e.equipment.isEmpty ? muscles : '$muscles · ${e.equipment.join(', ')}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: added
          ? Icon(Icons.check_circle_outline,
              color: theme.colorScheme.primary)
          : IconButton(
              tooltip: 'Add to my exercises',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => _add(e),
            ),
      onTap: () => showLibraryInfoSheet(context, e),
    );
  }

  /// Copies a library exercise into the owner's Firestore exercise list with
  /// sensible defaults (8–12 reps, 2.5 kg steps) — editable later like any
  /// seeded exercise. Write is deliberately unawaited (offline-safe).
  void _add(LibraryExercise e) {
    final id = normalizeExerciseName(e.name).replaceAll(' ', '_');
    final exercise = Exercise(
      id: id,
      name: e.name,
      primaryMuscle: e.primaryMuscles.join(' / '),
      equipmentRef: e.equipment.isEmpty ? 'Bodyweight' : e.equipment.first,
      repRangeLow: 8,
      repRangeHigh: 12,
      loadType: _loadTypeFor(e.equipment),
      bodyweight: e.equipment.isEmpty ||
          e.equipment.every((q) =>
              q.contains('Bar') || q.contains('Chair') || q.contains('Bench')),
    );
    ref.read(dbProvider).exercises.doc(id).set(exercise.toMap());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${e.name} added to your exercises'),
        duration: const Duration(seconds: 2)));
  }

  LoadType _loadTypeFor(List<String> equipment) {
    final all = equipment.join(' ').toLowerCase();
    if (all.isEmpty) return LoadType.bodyweight;
    if (all.contains('barbell') || all.contains('smith')) {
      return LoadType.barbell;
    }
    if (all.contains('dumbbell') || all.contains('kettlebell')) {
      return LoadType.dumbbell;
    }
    if (all.contains('cable')) return LoadType.cable;
    if (all.contains('pull-up bar') ||
        all.contains('dip machine') ||
        all.contains("captain's chair") ||
        all.contains('hyperextension')) {
      return LoadType.bodyweight;
    }
    return LoadType.machine;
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
    final selected = _selected ??= eq.gymItems.toSet();
    final groups = lib.equipmentByGroup;
    final available = lib.availableGym(selected).length;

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
                for (final entry in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 18, bottom: 8),
                    child: Text(_groupLabel(entry.key).toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            letterSpacing: 1.2)),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final item in entry.value)
                        FilterChip(
                          label: Text(_itemLabel(item.name)),
                          selected: selected.contains(item.name),
                          onSelected: (v) => setState(() => v
                              ? selected.add(item.name)
                              : selected.remove(item.name)),
                        ),
                    ],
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

  String _groupLabel(String group) => switch (group) {
        'Bar&Benches' => 'Bars & benches',
        _ => group,
      };

  /// Some catalog names are lowercase ("dumbbell", "leg curl machine").
  String _itemLabel(String name) => name[0] == name[0].toUpperCase()
      ? name
      : name
          .split(' ')
          .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
          .join(' ');
}
