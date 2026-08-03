import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../coaching/set_cue.dart';
import '../platform/health_sync.dart';
import '../platform/notify.dart';
import '../data/cooldown_stretches.dart';
import '../data/exercise_cues.dart';
import '../data/exercise_library.dart';
import '../widgets/exercise_info_sheet.dart';
import '../data/history.dart';
import '../engine/engine.dart';
import '../models/models.dart';
import '../platform/screen_awake.dart';
import '../platform/speaker.dart';
import '../state/coaching_providers.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../voice/set_parser.dart';
import '../voice/voice_capture_sheet.dart';
import '../voice/voice_service.dart';
import '../widgets/log_set_sheet.dart';
import '../widgets/workout_summary_sheet.dart';

class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  final String workoutId;
  final String dayId;
  const ActiveWorkoutScreen(
      {super.key, required this.workoutId, required this.dayId});

  @override
  ConsumerState<ActiveWorkoutScreen> createState() =>
      _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends ConsumerState<ActiveWorkoutScreen>
    with WidgetsBindingObserver {
  String? _currentExerciseId; // manual override; cleared once that slot fills
  Timer? _ticker;

  /// Big-display layout for casting to a TV: huge type, dark background,
  /// same state and logging actions as the normal layout.
  bool _tvMode = false;
  late final DateTime _openedAt = DateTime.now();
  final VoiceService _voice = VoiceService();

  // Live AI coach line (only when a key is present).
  String? _coachLine;
  String? _coachForExercise;
  bool _coachLoading = false;
  int _coachSeq = 0;

  // Rest cue: id of the set whose rest window we already buzzed for.
  String? _restCuedSetId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ScreenAwake.enable();
    // Ask once up front so the backgrounded rest alert can actually post.
    Notify.requestPermission();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _maybeRestCue();
      setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back in the app — the pending "rest done" notification is now noise.
    if (state == AppLifecycleState.resumed) Notify.cancel();
  }

  /// Vibrates + chimes once when rest crosses into the goal's target window,
  /// so the phone can stay in a pocket between sets. Only fires on the
  /// transition — resuming a stale screen stays silent. If the app is
  /// backgrounded, a notification carries the cue instead.
  void _maybeRestCue() {
    final sets = ref.read(setsProvider(widget.workoutId)).value;
    if (sets == null || sets.isEmpty) return;
    final last = sets.last;
    if (_restCuedSetId == last.id) return;
    // No "go" buzz once the session is over. Must honour skips and swaps the
    // same way build's slotDone does, or a skipped slot keeps the guard from
    // ever tripping and the phone buzzes after the genuinely last set.
    final program = ref.read(programProvider).value;
    final day = program?.dayById(widget.dayId) ??
        (program != null && program.days.isNotEmpty
            ? program.days.first
            : null);
    final w = _workout;
    if (day != null &&
        day.slots.every((s) {
          if (w?.skipped.contains(s.exerciseId) ?? false) return true;
          final id = w?.effectiveExerciseId(s.exerciseId) ?? s.exerciseId;
          return sets
                  .where((x) => x.exerciseId == id && !x.isWarmup)
                  .length >=
              s.sets;
        })) {
      _restCuedSetId = last.id;
      return;
    }
    // Mid-superset there is no rest window — you're meant to be moving to the
    // partner exercise, not waiting for a buzz.
    if (day != null && _supersetNextName(w, day, sets) != null) {
      _restCuedSetId = last.id;
      return;
    }
    final goal = ref.read(profileProvider).value?.goal ?? Goal.both;
    final target = restTargetFor(goal);
    final elapsed = DateTime.now().difference(last.loggedAt);
    if (elapsed < target.low) return;
    final justCrossed = elapsed <= target.low + const Duration(seconds: 2);
    _restCuedSetId = last.id;
    if (justCrossed) {
      HapticFeedback.heavyImpact();
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted) HapticFeedback.heavyImpact();
      });
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) HapticFeedback.heavyImpact();
      });
      // Audible with the screen off — haptics alone are easy to miss with the
      // phone on a bench.
      Notify.chime();
      if (WidgetsBinding.instance.lifecycleState !=
          AppLifecycleState.resumed) {
        Notify.restDone('Rest done', 'Time for your next set.');
      }
    }
  }

  /// When the exercise of the most recently logged set is half of a superset
  /// pair whose partner still has sets to do, returns the partner's display
  /// name (else null). Drives the "go to X" banner and mutes the rest cue.
  String? _supersetNextName(
      Workout? w, ProgramDay day, List<WorkoutSet> sets) {
    if (w == null || w.supersets.isEmpty || sets.isEmpty) return null;
    // A warm-up on a supersetted slot is still ramp work — don't send the
    // lifter to the partner (or mute the rest cue) mid-ramp.
    if (sets.last.isWarmup) return null;
    final lastExId = sets.last.exerciseId;
    // Map the effective exercise id back to its program slot.
    String? slotId;
    for (final s in day.slots) {
      if (w.effectiveExerciseId(s.exerciseId) == lastExId) {
        slotId = s.exerciseId;
        break;
      }
    }
    if (slotId == null) return null;
    final partner = w.supersetPartner(slotId);
    if (partner == null || w.skipped.contains(partner)) return null;
    final slot = day.slots.where((s) => s.exerciseId == partner).firstOrNull;
    if (slot == null) return null;
    final partnerExId = w.effectiveExerciseId(partner);
    final done =
        sets.where((x) => x.exerciseId == partnerExId && !x.isWarmup).length;
    if (done >= slot.sets) return null;
    return ref.read(exerciseMapProvider)[partnerExId]?.name ?? partnerExId;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ScreenAwake.disable();
    Speaker.stop();
    Notify.cancel();
    _ticker?.cancel();
    _voice.cancel();
    super.dispose();
  }

  /// Speaks [line] if the lifter has cues turned on.
  void _say(String line) {
    if (ref.read(profileProvider).value?.speakCues ?? true) {
      Speaker.speak(line);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final program = ref.watch(programProvider).value;
    final exMap = ref.watch(exerciseMapProvider);
    final goal = ref.watch(profileProvider).value?.goal ?? Goal.both;
    final allSets =
        ref.watch(setsProvider(widget.workoutId)).value ?? const [];
    // Fall back to the first day if the stored day id no longer exists (e.g.
    // the program was regenerated while this workout was open).
    final day = program?.dayById(widget.dayId) ??
        (program != null && program.days.isNotEmpty ? program.days.first : null);

    if (program == null || day == null || day.slots.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final sessions = ref.watch(recentSessionsProvider).value;
    final workout = ref
        .watch(workoutsProvider)
        .value
        ?.where((w) => w.id == widget.workoutId)
        .firstOrNull;
    final startedAt = workout?.startedAt ?? _openedAt;
    final skipped = workout?.skipped ?? const <String>[];

    // Slots are always keyed by their PROGRAM exercise id; the swapped-in
    // exercise is resolved only when reading the exercise or logging a set.
    String eff(String slotId) =>
        workout?.effectiveExerciseId(slotId) ?? slotId;

    // Warm-up sets are ramp work — they never fill a programmed slot.
    int doneFor(String id) => allSets
        .where((x) => x.exerciseId == eff(id) && !x.isWarmup)
        .length;

    bool slotDone(ProgramSlot s) =>
        skipped.contains(s.exerciseId) || doneFor(s.exerciseId) >= s.sets;

    String firstIncomplete() {
      for (final s in day.slots) {
        if (!slotDone(s)) return s.exerciseId;
      }
      return day.slots.last.exerciseId;
    }

    // A manual chip selection sticks — including on completed exercises, so a
    // mis-logged set can still be reviewed and fixed. Auto-advance resumes
    // when the selection completes (cleared in _saveSet) or is invalid.
    var manual = _currentExerciseId;
    if (manual != null &&
        day.slots.indexWhere((s) => s.exerciseId == manual) < 0) {
      manual = null;
    }
    final currentId = manual ?? firstIncomplete();
    final currentSlot = day.slots.firstWhere((s) => s.exerciseId == currentId,
        orElse: () => day.slots.first);
    final currentIndex = day.slots.indexWhere((s) => s.exerciseId == currentId);
    final currentExId = eff(currentId);
    final currentEx = exMap[currentExId];
    final isSwapped = currentExId != currentId;
    final isSkipped = skipped.contains(currentId);
    final exSets =
        allSets.where((s) => s.exerciseId == currentExId).toList();
    final workingDone = exSets.where((s) => !s.isWarmup).length;
    final supersetPartnerId = workout?.supersetPartner(currentId);
    final partnerName = supersetPartnerId == null
        ? null
        : exMap[eff(supersetPartnerId)]?.name ?? supersetPartnerId;
    // Post-session check-in from the last time(s) this day was trained →
    // rule-based volume advice for today.
    final ({SessionFeedback? latest, SessionFeedback? previous}) fb =
        sessions == null
            ? (latest: null, previous: null)
            : recentFeedbackForDay(sessions, widget.dayId);
    final advice = volumeAdviceFor(latest: fb.latest, previous: fb.previous);
    // Skipped slots drop out of the planned total so the progress bar can
    // still reach 100% on a session where something had to be dropped. Done
    // sets are counted per slot and capped, so skipping a part-finished
    // exercise doesn't leave its sets inflating the bar against a smaller
    // total, and extra sets beyond the plan don't overshoot either.
    final planned = day.slots.where((s) => !skipped.contains(s.exerciseId));
    final totalSets = planned.fold<int>(0, (a, s) => a + s.sets);
    final doneSets = planned.fold<int>(
        0, (a, s) => a + math.min(doneFor(s.exerciseId), s.sets));
    final allDone = day.slots.every(slotDone);

    // The target working weight: the last WORKING set, never a warm-up —
    // a logged 40 kg ramp set must not become the plate-math/TV headline.
    double? workingWeight;
    final lastWorking = exSets.where((s) => !s.isWarmup).lastOrNull;
    if (lastWorking != null) {
      workingWeight = lastWorking.weightKg;
    } else if (sessions != null) {
      final rec = recommendFromHistory(
          sessions, currentSlot, currentEx?.incrementKg ?? 2.5,
          bodyweight: currentEx?.bodyweight ?? false, exerciseId: currentExId);
      if (rec.recommendedWeightKg > 0) workingWeight = rec.recommendedWeightKg;
    }
    final isBarbell = currentEx?.loadType == LoadType.barbell;
    final cue = exerciseCues[currentExId];
    // Warm-up ramps now cover dumbbells and machines too, not just barbells.
    // Built once here so the plan isn't recomputed during layout.
    // Shown until the first WORKING set: logging ramp sets mid-warm-up must
    // not hide the rest of the ramp plan.
    Widget? warmupCard;
    if (workingDone == 0 && workingWeight != null) {
      final plan = warmupFor(
        kind: _loadKind(currentEx),
        workingWeightKg: workingWeight,
        incrementKg: currentEx?.incrementKg ?? 2.5,
      );
      if (plan.isNotEmpty) {
        warmupCard = _warmupCard(theme, workingWeight, plan);
      }
    }

    if (_tvMode) {
      return _tvScaffold(theme, day, startedAt, currentEx?.name ?? currentExId,
          currentSlot, currentEx, exSets, allSets, goal, workingWeight,
          allDone: allDone);
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(day.name, style: theme.textTheme.titleMedium),
            Text('Elapsed ${hms(DateTime.now().difference(startedAt))}',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Big display (cast to TV)',
            icon: const Icon(Icons.tv),
            onPressed: () => setState(() => _tvMode = true),
          ),
          TextButton(
              onPressed: () => _finish(context, day, startedAt),
              child: const Text('Finish')),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'discard') _discard(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'discard', child: Text('Discard workout')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  allDone
                      ? 'All exercises done'
                      : 'Exercise ${currentIndex + 1} of ${day.slots.length}',
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: totalSets == 0
                        ? 0
                        : (doneSets / totalSets).clamp(0.0, 1.0),
                    minHeight: 6,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: day.slots.length,
              separatorBuilder: (_, index) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final s = day.slots[i];
                final done = doneFor(s.exerciseId);
                final slotSkipped = skipped.contains(s.exerciseId);
                final name =
                    exMap[eff(s.exerciseId)]?.name ?? eff(s.exerciseId);
                return ChoiceChip(
                  selected: s.exerciseId == currentId,
                  avatar: slotSkipped
                      ? const Icon(Icons.block, size: 16)
                      : (s.exerciseId != eff(s.exerciseId)
                          ? const Icon(Icons.swap_horiz, size: 16)
                          : (workout?.supersetPartner(s.exerciseId) != null
                              ? const Icon(Icons.link, size: 16)
                              : null)),
                  label: Text(slotSkipped
                      ? '$name  skipped'
                      : (done > 0 ? '$name  $done/${s.sets}' : name)),
                  onSelected: (_) =>
                      setState(() => _currentExerciseId = s.exerciseId),
                );
              },
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                // Rule-based volume advice from the last check-in on this
                // program day (trim a set / room to add one / easy day).
                if (advice.advice != VolumeAdvice.keep)
                  _adviceCard(theme, advice),
                // The cue for the exercise just completed, shown above the new
                // one — auto-advance otherwise moves on before the line
                // carrying the next-session call is ever rendered.
                if (_coachLine != null &&
                    _coachForExercise != null &&
                    _coachForExercise != currentSlot.exerciseId)
                  _finishedExerciseCue(
                      theme, exMap[eff(_coachForExercise!)]?.name),
                _header(theme, currentEx?.name ?? currentExId, currentSlot,
                    workingDone,
                    skipped: isSkipped,
                    swapped: isSwapped,
                    supersetted: supersetPartnerId != null,
                    canSuperset:
                        currentIndex < day.slots.length - 1 || supersetPartnerId != null,
                    onSkip: () => _toggleSkip(currentId, !isSkipped),
                    onSwap: () => _swapExercise(currentId, currentExId),
                    onNoEquipment: () => _noEquipment(currentId, currentExId),
                    onUndoSwap:
                        isSwapped ? () => _swapExercise(currentId, null) : null,
                    onSuperset: () =>
                        _toggleSuperset(day, currentIndex, currentId),
                    onNote: () => _editNote(currentExId, currentEx),
                    onInfo: currentEx == null
                        ? null
                        : () => showExerciseInfoSheet(context, currentEx)),
                if (supersetPartnerId != null && partnerName != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: _line(theme, Icons.link,
                        'Superset with $partnerName — alternate sets, rest after the pair.'),
                  ),
                if (isSkipped) _skippedNotice(theme),
                if (sessions != null) ...[
                  ..._lastTimeRow(
                      theme, sessions, currentExId, currentSlot.repLow),
                ],
                if ((currentEx?.note ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _line(theme, Icons.sticky_note_2_outlined, currentEx!.note!),
                ],
                if (cue != null) ...[
                  const SizedBox(height: 6),
                  _line(theme, Icons.tips_and_updates_outlined, cue),
                ],
                if (isBarbell && workingWeight != null)
                  _plateLine(theme, workingWeight),
                const SizedBox(height: 12),
                ?warmupCard,
                // Number only working sets — warm-ups get a "W-up" tag and
                // don't advance the count.
                ...() {
                  var wi = 0;
                  return exSets
                      .map((s) => _setRow(theme, s.isWarmup ? 0 : wi++, s))
                      .toList();
                }(),
                if (exSets.isEmpty && warmupCard == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text('No sets yet — log your first.',
                        style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ),
                const SizedBox(height: 12),
                if (exSets.isNotEmpty)
                  _summary(theme, exSets, currentSlot, currentEx, goal,
                      sessions),
                if (allDone)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _completeCard(theme),
                  )
                else if (workingDone >= currentSlot.sets &&
                    currentIndex < day.slots.length - 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FilledButton.tonalIcon(
                      onPressed: () => setState(() => _currentExerciseId =
                          day.slots[currentIndex + 1].exerciseId),
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Next exercise'),
                    ),
                  ),
              ],
            ),
          ),
          if (!allDone)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Pinned here so the countdown is always visible mid-set,
                    // not buried in the scrolling set list.
                    if (allSets.isNotEmpty) ...[
                      _restBanner(theme, allSets, goal,
                          supersetNext:
                              _supersetNextName(workout, day, allSets)),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        SizedBox(
                          height: 52,
                          width: 64,
                          child: FilledButton.tonal(
                            style: FilledButton.styleFrom(
                                padding: EdgeInsets.zero),
                            onPressed: () =>
                                _voiceLog(context, currentSlot, currentEx),
                            child: const Icon(Icons.mic),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () =>
                                _logSet(context, currentSlot, currentEx),
                            icon: const Icon(Icons.add),
                            label: const Text('Log set'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(
    ThemeData theme,
    String name,
    ProgramSlot slot,
    int done, {
    required bool skipped,
    required bool swapped,
    bool supersetted = false,
    bool canSuperset = false,
    required VoidCallback onSkip,
    required VoidCallback onSwap,
    required VoidCallback onNoEquipment,
    VoidCallback? onUndoSwap,
    VoidCallback? onSuperset,
    VoidCallback? onNote,
    VoidCallback? onInfo,
  }) {
    final reps = slot.repLow == slot.repHigh
        ? '${slot.repLow}'
        : '${slot.repLow}–${slot.repHigh}';
    final setLabel = skipped
        ? 'skipped this session'
        : done >= slot.sets
            ? 'done — ${slot.sets} sets logged'
            : 'set ${done + 1} of ${slot.sets} · aim $reps reps';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
                child: Text(name,
                    style: theme.textTheme.headlineSmall,
                    overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 4),
            Text('${slot.sets} × $reps',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            if (onInfo != null)
              IconButton(
                tooltip: 'How to do it',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.info_outline,
                    size: 20, color: theme.colorScheme.onSurfaceVariant),
                onPressed: onInfo,
              ),
            PopupMenuButton<String>(
              tooltip: 'Exercise options',
              onSelected: (v) => switch (v) {
                'skip' => onSkip(),
                'swap' => onSwap(),
                'noequip' => onNoEquipment(),
                'unswap' => onUndoSwap?.call(),
                'superset' => onSuperset?.call(),
                'note' => onNote?.call(),
                _ => null,
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: 'skip',
                    child:
                        Text(skipped ? 'Un-skip exercise' : 'Skip exercise')),
                const PopupMenuItem(
                    value: 'swap', child: Text('Swap exercise…')),
                const PopupMenuItem(
                    value: 'noequip',
                    child: Text("Don't have the equipment…")),
                if (swapped)
                  const PopupMenuItem(
                      value: 'unswap', child: Text('Back to programmed')),
                if (canSuperset)
                  PopupMenuItem(
                      value: 'superset',
                      child: Text(supersetted
                          ? 'Remove superset'
                          : 'Superset with next')),
                const PopupMenuItem(
                    value: 'note', child: Text('Exercise note…')),
              ],
            ),
          ],
        ),
        Text(setLabel,
            style: theme.textTheme.titleSmall?.copyWith(
                color: skipped
                    ? theme.colorScheme.onSurfaceVariant
                    : theme.colorScheme.primary,
                fontWeight: FontWeight.w600)),
      ],
    );
  }

  /// Carry-over card for the exercise the lifter just finished, so its
  /// closing line (and next-session call) survives the auto-advance. Labelled
  /// as a wrap-up note — read next to a new exercise it was mistaken for an
  /// instruction about the one on screen. Dismissible for the same reason.
  Widget _finishedExerciseCue(ThemeData theme, String? name) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          color: theme.colorScheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.check_circle_outline,
                    size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          name == null
                              ? 'Done — note for next session'
                              : '$name done — note for next session',
                          style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      Text(_coachLine!, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
                if (_coachLoading)
                  const Padding(
                    padding: EdgeInsets.only(left: 8, top: 4),
                    child: SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                InkWell(
                  onTap: _invalidateCoachLine,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(Icons.close,
                        size: 18, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  /// "Last time: 60 kg × 8·8·7 (26 Jul)" — the raw previous performance, so
  /// the lifter sees what to beat without doing chart archaeology mid-set.
  List<Widget> _lastTimeRow(ThemeData theme, List<SessionData> sessions,
      String exId, int repLow) {
    final last = lastPerformanceFor(sessions, exId, repLow);
    if (last == null || last.reps.isEmpty) return const [];
    final reps = last.reps.join('·');
    final what = last.workingWeightKg > 0
        ? '${fmtKg(last.workingWeightKg)} kg × $reps'
        : '$reps reps';
    return [
      const SizedBox(height: 6),
      _line(theme, Icons.history,
          'Last time: $what (${DateFormat('d MMM').format(last.date)})'),
    ];
  }

  Widget _adviceCard(ThemeData theme, VolumeAdviceResult advice) {
    final icon = switch (advice.advice) {
      VolumeAdvice.addSet => Icons.trending_up,
      VolumeAdvice.trimSet => Icons.trending_down,
      VolumeAdvice.easyDay => Icons.healing_outlined,
      VolumeAdvice.keep => Icons.check,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: theme.colorScheme.surfaceContainerHigh,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('From your last check-in',
                        style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                    Text(advice.message, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pairs [slotId] with the next slot in the day (or unpairs it). Session-
  /// scoped, like swaps — the program itself is untouched.
  void _toggleSuperset(ProgramDay day, int currentIndex, String slotId) {
    final w = _workout;
    if (w == null) return;
    final next = {...w.supersets};
    if (w.supersetPartner(slotId) != null) {
      next.removeWhere((k, v) => k == slotId || v == slotId);
    } else {
      if (currentIndex >= day.slots.length - 1) return;
      final partner = day.slots[currentIndex + 1].exerciseId;
      // A slot can only be in one pair.
      next.removeWhere((k, v) => k == partner || v == partner);
      next[slotId] = partner;
    }
    ref.read(dbProvider).setSupersets(widget.workoutId, next);
  }

  /// Persistent note on the exercise doc ("seat at 4", "thumbless grip") —
  /// carries forward and shows every session, unlike workout notes.
  Future<void> _editNote(String exerciseId, Exercise? ex) async {
    final ctrl = TextEditingController(text: ex?.note ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: Text(ex?.name ?? 'Exercise note'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          minLines: 1,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Seat height, grip, cues to remember…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dctx).pop(null),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(dctx).pop(ctrl.text),
              child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == null || !mounted) return;
    ref.read(dbProvider).saveExerciseNote(exerciseId, saved);
  }

  Widget _skippedNotice(ThemeData theme) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.block,
                  size: 18, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Skipped — it won\'t count against this session. Un-skip from '
                  'the menu above if you get to it after all.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _plateLine(ThemeData theme, double weight) {
    final load = plateLoad(weight);
    if (load.isEmpty) return const SizedBox.shrink();
    final txt = load.perSide.map(fmtKg).join(' + ');
    // Say so when the plates can't make the number exactly, instead of
    // printing a per-side list that quietly loads something lighter.
    final label = load.isApproximate
        ? 'Per side: $txt  → ${fmtKg(load.achievedKg)} kg '
            '(closest to ${fmtKg(weight)})'
        : 'Per side: $txt  (for ${fmtKg(weight)} kg)';
    final color = load.isApproximate
        ? SpotterColors.caution
        : theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(Icons.fitness_center, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                style: theme.textTheme.bodySmall?.copyWith(color: color)),
          ),
        ],
      ),
    );
  }

  /// How the current exercise is loaded, for warm-up planning.
  LoadKind _loadKind(Exercise? ex) {
    if (ex == null) return LoadKind.loaded;
    if (ex.loadType == LoadType.barbell) return LoadKind.barbell;
    if (ex.bodyweight || ex.loadType == LoadType.assisted) {
      return LoadKind.unloaded;
    }
    return LoadKind.loaded;
  }

  Widget _warmupCard(
      ThemeData theme, double workingWeight, List<WarmupSet> sets) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.whatshot_outlined,
                    size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('Warm-up to ${fmtKg(workingWeight)} kg',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 8),
            ...sets.map((w) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text('•  ${fmtKg(w.weightKg)} kg × ${w.reps}',
                      style: theme.textTheme.bodyMedium),
                )),
            const SizedBox(height: 4),
            Text('Ramp up, then start your working sets.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  Widget _completeCard(ThemeData theme) => Card(
        color: theme.colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.celebration_outlined,
                      color: theme.colorScheme.onPrimaryContainer),
                  const SizedBox(width: 8),
                  Text('Workout complete',
                      style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Nice work. Cool down with a few minutes of easy movement and '
                'stretch what you trained, then tap Finish to save and see your '
                'progress.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onPrimaryContainer),
              ),
            ],
          ),
        ),
      );

  Widget _setRow(ThemeData theme, int index, WorkoutSet s) {
    final typeTag = switch (s.type) {
      SetType.warmup => 'W-up',
      SetType.drop => 'Drop',
      SetType.failure => 'Fail',
      SetType.normal => null,
    };
    return InkWell(
      onTap: () => _editSet(s),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
                width: 48,
                child: Text(s.isWarmup ? 'W-up' : 'Set ${index + 1}',
                    style:
                        TextStyle(color: theme.colorScheme.onSurfaceVariant))),
            Expanded(
              child: Text(
                  s.durationSec != null
                      ? '${(s.durationSec! / 60).round()} min'
                      : '${fmtKg(s.weightKg)} kg × ${s.reps}',
                  style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: s.isWarmup
                          ? theme.colorScheme.onSurfaceVariant
                          : null)),
            ),
            if (typeTag != null && !s.isWarmup)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8)),
                  child: Text(typeTag,
                      style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            if (s.rpe != null)
              Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _rpePill(theme, s.rpe!)),
            InkWell(
              onTap: () => _deleteSet(s),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.close,
                    size: 18, color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tap a logged row to correct it — same sheet, same doc, timestamps kept.
  Future<void> _editSet(WorkoutSet s) async {
    final ex = ref.read(exerciseMapProvider)[s.exerciseId];
    final result = await showLogSetSheet(
      context,
      exerciseName: ex?.name ?? s.exerciseId,
      initialWeight: s.weightKg,
      initialReps: s.reps,
      increment: ex?.incrementKg ?? 2.5,
      bodyweight: ex?.bodyweight ?? false,
      cardio: ex?.cardio ?? false,
      dumbbellPair: ex?.loadType == LoadType.dumbbell,
      initialDurationMin:
          s.durationSec != null ? (s.durationSec! / 60).round() : 20,
      initialRpe: s.rpe,
      initialType: s.type,
      confirmLabel: 'Save changes',
    );
    if (result == null || !mounted) return;
    _invalidateCoachLine();
    // Not awaited — see the note on Db's writes. The local cache applies the
    // edit immediately and the set list updates from the stream.
    ref.read(dbProvider).updateSet(
          widget.workoutId,
          WorkoutSet(
            id: s.id,
            exerciseId: s.exerciseId,
            setIndex: s.setIndex,
            reps: result.reps,
            weightKg: result.weight,
            rpe: result.rpe,
            type: result.type,
            note: s.note,
            durationSec: result.durationSec,
            startedAt: s.startedAt,
            loggedAt: s.loggedAt,
          ),
        );
  }

  /// Drops the coach line and abandons any in-flight LLM reply — after a set
  /// is edited or deleted the old line describes a state that no longer holds.
  void _invalidateCoachLine() {
    _coachSeq++;
    if (!mounted) return;
    setState(() {
      _coachLine = null;
      _coachForExercise = null;
      _coachLoading = false;
    });
  }

  void _deleteSet(WorkoutSet s) {
    final db = ref.read(dbProvider);
    _invalidateCoachLine();
    // Must NOT await: the write future only resolves on the server ack, so
    // offline the Undo affordance would never appear (and would then pop up
    // stale on reconnect) — exactly when a mis-tap most needs undoing.
    db.deleteSet(widget.workoutId, s.id);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Set deleted'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => db.addSet(widget.workoutId, s),
      ),
    ));
  }

  Widget _rpePill(ThemeData theme, double rpe) {
    final high = rpe >= 9;
    final c = high ? SpotterColors.caution : theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8)),
      child: Text('RPE ${fmtKg(rpe)}',
          style: theme.textTheme.labelSmall
              ?.copyWith(color: c, fontWeight: FontWeight.w600)),
    );
  }

  /// The big-display layout: dark, huge type, readable from across a garage
  /// while the phone casts to a TV. Logging (mic + manual) stays available so
  /// the phone remains the controller.
  Widget _tvScaffold(
    ThemeData theme,
    ProgramDay day,
    DateTime startedAt,
    String exerciseName,
    ProgramSlot slot,
    Exercise? ex,
    List<WorkoutSet> exSets,
    List<WorkoutSet> allSets,
    Goal goal,
    double? workingWeight, {
    required bool allDone,
  }) {
    final reps = slot.repLow == slot.repHigh
        ? '${slot.repLow}'
        : '${slot.repLow}–${slot.repHigh}';
    // Same segregation as the normal layout: a closing line from the previous
    // exercise must not sit under the new exercise's name as if it were an
    // instruction for it.
    final coach = (_coachForExercise == slot.exerciseId ? _coachLine : null) ??
        exerciseCues[ex?.id];
    final workingDone = exSets.where((s) => !s.isWarmup).length;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${day.name} · ${hms(DateTime.now().difference(startedAt))}',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(color: Colors.white54),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Back to normal view',
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => setState(() => _tvMode = false),
                  ),
                ],
              ),
              const Spacer(),
              if (allDone) ...[
                Text('All exercises done',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displaySmall?.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ] else ...[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(exerciseName,
                      style: theme.textTheme.displayMedium?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 10),
                Text(
                  'SET ${math.min(workingDone + 1, slot.sets)} OF ${slot.sets}  ·  AIM $reps REPS',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5),
                ),
                if (workingWeight != null) ...[
                  const SizedBox(height: 6),
                  Text('${fmtKg(workingWeight)} kg',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displayLarge?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w800)),
                ],
                if (coach != null) ...[
                  const SizedBox(height: 14),
                  Text(coach,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(color: Colors.white70)),
                ],
              ],
              const Spacer(),
              if (allSets.isNotEmpty && !allDone)
                _tvRest(theme, allSets, goal,
                    supersetNext: _supersetNextName(_workout, day, allSets)),
              const SizedBox(height: 16),
              Row(
                children: [
                  SizedBox(
                    height: 64,
                    width: 80,
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: allDone
                          ? null
                          : () => _voiceLog(context, slot, ex),
                      child: const Icon(Icons.mic, size: 28),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: allDone
                          ? FilledButton.icon(
                              onPressed: () =>
                                  _finish(context, day, startedAt),
                              icon: const Icon(Icons.flag),
                              label: const Text('Finish workout'))
                          : FilledButton.icon(
                              onPressed: () => _logSet(context, slot, ex),
                              icon: const Icon(Icons.add, size: 28),
                              label: const Text('Log set',
                                  style: TextStyle(fontSize: 20)),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tvRest(ThemeData theme, List<WorkoutSet> allSets, Goal goal,
      {String? supersetNext}) {
    final info = _restInfo(theme, allSets, goal, supersetNext: supersetNext);
    return Column(
      children: [
        Text(info.headline,
            textAlign: TextAlign.center,
            style: theme.textTheme.displaySmall
                ?.copyWith(color: info.color, fontWeight: FontWeight.w700)),
        Text(info.detail,
            textAlign: TextAlign.center,
            style:
                theme.textTheme.titleMedium?.copyWith(color: Colors.white54)),
        if (info.progress != null) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: info.progress,
              minHeight: 10,
              color: info.color,
              backgroundColor: Colors.white12,
            ),
          ),
        ],
      ],
    );
  }

  /// Shared rest-window state for the normal banner and the TV layout.
  /// [supersetNext] short-circuits the countdown: mid-pair the right move is
  /// straight to the partner exercise, not a rest window.
  ({String headline, String detail, Color color, double? progress}) _restInfo(
      ThemeData theme, List<WorkoutSet> allSets, Goal goal,
      {String? supersetNext}) {
    if (supersetNext != null) {
      return (
        headline: 'Superset — go to $supersetNext',
        detail: 'minimal rest, then back for the pair rest',
        color: SpotterColors.up,
        progress: null,
      );
    }
    final last = allSets.last;
    final elapsed = DateTime.now().difference(last.loggedAt);
    final target = restTargetFor(goal);
    final resting = elapsed < target.low;
    if (resting) {
      return (
        headline: 'Next set in ${mmss(target.low - elapsed)}',
        detail:
            'resting ${mmss(elapsed)} · window ${mmss(target.low)}–${mmss(target.high)}',
        color: theme.colorScheme.primary,
        progress: (elapsed.inMilliseconds / target.low.inMilliseconds)
            .clamp(0.0, 1.0),
      );
    }
    if (elapsed <= target.high) {
      return (
        headline: 'Go when ready',
        detail: 'rested ${mmss(elapsed)} · window closes at ${mmss(target.high)}',
        color: SpotterColors.up,
        progress: null,
      );
    }
    return (
      headline: 'Rest ${mmss(elapsed)} — don’t cool down',
      detail: 'target was ${mmss(target.low)}–${mmss(target.high)}',
      color: SpotterColors.caution,
      progress: null,
    );
  }

  Widget _restBanner(ThemeData theme, List<WorkoutSet> allSets, Goal goal,
      {String? supersetNext}) {
    if (allSets.isEmpty) return const SizedBox.shrink();
    final info = _restInfo(theme, allSets, goal, supersetNext: supersetNext);
    final headline = info.headline;
    final detail = info.detail;
    final color = info.color;
    final resting = info.progress != null;
    final elapsed = DateTime.now().difference(allSets.last.loggedAt);
    final target = restTargetFor(goal);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(resting ? Icons.timer_outlined : Icons.bolt,
                  color: color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(headline,
                        style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600, color: color)),
                    Text(detail,
                        style:
                            theme.textTheme.bodySmall?.copyWith(color: color)),
                  ],
                ),
              ),
            ],
          ),
          if (resting) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (elapsed.inMilliseconds / target.low.inMilliseconds)
                    .clamp(0.0, 1.0),
                minHeight: 5,
                color: color,
                backgroundColor: color.withValues(alpha: 0.18),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Cross-session context so the live card can call deloads and creeping RPE
  /// like the Today screen does — not just react to this session in isolation.
  ({bool missedPrev, bool risingRpe}) _historyContext(
      List<SessionData>? sessions, List<WorkoutSet> exSets, ProgramSlot slot,
      String exId) {
    if (sessions == null) return (missedPrev: false, risingRpe: false);
    final missedPrev = missedLastSession(sessions, exId, slot.repLow);
    var ww = 0.0;
    for (final s in exSets) {
      if (s.weightKg > ww) ww = s.weightKg;
    }
    final rpes = rpesAtLoad(sessions, exId, ww);
    final current = exSets
        .where((s) => (s.weightKg - ww).abs() < 0.01 && s.rpe != null)
        .map((s) => s.rpe!)
        .toList();
    if (current.isNotEmpty) {
      rpes.add(current.reduce((a, b) => a + b) / current.length);
    }
    return (missedPrev: missedPrev, risingRpe: risingRpeAtFixedLoad(rpes));
  }

  Widget _summary(ThemeData theme, List<WorkoutSet> exSets, ProgramSlot slot,
      Exercise? ex, Goal goal, List<SessionData>? sessions) {
    final ctx =
        _historyContext(sessions, exSets, slot, ex?.id ?? slot.exerciseId);
    final s = summarizeExercise(
      sets: toEntries(exSets),
      repLow: slot.repLow,
      repHigh: slot.repHigh,
      incrementKg: ex?.incrementKg ?? 2.5,
      goal: goal,
      missedPreviousSession: ctx.missedPrev,
      risingRpeAtLoad: ctx.risingRpe,
      bodyweight: ex?.bodyweight ?? false,
      loadDoubled: ex?.loadType == LoadType.dumbbell,
      bodyweightKg: (ex?.bodyweight ?? false)
          ? (ref.read(profileProvider).value?.weightKg ?? 0)
          : 0,
    );
    final working = exSets.where((x) => !x.isWarmup).toList();
    final hint = autoRegulate(
      repsDone: working.map((e) => e.reps).toList(),
      rpeDone: working.map((e) => e.rpe).toList(),
      repLow: slot.repLow,
      repHigh: slot.repHigh,
      setsDone: working.length,
      setsTarget: slot.sets,
      unloaded: (ex?.bodyweight ?? false) && s.workingWeightKg == 0,
    );
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final hasCoach = _coachForExercise == slot.exerciseId && _coachLine != null;
    final metric = s.volume > 0
        ? 'Volume ${s.volume.round()} kg · est 1RM ${s.est1RM.round()} kg'
        : '${exSets.length} sets logged';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.insights_outlined,
                    size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('Spotter',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600)),
                if (_coachLoading) ...[
                  const SizedBox(width: 8),
                  const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                ],
              ],
            ),
            const SizedBox(height: 8),
            if (hasCoach) ...[
              _line(theme, Icons.auto_awesome, _coachLine!),
              const SizedBox(height: 6),
            ],
            _line(theme, Icons.trending_up, s.progression.rationale),
            if (hint != null && hint.action != AutoRegAction.onTrack) ...[
              const SizedBox(height: 6),
              _line(theme, _autoRegIcon(hint.action), hint.message),
            ],
            const SizedBox(height: 6),
            _line(theme, Icons.timer_outlined, s.rest.message),
            if (s.fatigue.any) ...[
              const SizedBox(height: 6),
              _line(theme, Icons.battery_alert_outlined,
                  s.fatigue.notes.join(' ')),
            ],
            const SizedBox(height: 8),
            Text(metric, style: muted),
          ],
        ),
      ),
    );
  }

  IconData _autoRegIcon(AutoRegAction a) => switch (a) {
        AutoRegAction.addWeight => Icons.arrow_upward,
        AutoRegAction.backOff => Icons.arrow_downward,
        AutoRegAction.stop => Icons.do_not_disturb_on_outlined,
        AutoRegAction.onTrack => Icons.check,
      };

  Widget _line(ThemeData theme, IconData icon, String text) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      );

  Future<void> _logSet(
      BuildContext context, ProgramSlot slot, Exercise? ex) async {
    // `ex` is already resolved through any swap, so its id is what gets logged.
    final exId = ex?.id ?? slot.exerciseId;
    final sessions = ref.read(recentSessionsProvider).value;
    final allSets =
        ref.read(setsProvider(widget.workoutId)).value ?? const <WorkoutSet>[];
    final exSets = allSets.where((s) => s.exerciseId == exId).toList();

    // Prefill from the last WORKING set — after a 40 kg warm-up the next
    // sheet should still open on the working weight.
    final lastWorking = exSets.where((s) => !s.isWarmup).lastOrNull;
    double initialWeight;
    if (lastWorking != null) {
      initialWeight = lastWorking.weightKg;
    } else if (sessions != null) {
      final rec = recommendFromHistory(sessions, slot, ex?.incrementKg ?? 2.5,
          bodyweight: ex?.bodyweight ?? false, exerciseId: exId);
      initialWeight = rec.recommendedWeightKg > 0
          ? rec.recommendedWeightKg
          : (ex?.bodyweight == true ? 0 : 20);
    } else {
      initialWeight = ex?.bodyweight == true ? 0 : 20;
    }
    final initialReps = lastWorking?.reps ?? slot.repHigh;

    final started = DateTime.now();
    final result = await showLogSetSheet(
      context,
      exerciseName: ex?.name ?? exId,
      initialWeight: initialWeight,
      initialReps: initialReps,
      increment: ex?.incrementKg ?? 2.5,
      bodyweight: ex?.bodyweight ?? false,
      cardio: ex?.cardio ?? false,
      dumbbellPair: ex?.loadType == LoadType.dumbbell,
      initialDurationMin: exSets.isNotEmpty && exSets.last.durationSec != null
          ? (exSets.last.durationSec! / 60).round()
          : 20,
    );
    if (result == null || !context.mounted) return;
    await _saveSet(context, slot, ex, result, started);
  }

  Future<void> _voiceLog(
      BuildContext context, ProgramSlot slot, Exercise? ex) async {
    final transcript = await showVoiceCaptureSheet(context, _voice);
    if (transcript == null || transcript.trim().isEmpty) return;
    if (!context.mounted) return;
    var parsed = parseSetUtterance(transcript);
    // Only pay for (and wait on) the LLM when the local parse actually failed
    // to find both numbers — confidence alone under-rates complete parses.
    if (!parsed.hasRepsAndWeight) {
      final provider = ref.read(coachingProvider);
      if (provider != null) {
        try {
          final llm = await provider.parseTranscript(transcript);
          if (llm != null) {
            parsed = ParsedSet(
              reps: llm.reps ?? parsed.reps,
              weightKg: llm.weightKg ?? parsed.weightKg,
              rpe: llm.rpe ?? parsed.rpe,
              confidence: llm.confidence,
              transcript: transcript,
            );
          }
        } catch (_) {
          // Best-effort only; fall back to the local parse.
        }
      }
      if (!context.mounted) return;
    }
    final exId = ex?.id ?? slot.exerciseId;
    final allSets =
        ref.read(setsProvider(widget.workoutId)).value ?? const <WorkoutSet>[];
    final exSets = allSets.where((s) => s.exerciseId == exId).toList();
    final lastWorking = exSets.where((s) => !s.isWarmup).lastOrNull;
    final fallbackWeight =
        lastWorking?.weightKg ?? (ex?.bodyweight == true ? 0.0 : 20.0);

    final started = DateTime.now();
    final result = await showLogSetSheet(
      context,
      exerciseName: ex?.name ?? exId,
      initialWeight: parsed.weightKg ?? fallbackWeight,
      initialReps: parsed.reps ?? lastWorking?.reps ?? slot.repHigh,
      increment: ex?.incrementKg ?? 2.5,
      bodyweight: ex?.bodyweight ?? false,
      cardio: ex?.cardio ?? false,
      dumbbellPair: ex?.loadType == LoadType.dumbbell,
      initialRpe: parsed.rpe,
    );
    if (result == null || !context.mounted) return;
    await _saveSet(context, slot, ex, result, started);
  }

  /// Persists a set, celebrates a PR, and kicks off the live AI coach line.
  /// The write is not awaited — it applies to the local cache instantly and
  /// syncs whenever the connection allows.
  Future<void> _saveSet(BuildContext context, ProgramSlot slot, Exercise? ex,
      LoggedSet result, DateTime started) async {
    final db = ref.read(dbProvider);
    // Sets are stored against the exercise actually trained, so a swapped-in
    // lift builds its own history rather than polluting the programmed one.
    final exId = ex?.id ?? slot.exerciseId;
    final allSets =
        ref.read(setsProvider(widget.workoutId)).value ?? const <WorkoutSet>[];
    final exSets = allSets.where((s) => s.exerciseId == exId).toList();
    final nextIndex = exSets.isEmpty
        ? 0
        : (exSets.map((s) => s.setIndex).reduce((a, b) => a > b ? a : b) + 1);

    // PR check against the all-time prs record, recent finished history, and
    // earlier sets this session.
    final sessions = ref.read(recentSessionsProvider).value ?? const [];
    final pr = ref.read(prMapProvider)[exId];
    var prior = priorBestEst1RM(sessions, exId);
    if (pr != null && pr.est1RM > prior) prior = pr.est1RM;
    var priorReps = pr?.bestReps ?? 0;
    for (final s in exSets) {
      if (!s.countsFor1RM) continue; // same rule as the stored records
      final e = epley1RM(s.weightKg, s.reps);
      if (e > prior) prior = e;
      if (s.weightKg == 0 && s.reps > priorReps) priorReps = s.reps;
    }
    // Always fold in history: gating this on priorReps == 0 let one earlier set
    // this session (or a low stored record) hide a better past set, so the app
    // celebrated a "best ever" that wasn't.
    priorReps = _bestRepsInHistory(sessions, exId, priorReps);
    final newEst = epley1RM(result.weight, result.reps);

    final logged = WorkoutSet(
      id: const Uuid().v4(),
      exerciseId: exId,
      setIndex: nextIndex,
      reps: result.reps,
      weightKg: result.weight,
      rpe: result.rpe,
      type: result.type,
      durationSec: result.durationSec,
      startedAt: started,
      loggedAt: DateTime.now(),
    );
    db.addSet(widget.workoutId, logged);

    // A warm-up is ramp work: no PR check, no coach reaction, no auto-advance.
    if (result.type == SetType.warmup) return;

    final name = ex?.name ?? exId;
    String? prText;
    if (prior > 0 && newEst > prior) {
      prText = 'New PR — $name! est 1RM ${newEst.round()} kg';
    } else if (result.weight == 0 && priorReps > 0 && result.reps > priorReps) {
      prText = 'New PR — ${result.reps} reps on $name (was $priorReps)';
    }
    if (prText != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: SpotterColors.up,
        content: Text(prText),
      ));
    }

    // Instant deterministic cue — shown and spoken immediately, so the coach
    // reacts to every set even with no API key (and while DeepSeek is still
    // thinking). Replaced by the LLM line in _runCoach when that lands.
    final cue = _composeCue(slot, ex, [...exSets, logged], isPr: prText != null);
    if (mounted) {
      setState(() {
        _coachForExercise = slot.exerciseId;
        _coachLine = cue;
      });
    }
    // Exactly one spoken line per set: the LLM's if a key is present (it
    // arrives in a second or two and is the better line), otherwise this one.
    // _runCoach speaks the cue instead if the call fails.
    if (ref.read(coachingProvider) == null) _say(cue);

    final workingLogged =
        exSets.where((s) => !s.isWarmup).length + 1; // incl. this set

    // Mid-superset: bounce straight to the partner exercise so the alternating
    // flow drives itself.
    final w = _workout;
    final partner = w?.supersetPartner(slot.exerciseId);
    final program = ref.read(programProvider).value;
    final day = program?.dayById(widget.dayId);
    final pSlot = partner == null
        ? null
        : day?.slots.where((s) => s.exerciseId == partner).firstOrNull;
    // A skipped (or program-regen-orphaned) partner must not leave the pair
    // in limbo: fall through to the normal completion path instead.
    final partnerLive =
        w != null && pSlot != null && !w.skipped.contains(partner);
    if (mounted && partnerLive) {
      final pExId = w.effectiveExerciseId(partner!);
      final pDone = allSets
          .where((x) => x.exerciseId == pExId && !x.isWarmup)
          .length;
      if (pDone < pSlot.sets) {
        setState(() => _currentExerciseId = partner);
      } else if (_currentExerciseId == slot.exerciseId &&
          workingLogged >= slot.sets) {
        setState(() => _currentExerciseId = null);
      }
    } else if (mounted &&
        _currentExerciseId == slot.exerciseId &&
        workingLogged >= slot.sets) {
      // Selection complete? Clear the manual override so auto-advance resumes.
      setState(() => _currentExerciseId = null);
    }
    _runCoach(slot, ex, justLogged: logged, isPr: prText != null, fallback: cue);
  }

  /// The rule-based one-liner for the sets logged so far on [slot].
  String _composeCue(ProgramSlot slot, Exercise? ex, List<WorkoutSet> exSets,
      {bool isPr = false}) {
    // Cardio has no reps/weight for the strength pipeline to reason about.
    if (ex?.cardio == true) {
      final min = ((exSets.last.durationSec ?? 0) / 60).round();
      return '$min min of ${ex!.name} in the book — nice work.';
    }
    final exId = ex?.id ?? slot.exerciseId;
    final goal = ref.read(profileProvider).value?.goal ?? Goal.both;
    final ctx = _historyContext(
        ref.read(recentSessionsProvider).value, exSets, slot, exId);
    final s = summarizeExercise(
      sets: toEntries(exSets),
      repLow: slot.repLow,
      repHigh: slot.repHigh,
      incrementKg: ex?.incrementKg ?? 2.5,
      goal: goal,
      missedPreviousSession: ctx.missedPrev,
      risingRpeAtLoad: ctx.risingRpe,
      bodyweight: ex?.bodyweight ?? false,
    );
    // Working sets only: counting warm-ups would announce "that's it, move
    // on" with the real sets still to do (the engine call above filters
    // internally, but setCue counts what it's given).
    final working = exSets.where((e) => !e.isWarmup).toList();
    return setCue(
      exerciseName: ex?.name ?? exId,
      repsDone: working.map((e) => e.reps).toList(),
      rpeDone: working.map((e) => e.rpe).toList(),
      repLow: slot.repLow,
      repHigh: slot.repHigh,
      setsTarget: slot.sets,
      progression: s.progression,
      fatigue: s.fatigue,
      unloaded: (ex?.bodyweight ?? false) && s.workingWeightKg == 0,
      isPr: isPr,
    );
  }

  /// One short DeepSeek call after a set, grounded in the Layer-A facts.
  ///
  /// [justLogged] is appended explicitly: the write is not awaited and Firestore
  /// delivers snapshots on a later event-loop turn, so re-reading the provider
  /// here would always miss the set the coach is supposed to react to.
  Future<void> _runCoach(ProgramSlot slot, Exercise? ex,
      {WorkoutSet? justLogged, bool isPr = false, String? fallback}) async {
    final provider = ref.read(coachingProvider);
    if (provider == null) return;
    final seq = ++_coachSeq;
    setState(() {
      _coachLoading = true;
      _coachForExercise = slot.exerciseId;
    });
    final exId = ex?.id ?? slot.exerciseId;
    final allSets =
        ref.read(setsProvider(widget.workoutId)).value ?? const <WorkoutSet>[];
    final exSets = allSets.where((s) => s.exerciseId == exId).toList();
    if (justLogged != null && !exSets.any((x) => x.id == justLogged.id)) {
      exSets.add(justLogged);
    }
    final goal = ref.read(profileProvider).value?.goal ?? Goal.both;
    final ctx = _historyContext(
        ref.read(recentSessionsProvider).value, exSets, slot, exId);
    final s = summarizeExercise(
      sets: toEntries(exSets),
      repLow: slot.repLow,
      repHigh: slot.repHigh,
      incrementKg: ex?.incrementKg ?? 2.5,
      goal: goal,
      missedPreviousSession: ctx.missedPrev,
      risingRpeAtLoad: ctx.risingRpe,
      bodyweight: ex?.bodyweight ?? false,
    );
    // Warm-ups stay out of the prompt: they'd inflate "set N of M" and give
    // DeepSeek ramp sets to coach on.
    final working = exSets.where((x) => !x.isWarmup).toList();
    final setsText = working
        .map((x) =>
            '${x.reps}@${fmtKg(x.weightKg)}kg${x.rpe != null ? " rpe ${fmtKg(x.rpe!)}" : ""}')
        .join(', ');
    final situation =
        '${ex?.name ?? exId}, target ${slot.repLow}-${slot.repHigh} reps, '
        'set ${working.length} of ${slot.sets}. Sets so far: $setsText. '
        '${isPr ? "That last set was an all-time personal best. " : ""}'
        'Next-session call: ${s.progression.rationale} Rest: ${s.rest.message}';
    try {
      final res = await provider.coachSet(situation);
      // Only replace the rule-based cue if this is still the newest request —
      // a late reply must never talk over the set after it.
      if (seq == _coachSeq && mounted) {
        setState(() {
          _coachLine = res.text;
          _coachLoading = false;
        });
        _say(res.text);
      }
    } catch (_) {
      // The rule-based cue is already on screen — speak it now, since the
      // spoken line was being held back for the LLM reply that never came.
      if (seq == _coachSeq && mounted) {
        setState(() => _coachLoading = false);
        if (fallback != null) _say(fallback);
      }
    }
  }

  Future<void> _finish(
      BuildContext context, ProgramDay day, DateTime startedAt) async {
    final db = ref.read(dbProvider);
    final allSets =
        ref.read(setsProvider(widget.workoutId)).value ?? const <WorkoutSet>[];

    if (allSets.isEmpty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dctx) => AlertDialog(
          title: const Text('No sets logged'),
          content: const Text(
              'Discard this workout? That keeps your program rotation on '
              'today\'s day instead of skipping it.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(dctx).pop(false),
                child: const Text('Keep training')),
            FilledButton(
                onPressed: () => Navigator.of(dctx).pop(true),
                child: const Text('Discard')),
          ],
        ),
      );
      if (discard == true && context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        db.deleteWorkout(widget.workoutId);
        Navigator.of(context).pop();
      }
      return;
    }

    final exMap = ref.read(exerciseMapProvider);
    final sessions = ref.read(recentSessionsProvider).value ?? const [];
    final prMap = ref.read(prMapProvider);
    final profile = ref.read(profileProvider).value;
    final summary = buildWorkoutSummary(
      day: day,
      sets: allSets,
      exMap: exMap,
      sessions: sessions,
      prs: prMap,
      startedAt: startedAt,
      skipped: _workout?.skipped ?? const [],
      swaps: _workout?.swaps ?? const {},
      bodyweightKg: profile?.weightKg,
    );

    // Cool-down: stretches matched to what this session actually trained —
    // hard sets only, so warm-ups and cardio don't reorder the priorities.
    final setsPerMuscle = <String, int>{};
    for (final s in allSets) {
      if (s.isWarmup) continue;
      final sEx = exMap[s.exerciseId];
      if (sEx == null || sEx.cardio) continue;
      final m = sEx.primaryMuscle;
      if (m.isEmpty) continue;
      setsPerMuscle[m] = (setsPerMuscle[m] ?? 0) + 1;
    }
    var stretches = const <CooldownStretch>[];
    try {
      final lib = await ref.read(exerciseLibraryProvider.future);
      stretches = cooldownStretchesFor(cooldownRegions(setsPerMuscle), lib);
    } catch (_) {
      // No library, no cool-down card — the finish flow works regardless.
    }
    if (!context.mounted) return;

    final result =
        await showWorkoutSummarySheet(context, summary, stretches: stretches);
    if (result == null || !context.mounted) return; // keep training

    db.finishWorkout(widget.workoutId,
        notes: result.notes, feedback: result.feedback);
    _upsertPrs(allSets, prMap, sessions);
    Notify.cancel();
    // Best-effort Health Connect write — never blocks the finish flow.
    if (profile?.syncHealth ?? false) {
      unawaited(HealthSync.writeWorkout(
        start: startedAt,
        end: DateTime.now(),
        title: 'Spotter — ${day.name}',
      ));
    }
    // clear, not removeCurrent: the messenger is app-level, so a queued Undo
    // would otherwise be promoted onto the Today screen and re-add a set into
    // the workout we just closed.
    ScaffoldMessenger.of(context).clearSnackBars();
    Navigator.of(context).pop();
  }

  Workout? get _workout => ref
      .read(workoutsProvider)
      .value
      ?.where((w) => w.id == widget.workoutId)
      .firstOrNull;

  /// Marks a programmed exercise as skipped (or un-skips it) for this session.
  void _toggleSkip(String slotExerciseId, bool skip) {
    final w = _workout;
    if (w == null) return;
    final next = [...w.skipped];
    if (skip) {
      if (!next.contains(slotExerciseId)) next.add(slotExerciseId);
    } else {
      next.remove(slotExerciseId);
    }
    ref.read(dbProvider).setSkipped(widget.workoutId, next);
    if (skip) {
      // Skipping the exercise you're looking at should move you along.
      setState(() => _currentExerciseId = null);
    }
  }

  /// "I don't have this equipment": records the gap by removing the exercise's
  /// equipment classes from the owner's gym list (so the library stops
  /// offering anything that needs them), then opens the swap picker.
  Future<void> _noEquipment(String slotExerciseId, String current) async {
    final lib = ref.read(exerciseLibraryProvider).value;
    final name = ref.read(exerciseMapProvider)[current]?.name ?? current;
    final needed = lib?.findByName(name)?.equipment ?? const <String>[];
    if (needed.isEmpty) {
      // No library match, or a bodyweight move — nothing to remember.
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              "Can't tell which equipment that needs — pick a swap instead.")));
      return _swapExercise(slotExerciseId, current);
    }
    final labels = needed.map(gymClassLabel).join(', ');
    final remove = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: Text('No $labels?'),
        content: Text(
            "$name needs: $labels. I'll take it off your gym equipment so the "
            'library stops suggesting exercises that need it, then you pick a '
            'replacement for this session.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(dctx).pop(true),
              child: const Text('Remove & swap')),
        ],
      ),
    );
    if (remove != true || !mounted) return;

    final eq = ref.read(equipmentProvider).value ?? const Equipment();
    final items = expandGymItems(eq.gymItems)..removeAll(needed);
    // An empty saved list means "not configured / show everything", so there
    // is nothing to subtract the gap from — skip the write in that case.
    if (eq.gymItems.isNotEmpty) {
      ref
          .read(dbProvider)
          .equipmentDoc
          .set(eq.copyWith(gymItems: items.toList()..sort()).toMap());
      ref.invalidate(equipmentProvider);
    }
    await _swapExercise(slotExerciseId, current, owned: items);
  }

  /// Substitutes another exercise for [slotExerciseId] this session, or clears
  /// the substitution when [replacement] is null. [owned] overrides the
  /// equipment set used to filter library suggestions — needed right after an
  /// equipment write, while the provider is still reloading.
  Future<void> _swapExercise(String slotExerciseId, String? current,
      {Set<String>? owned}) async {
    final w = _workout;
    if (w == null) return;

    String? replacement;
    if (current != null) {
      final library = ref.read(exercisesProvider).value ?? const <Exercise>[];
      if (library.isEmpty) return;
      // Two slots resolving to the same exercise would share one pool of sets,
      // so each would show the other's progress and complete together. Hide
      // anything this day already trains.
      final program = ref.read(programProvider).value;
      final day = program?.dayById(widget.dayId) ??
          (program != null && program.days.isNotEmpty
              ? program.days.first
              : null);
      final taken = <String>{
        for (final s in day?.slots ?? const <ProgramSlot>[])
          if (s.exerciseId != slotExerciseId) w.effectiveExerciseId(s.exerciseId),
      };
      final options = library
          .where((e) => e.id == current || !taken.contains(e.id))
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));

      // Library alternatives for the outgoing lift that fit the owner's
      // equipment — this is the only consumer of the fitlib alternative ids.
      final lib = ref.read(exerciseLibraryProvider).value;
      final Set<String> ownedSet =
          owned ?? ref.read(ownedGymEquipmentProvider);
      final entry = lib
          ?.findByName(ref.read(exerciseMapProvider)[current]?.name ?? current);
      final existing = {for (final e in library) e.id};
      final suggestions = <LibraryExercise>[];
      if (lib != null && entry != null) {
        for (final id in entry.alternatives) {
          final alt = lib.fitById(id);
          if (alt == null) continue;
          if (ownedSet.isNotEmpty && !alt.equipment.every(ownedSet.contains)) {
            continue;
          }
          final altId = normalizeExerciseName(alt.name).replaceAll(' ', '_');
          if (existing.contains(altId) || taken.contains(altId)) continue;
          suggestions.add(alt);
          if (suggestions.length >= 8) break;
        }
      }

      replacement = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sctx) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          builder: (sctx2, scroll) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Text('Swap in',
                  style: Theme.of(sctx).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('Just for this session — your program is unchanged.',
                  style: Theme.of(sctx).textTheme.bodySmall?.copyWith(
                      color: Theme.of(sctx).colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              if (suggestions.isNotEmpty) ...[
                Text('SUGGESTED — FITS YOUR EQUIPMENT',
                    style: Theme.of(sctx).textTheme.labelSmall?.copyWith(
                        color: Theme.of(sctx).colorScheme.primary,
                        letterSpacing: 1.2)),
                for (final alt in suggestions)
                  ListTile(
                    title: Text(alt.name),
                    subtitle: Text(alt.primaryMuscles.join(', '),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.add_circle_outline),
                    onTap: () => Navigator.of(sctx).pop('lib:${alt.id}'),
                  ),
                const Divider(height: 20),
                Text('YOUR EXERCISES',
                    style: Theme.of(sctx).textTheme.labelSmall?.copyWith(
                        color: Theme.of(sctx).colorScheme.primary,
                        letterSpacing: 1.2)),
              ],
              for (final e in options)
                ListTile(
                  title: Text(e.name),
                  subtitle: Text(e.primaryMuscle),
                  selected: e.id == current,
                  trailing: e.id == current ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(sctx).pop(e.id),
                ),
            ],
          ),
        ),
      );
      if (replacement == null || !mounted) return;

      // Sets already logged under the outgoing exercise stop being rendered
      // once the swap lands, so they can't be edited or deleted any more.
      // Don't let that happen silently.
      final logged = (ref.read(setsProvider(widget.workoutId)).value ??
              const <WorkoutSet>[])
          .where((s) => s.exerciseId == current)
          .length;
      if (logged > 0) {
        final go = await showDialog<bool>(
          context: context,
          builder: (dctx) => AlertDialog(
            title: const Text('Swap anyway?'),
            content: Text(
                'You already logged $logged set${logged == 1 ? '' : 's'} of '
                '${ref.read(exerciseMapProvider)[current]?.name ?? current}. '
                'They stay saved, but this slot will show the new exercise — '
                'swap back to see or edit them.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(dctx).pop(false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.of(dctx).pop(true),
                  child: const Text('Swap')),
            ],
          ),
        );
        if (go != true || !mounted) return;
      }

      // A library suggestion has no exercise doc yet — create one so history,
      // PRs and future swaps can key off its id like any other exercise.
      if (replacement.startsWith('lib:')) {
        final alt = lib?.fitById(int.parse(replacement.substring(4)));
        if (alt == null) return;
        final ex = exerciseFromLibrary(alt);
        ref.read(dbProvider).exercises.doc(ex.id).set(ex.toMap());
        replacement = ex.id;
      }
    }

    final next = {...w.swaps};
    if (replacement == null || replacement == slotExerciseId) {
      next.remove(slotExerciseId);
    } else {
      next[slotExerciseId] = replacement;
    }
    ref.read(dbProvider).setSwaps(widget.workoutId, next);
  }

  /// Best single-set reps at zero added load across [sessions], never below
  /// [floor]. Rep records are the only PR signal bodyweight work has, since
  /// Epley returns 0 without a load.
  int _bestRepsInHistory(
      List<SessionData> sessions, String exerciseId, int floor) {
    var best = floor;
    for (final sess in sessions) {
      for (final s in sess.setsFor(exerciseId)) {
        if (!s.countsFor1RM) continue;
        if (s.weightKg == 0 && s.reps > best) best = s.reps;
      }
    }
    return best;
  }

  /// Folds this session's bests into the all-time prs collection, merging in
  /// anything recent history still remembers.
  ///
  /// The record is written even when nothing was beaten: the whole point of the
  /// collection is to outlive the recent-session window, so a best set has to be
  /// migrated into it *before* it ages out — not only on the session that
  /// happens to break it.
  void _upsertPrs(List<WorkoutSet> allSets, Map<String, PrRecord> prMap,
      List<SessionData> sessions) {
    // Never write from a half-loaded record set: prMap would look empty and a
    // stored out-of-window best could be overwritten with a lower one.
    if (!ref.read(prsProvider).hasValue) return;
    final db = ref.read(dbProvider);
    final byExercise = <String, List<WorkoutSet>>{};
    for (final s in allSets) {
      byExercise.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    final now = DateTime.now();
    byExercise.forEach((exId, sets) {
      var bestEst = 0.0;
      var bestW = 0.0;
      var bestR = 0;
      var bestReps = 0;
      for (final s in sets) {
        if (!s.countsFor1RM) continue; // ramp/drop work isn't a record
        final e = epley1RM(s.weightKg, s.reps);
        if (e > bestEst) {
          bestEst = e;
          bestW = s.weightKg;
          bestR = s.reps;
        }
        if (s.weightKg == 0 && s.reps > bestReps) bestReps = s.reps;
      }
      final prev = prMap[exId];
      // Seed the record from recent history the first time, so a pre-existing
      // best from before the prs collection existed is not overwritten low —
      // and carry its real weight/reps, not just the 1RM figure.
      final hist = bestSetFor(sessions, exId);
      final fallbackEst = prev?.est1RM ?? 0;
      final useHist = (hist?.est1RM ?? 0) > fallbackEst;
      final prevEst = useHist ? hist!.est1RM : fallbackEst;
      final prevW = useHist ? hist!.weightKg : (prev?.weightKg ?? 0);
      final prevR = useHist ? hist!.reps : (prev?.reps ?? 0);
      final prevDate = useHist ? hist!.date : prev?.date;

      // Reps need the same history seeding the weighted record gets: Epley
      // returns 0 without a load, so bestSetFor never sees bodyweight sets.
      final prevReps =
          _bestRepsInHistory(sessions, exId, prev?.bestReps ?? 0);

      final newEst = bestEst > prevEst;
      final newReps = bestReps > prevReps;
      db.savePr(PrRecord(
        exerciseId: exId,
        est1RM: newEst ? bestEst : prevEst,
        weightKg: newEst ? bestW : prevW,
        reps: newEst ? bestR : prevR,
        date: newEst ? now : prevDate,
        bestReps: newReps ? bestReps : prevReps,
        bestRepsDate: newReps ? now : prev?.bestRepsDate,
      ));
    });
  }

  Future<void> _discard(BuildContext context) async {
    final allSets =
        ref.read(setsProvider(widget.workoutId)).value ?? const <WorkoutSet>[];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Discard workout?'),
        content: Text(allSets.isEmpty
            ? 'This workout has no sets and will be deleted.'
            : 'This deletes the workout and its ${allSets.length} logged '
                'set${allSets.length == 1 ? '' : 's'}. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(dctx).pop(true),
              child: const Text('Discard')),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ref.read(dbProvider).deleteWorkout(widget.workoutId);
      Navigator.of(context).pop();
    }
  }
}
