import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/cooldown_stretches.dart';
import '../data/history.dart';
import '../engine/engine.dart';
import '../models/models.dart';
import '../theme.dart';
import 'cooldown_sheet.dart';

/// Everything the finish sheet shows, precomputed by the caller.
class WorkoutSummaryData {
  final String dayName;
  final Duration duration;
  final double volumeKg;
  final int setsDone;
  final int setsPlanned;
  final List<String> prLines;
  final List<SummaryExerciseLine> exercises;

  const WorkoutSummaryData({
    required this.dayName,
    required this.duration,
    required this.volumeKg,
    required this.setsDone,
    required this.setsPlanned,
    required this.prLines,
    required this.exercises,
  });

  bool get complete => setsDone >= setsPlanned;
}

class SummaryExerciseLine {
  final String name;
  final String topSet; // "60 kg × 8" or "12 reps"
  final String? vsLast; // "+2.5 kg vs last" / "matched last session"
  const SummaryExerciseLine(
      {required this.name, required this.topSet, this.vsLast});
}

class SummarySheetResult {
  final String? notes;
  final SessionFeedback? feedback;
  const SummarySheetResult({this.notes, this.feedback});
}

WorkoutSummaryData buildWorkoutSummary({
  required ProgramDay day,
  required List<WorkoutSet> sets,
  required Map<String, Exercise> exMap,
  required List<SessionData> sessions,
  required Map<String, PrRecord> prs,
  required DateTime startedAt,
  List<String> skipped = const [],
  Map<String, String> swaps = const {},
  double? bodyweightKg,
}) {
  // Honest volume: warm-ups excluded, dumbbell pairs doubled, bodyweight
  // movements credited with the lifter's own mass.
  final volume = honestSessionVolume(sets, exMap, bodyweightKg);

  // Skip accounting has to be symmetric. Counting done sets as sets.length
  // while dropping skipped slots from planned reported more done than planned
  // ("16/15 sets") and suppressed the genuinely-incomplete warning. Both sides
  // now count the same non-skipped slots, capped at what each one planned.
  // Warm-up sets are ramp work, not one of the slot's programmed sets.
  String effOf(String id) => swaps[id] ?? id;
  int loggedFor(String slotId) => sets
      .where((s) => s.exerciseId == effOf(slotId) && !s.isWarmup)
      .length;

  final live = day.slots.where((s) => !skipped.contains(s.exerciseId));
  final planned = live.fold<int>(0, (a, s) => a + s.sets);
  final completed = live.fold<int>(
      0, (a, s) => a + math.min(loggedFor(s.exerciseId), s.sets));

  // Keep slot order; append any exercises logged outside the plan. A
  // LinkedHashSet keeps insertion order while guaranteeing each exercise is
  // summarised (and its PR reported) exactly once.
  // Sets log under the EFFECTIVE exercise id, so slot order must be resolved
  // through any swap or a swapped slot loses its place in the plan.
  final order = <String>{
    for (final s in day.slots)
      if (sets.any((x) => x.exerciseId == effOf(s.exerciseId)))
        effOf(s.exerciseId),
    for (final s in sets) s.exerciseId,
  };

  final prLines = <String>[];
  final lines = <SummaryExerciseLine>[];
  for (final exId in order) {
    var exSets = sets
        .where((s) => s.exerciseId == exId && !s.isWarmup)
        .toList();
    if (exSets.isEmpty) {
      // Only warm-ups logged — still list them rather than vanish.
      exSets = sets.where((s) => s.exerciseId == exId).toList();
    }
    final name = exMap[exId]?.name ?? exId;

    // Cardio has no top set — its number is minutes on the clock, not
    // "0 reps" (weight and reps are stored as 0).
    if (exMap[exId]?.cardio ?? false) {
      final secs =
          exSets.fold<int>(0, (a, s) => a + (s.durationSec ?? 0));
      lines.add(SummaryExerciseLine(
          name: name, topSet: '${(secs / 60).round()} min', vsLast: null));
      continue;
    }

    // Best set by est 1RM over record-eligible sets only — a 25-rep drop set
    // Epley-inflates past the real top set and would headline the summary.
    final eligible = exSets.where((s) => s.countsFor1RM).toList();
    final pool = eligible.isEmpty ? exSets : eligible;
    WorkoutSet best = pool.first;
    var bestEst = 0.0;
    for (final s in pool) {
      final e = epley1RM(s.weightKg, s.reps);
      if (e > bestEst || (bestEst == 0 && s.reps > best.reps)) {
        best = s;
        if (e > bestEst) bestEst = e;
      }
    }

    final zeroLoad = best.weightKg == 0;
    final topSet =
        zeroLoad ? '${best.reps} reps' : '${fmtKg(best.weightKg)} kg × ${best.reps}';

    String? vsLast;
    final slot =
        day.slots.where((s) => effOf(s.exerciseId) == exId).firstOrNull;
    final last =
        lastPerformanceFor(sessions, exId, slot?.repLow ?? 1);
    if (last != null && !zeroLoad) {
      final diff = best.weightKg - last.workingWeightKg;
      if (diff > 0.01) {
        vsLast = '+${fmtKg(diff)} kg vs last session';
      } else if (diff < -0.01) {
        vsLast = '${fmtKg(diff.abs())} kg lighter than last session';
      } else {
        vsLast = 'same weight as last session';
      }
    }
    lines.add(SummaryExerciseLine(name: name, topSet: topSet, vsLast: vsLast));

    // PRs: beat the all-time record (prs collection + recent history).
    final pr = prs[exId];
    var prior = priorBestEst1RM(sessions, exId);
    if (pr != null && pr.est1RM > prior) prior = pr.est1RM;
    if (bestEst > 0 && prior > 0 && bestEst > prior) {
      prLines.add('$name — est 1RM ${bestEst.round()} kg (was ${prior.round()})');
    } else if (zeroLoad) {
      var priorReps = pr?.bestReps ?? 0;
      for (final sess in sessions) {
        for (final s in sess.setsFor(exId)) {
          if (!s.countsFor1RM) continue;
          if (s.weightKg == 0 && s.reps > priorReps) priorReps = s.reps;
        }
      }
      if (priorReps > 0 && best.reps > priorReps) {
        prLines.add('$name — ${best.reps} reps (was $priorReps)');
      }
    }
  }

  return WorkoutSummaryData(
    dayName: day.name,
    duration: DateTime.now().difference(startedAt),
    volumeKg: volume,
    setsDone: completed,
    setsPlanned: planned,
    prLines: prLines,
    exercises: lines,
  );
}

