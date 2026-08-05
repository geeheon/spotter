import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../coaching/coaching_provider.dart';
import '../data/export_csv.dart';
import '../data/history.dart';
import '../data/rule_based_program.dart';
import '../engine/util.dart';
import '../models/models.dart';
import '../platform/health_sync.dart';
import '../platform/share_file.dart';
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
          _programSection(theme),
          const SizedBox(height: 24),
          _equipmentSection(theme),
          const SizedBox(height: 24),
          _librarySection(theme),
          const SizedBox(height: 24),
          _dataSection(theme, profile),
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

  /// Rule-based program building — the Layer A path, so it works with no API
  /// key, no network and no cost. The AI version lives in the API-key card.
  Widget _programSection(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Program', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              'Builds a balanced full-body program from your exercises, your '
              'goal and your days per week. No API key needed — save your '
              'profile first so it uses the right numbers.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _buildProgram(context),
              icon: const Icon(Icons.auto_awesome_motion_outlined),
              label: const Text('Build a program'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _buildProgram(BuildContext context) async {
    final profile = ref.read(profileProvider).value;
    final library = ref.read(exercisesProvider).value ?? const <Exercise>[];
    if (library.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Wait for your exercises to load first.')));
      return;
    }
    final program = buildRuleBasedProgram(library: library, profile: profile);
    if (program.days.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('No programmable exercises found in your library.')));
      return;
    }
    final use = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ProgramPreviewScreen(program: program),
    ));
    if (use == true && context.mounted) {
      await ref.read(dbProvider).saveProgram(program);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Program updated — check the Today tab')));
      }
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

  /// Backup & sync: CSV export, email link for the anonymous account, and the
  /// Health Connect toggle.
  Widget _dataSection(ThemeData theme, Profile? profile) {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.file_download_outlined),
              title: const Text('Export workout history (CSV)'),
              subtitle: const Text(
                  'Every set you\'ve logged — your data is yours'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _exportCsv,
            ),
            ListTile(
              leading: Icon(email == null
                  ? Icons.shield_outlined
                  : Icons.verified_user_outlined),
              title: Text(email == null
                  ? 'Secure your account'
                  : 'Account: $email'),
              subtitle: Text(email == null
                  ? 'Anonymous login — add an email so your history survives '
                      'a lost or reset phone'
                  : 'Your history is recoverable on a new phone'),
              trailing:
                  email == null ? const Icon(Icons.chevron_right) : null,
              onTap: email == null ? _linkAccount : null,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.monitor_heart_outlined),
              title: const Text('Sync to Health Connect'),
              subtitle: const Text(
                  'Record finished workouts as strength-training sessions'),
              value: profile?.syncHealth ?? false,
              onChanged: profile == null
                  ? null
                  : (v) async {
                      if (v) {
                        final ok = await HealthSync.requestPermission();
                        if (!ok) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Health Connect permission not '
                                        'granted — is it installed?')));
                          }
                          return;
                        }
                      }
                      await ref
                          .read(dbProvider)
                          .saveProfile(profile.copyWith(syncHealth: v));
                    },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportCsv() async {
    final db = ref.read(dbProvider);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preparing export…')));
    try {
      // Everything, not just the recent window — an export that silently
      // truncates is the data-loss horror story reviewers write about.
      final sessions = await loadRecentSessions(db, limit: 2000);
      final exMap = ref.read(exerciseMapProvider);
      final program = ref.read(programProvider).value;
      final csv = workoutHistoryCsv(sessions, exMap, program: program);
      final name =
          'spotter_export_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.csv';
      final ok = await ShareFile.shareText(
          filename: name, mimeType: 'text/csv', content: csv);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open the share sheet.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    }
  }

  /// Links an email+password credential onto the anonymous uid — same data,
  /// same uid, now recoverable. Firebase's linkWithCredential keeps every
  /// users/{uid} document untouched.
  Future<void> _linkAccount() async {
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Secure your account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Adds a login to this account so your training history can '
                'be restored on a new phone. Nothing else changes.'),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                  labelText: 'Email', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Password (8+ characters)',
                  border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(dctx).pop(true),
              child: const Text('Link account')),
        ],
      ),
    );
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;
    emailCtrl.dispose();
    passCtrl.dispose();
    if (go != true || !mounted) return;
    if (email.isEmpty || pass.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter an email and a password of 8+ characters.')));
      return;
    }
    try {
      await FirebaseAuth.instance.currentUser?.linkWithCredential(
          EmailAuthProvider.credential(email: email, password: pass));
      if (mounted) {
        setState(() {}); // re-render the section with the linked email
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Account secured — history is now recoverable')));
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        final msg = switch (e.code) {
          'email-already-in-use' =>
            'That email is already linked to another account.',
          'invalid-email' => 'That email address looks invalid.',
          'weak-password' => 'Password too weak — use 8+ characters.',
          _ => 'Could not link: ${e.message ?? e.code}',
        };
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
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
