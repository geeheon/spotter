import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coaching/coaching_provider.dart';
import '../engine/util.dart';
import '../models/models.dart';
import '../platform/speaker.dart';
import '../state/coaching_providers.dart';
import '../state/providers.dart';
import '../version.dart';
import 'library_screen.dart';
import 'program_preview_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _loaded = false;
  final _name = TextEditingController();
  String _sex = '';
  Goal _goal = Goal.both;
  int _days = 3;
  double _weight = 75;
  int _height = 175;
  bool _speakCues = true;

  final _apiKeyCtrl = TextEditingController();
  bool _keyLoaded = false;
  bool _obscureKey = true;

  void _loadFrom(Profile p) {
    _name.text = p.name;
    _sex = p.sex;
    _goal = p.goal;
    _days = p.daysPerWeek;
    _weight = p.weightKg ?? 75;
    _height = p.heightCm ?? 175;
    _speakCues = p.speakCues;
    _loaded = true;
  }

  @override
  void dispose() {
    _name.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider).value;
    if (profile != null && !_loaded) _loadFrom(profile);

    final apiKeyAsync = ref.watch(apiKeyProvider);
    final savedKey = apiKeyAsync.value;
    if (!_keyLoaded && apiKeyAsync.hasValue) {
      _apiKeyCtrl.text = savedKey ?? '';
      _keyLoaded = true;
    }

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text('Settings', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          Text('Profile', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
                labelText: 'Name', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          Text('Sex', style: theme.textTheme.bodyLarge),
          const SizedBox(height: 6),
          // Feeds the AI program generator and coaching context.
          Wrap(
            spacing: 8,
            children: [
              for (final (value, label) in [
                ('female', 'Female'),
                ('male', 'Male'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _sex == value,
                  onSelected: (v) =>
                      setState(() => _sex = v ? value : ''),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Goal', style: theme.textTheme.bodyLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: Goal.values
                .map((g) => ChoiceChip(
                      label: Text(goalLabel(g)),
                      selected: _goal == g,
                      onSelected: (_) => setState(() => _goal = g),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          _stepperRow(theme, 'Days / week', '$_days',
              () => setState(() => _days = (_days - 1).clamp(1, 7)),
              () => setState(() => _days = (_days + 1).clamp(1, 7))),
          _stepperRow(theme, 'Body weight (kg)', fmtKg(_weight),
              () => setState(() => _weight = (_weight - 0.5).clamp(30, 300)),
              () => setState(() => _weight = (_weight + 0.5).clamp(30, 300))),
          _stepperRow(theme, 'Height (cm)', '$_height',
              () => setState(() => _height = (_height - 1).clamp(100, 250)),
              () => setState(() => _height = (_height + 1).clamp(100, 250))),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            // Persisted immediately rather than on "Save profile": the coach
            // reads the stored profile, so an unsaved switch would show one
            // state while the workout behaved the other way.
            value: profile?.speakCues ?? _speakCues,
            onChanged: profile == null
                ? null
                : (v) {
                    setState(() => _speakCues = v);
                    ref
                        .read(dbProvider)
                        .saveProfile(profile.copyWith(speakCues: v));
                    if (v) {
                      Speaker.speak('Spotter will call your sets out loud.');
                    } else {
                      Speaker.stop();
                    }
                  },
            title: const Text('Speak coaching cues'),
            subtitle: Text(
              'Reads the coach line aloud between sets, so your phone can stay '
              'on the floor. Works without an API key.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: profile == null ? null : () => _save(context, profile),
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save profile'),
          ),
          const SizedBox(height: 24),
          _equipmentSection(theme),
          const SizedBox(height: 24),
          _librarySection(theme),
          const SizedBox(height: 24),
          _apiKeySection(theme, savedKey),
          const SizedBox(height: 16),
          Center(
            child: Text(
                'Spotter $appVersionLabel · Firebase project spotter-f669f',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }

  Future<void> _save(BuildContext context, Profile current) async {
    final updated = current.copyWith(
      name: _name.text.trim().isEmpty ? current.name : _name.text.trim(),
      sex: _sex,
      goal: _goal,
      daysPerWeek: _days,
      weightKg: _weight,
      heightCm: _height,
      speakCues: _speakCues,
    );
    await ref.read(dbProvider).saveProfile(updated);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved')));
    }
  }

  Widget _apiKeySection(ThemeData theme, String? savedKey) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_outlined,
                    size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('AI coaching (optional)',
                    style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Spotter works fully offline as a logger and rule-based coach. Add a '
              'DeepSeek API key to unlock AI weekly reports and free-form Q&A. Your '
              'key is stored encrypted on this device and is sent only to DeepSeek '
              '(whose servers may be located in China) on your own requests.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _apiKeyCtrl,
              obscureText: _obscureKey,
              decoration: InputDecoration(
                labelText: 'DeepSeek API key',
                hintText: 'sk-…',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscureKey
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saveKey,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save key'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                    onPressed: _clearKey, child: const Text('Clear')),
              ],
            ),
            if (savedKey != null && savedKey.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline,
                        size: 16, color: theme.colorScheme.primary),
                    const SizedBox(width: 6),
                    Text('Key saved — AI coaching enabled',
                        style: theme.textTheme.labelMedium
                            ?.copyWith(color: theme.colorScheme.primary)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _generateProgram(context),
                icon: const Icon(Icons.auto_fix_high_outlined),
                label: const Text('Generate a tailored program'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _saveKey() async {
    final key = _apiKeyCtrl.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Paste your DeepSeek key first (starts with sk-).')));
      return;
    }
    await ref.read(apiKeyStoreProvider).write(key);
    ref.invalidate(apiKeyProvider);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('API key saved')));
    }
  }

  Future<void> _clearKey() async {
    await ref.read(apiKeyStoreProvider).clear();
    _apiKeyCtrl.clear();
    ref.invalidate(apiKeyProvider);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('API key cleared')));
    }
  }

  Future<void> _generateProgram(BuildContext context) async {
    final provider = ref.read(coachingProvider);
    final profile = ref.read(profileProvider).value;
    final library = ref.read(exercisesProvider).value ?? const <Exercise>[];
    if (provider == null || profile == null || library.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Add a key and wait for data to load first.')));
      return;
    }
    // Track whether the dialog is still up: the system back button can dismiss
    // it despite barrierDismissible, and popping again would pop the screen.
    var dialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    ).then((_) => dialogOpen = false);
    GeneratedProgram? gen;
    String? error;
    try {
      gen = await provider.generateProgram(ProgramRequest(
          profile: profile,
          library: library,
          equipment: ref.read(ownedGymEquipmentProvider).toList()..sort()));
    } catch (e) {
      error = '$e';
    }
    if (!context.mounted) return;
    if (dialogOpen) Navigator.of(context).pop(); // dismiss loading dialog
    if (gen == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error ?? 'Could not generate a program — try again.')));
      return;
    }
    final use = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ProgramPreviewScreen(
          program: gen!.program, costLabel: gen.cost?.label),
    ));
    if (use == true && context.mounted) {
      await ref.read(dbProvider).saveProgram(gen.program);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Program updated — check the Today tab')));
      }
    }
  }

  Widget _equipmentSection(ThemeData theme) {
    // Provider-backed: the old per-build FutureBuilder re-fetched from
    // Firestore and flashed a placeholder on every stepper tap.
    final eqAsync = ref.watch(equipmentProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Equipment', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            switch (eqAsync) {
              AsyncValue(value: final Equipment eq) when eq.items.isNotEmpty =>
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: eq.items
                      .map((i) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Text(
                                '•  ${i.name} · ${fmtKg(i.incrementKg)} kg steps',
                                style: theme.textTheme.bodyMedium),
                          ))
                      .toList(),
                ),
              AsyncValue(hasValue: true) => Text('No equipment seeded.',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              _ => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('…')),
            },
          ],
        ),
      ),
    );
  }

  Widget _librarySection(ThemeData theme) {
    final owned = ref.watch(ownedGymEquipmentProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.handyman_outlined),
              title: const Text('My gym equipment'),
              subtitle: Text(owned.isEmpty
                  ? 'Not set — library shows everything'
                  : '${owned.length} selected'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showEquipmentPickerSheet(context, ref),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Exercise library'),
              subtitle:
                  const Text('Browse and add exercises for your equipment'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const LibraryScreen())),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepperRow(ThemeData theme, String label, String value,
      VoidCallback minus, VoidCallback plus) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
          IconButton.filledTonal(
              onPressed: minus, icon: const Icon(Icons.remove)),
          SizedBox(
              width: 56,
              child: Text(value,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600))),
          IconButton.filledTonal(onPressed: plus, icon: const Icon(Icons.add)),
        ],
      ),
    );
  }
}