/// Shows the end-of-session summary. Resolves to a [SummarySheetResult] when
/// the lifter saves, or null to keep training. [stretches] (when non-empty)
/// offers a guided cool-down for the muscles this session trained.
Future<SummarySheetResult?> showWorkoutSummarySheet(
    BuildContext context, WorkoutSummaryData data,
    {List<CooldownStretch> stretches = const []}) {
  return showModalBottomSheet<SummarySheetResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SummarySheet(data: data, stretches: stretches),
  );
}

class _SummarySheet extends StatefulWidget {
  final WorkoutSummaryData data;
  final List<CooldownStretch> stretches;
  const _SummarySheet({required this.data, this.stretches = const []});

  @override
  State<_SummarySheet> createState() => _SummarySheetState();
}

class _SummarySheetState extends State<_SummarySheet> {
  final _notes = TextEditingController();

  // Quick check-in: 0/1/2 = low/normal/high; null = unanswered. Feeds the
  // rule-based volume advice next session (never mutates the program).
  int? _soreness;
  int? _joints;
  int? _difficulty;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = widget.data;
    final mq = MediaQuery.of(context);
    final bottomInset = mq.viewInsets.bottom + mq.viewPadding.bottom;
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Nice work — ${d.dayName}',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          Row(
            children: [
              _stat(theme, hms(d.duration), 'duration'),
              _stat(theme, '${d.volumeKg.round()} kg', 'volume'),
              _stat(theme, '${d.setsDone}/${d.setsPlanned}', 'sets'),
            ],
          ),
          if (!d.complete) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.info_outline,
                    size: 16, color: SpotterColors.caution),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                      '${d.setsPlanned - d.setsDone} planned sets not logged — '
                      'finish anyway?',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: SpotterColors.caution)),
                ),
              ],
            ),
          ],
          if (d.prLines.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SpotterColors.up.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.emoji_events,
                          size: 18, color: SpotterColors.up),
                      const SizedBox(width: 8),
                      Text('Personal records',
                          style: theme.textTheme.titleSmall?.copyWith(
                              color: SpotterColors.up,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...d.prLines.map((p) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(p, style: theme.textTheme.bodyMedium),
                      )),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ...d.exercises.map((e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                        child: Text(e.name, style: theme.textTheme.bodyLarge)),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(e.topSet,
                            style: theme.textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w600)),
                        if (e.vsLast != null) Text(e.vsLast!, style: muted),
                      ],
                    ),
                  ],
                ),
              )),
          if (widget.stretches.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.self_improvement, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Cool-down',
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600)),
                        Text(
                          '${widget.stretches.length} stretches for '
                          "today's muscles · ~"
                          '${(widget.stretches.length * cooldownHoldSeconds / 60).ceil()} min',
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    // The app theme's minimumSize is Size.fromHeight(52) —
                    // infinite MIN width. That is what makes buttons fill a
                    // Column, but inside a Row it starves the Expanded beside
                    // it (the label wrapped to one letter per line). Buttons
                    // sitting in a Row must state a finite width themselves.
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 44)),
                    onPressed: () =>
                        showCooldownSheet(context, widget.stretches),
                    child: const Text('Start'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text('Quick check-in (optional)',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600)),
          Text('Shapes next session\'s advice — skip freely.', style: muted),
          const SizedBox(height: 8),
          _feedbackRow(theme, 'Soreness since last time',
              const ['None', 'Normal', 'Still sore'], _soreness,
              (v) => setState(() => _soreness = v)),
          _feedbackRow(theme, 'Joints', const ['Fine', 'A bit achy', 'Painful'],
              _joints, (v) => setState(() => _joints = v)),
          _feedbackRow(
              theme,
              'How hard was it?',
              const ['Easy', 'About right', 'A grind'],
              _difficulty,
              (v) => setState(() => _difficulty = v)),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Session notes (optional)',
              hintText: 'How did it feel? Any niggles?',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(SummarySheetResult(
                notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
                feedback: SessionFeedback(
                    soreness: _soreness,
                    joints: _joints,
                    difficulty: _difficulty))),
            icon: const Icon(Icons.check),
            label: const Text('Save workout'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Keep training'),
          ),
        ],
      ),
    );
  }

  Widget _feedbackRow(ThemeData theme, String label, List<String> options,
      int? selected, ValueChanged<int?> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: theme.textTheme.labelMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              for (var i = 0; i < options.length; i++)
                ChoiceChip(
                  label: Text(options[i]),
                  visualDensity: VisualDensity.compact,
                  selected: selected == i,
                  // Tap again to un-answer.
                  onSelected: (v) => onChanged(v ? i : null),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(ThemeData theme, String value, String label) => Expanded(
        child: Column(
          children: [
            Text(value,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700)),
            Text(label,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      );
}
