import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/history.dart';
import '../engine/engine.dart';
import '../models/models.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../widgets/exercise_info_sheet.dart';
import 'active_workout_screen.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final program = ref.watch(programProvider).value;
    final day = ref.watch(todayDayProvider);
    final exMap = ref.watch(exerciseMapProvider);
    final sessions = ref.watch(recentSessionsProvider).value;
    final workouts = ref.watch(workoutsProvider).value ?? const <Workout>[];

    if (program == null || day == null) {
      return const Center(child: CircularProgressIndicator());
    }

    Workout? active;
    for (final w in workouts) {
      if (!w.isFinished) {
        active = w;
        break;
      }
    }
    final resumeDay = active != null
        ? (program.dayById(active.programDayId) ?? day)
        : day;
    // Show the day the button will actually open, so the list and the button
    // never disagree.
    final shownDay = active != null ? resumeDay : day;

    final goalDays = ref.watch(profileProvider).value?.daysPerWeek ?? 3;
    final thisWeek =
        sessions == null ? 0 : sessionsThisWeek(sessions, DateTime.now());

    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              children: [
                Text('Today', style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 2),
                Text('${shownDay.name} · ${shownDay.focus.toLowerCase()}',
                    style: theme.textTheme.headlineSmall),
                Text('${shownDay.slots.length} exercises',
                    style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 10),
                _streakChip(theme, thisWeek, goalDays),
                if (sessions != null) ...[
                  const SizedBox(height: 8),
                  _neglectedChip(
                      theme, neglectedMuscles(sessions, exMap, DateTime.now())),
                ],
                const SizedBox(height: 12),
                ...shownDay.slots.map((slot) => _SlotTile(
                      slot: slot,
                      exercise: exMap[slot.exerciseId],
                      sessions: sessions,
                    )),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: FilledButton.icon(
              onPressed: () => _startOrResume(context, ref,
                  active: active, day: day, resumeDay: resumeDay),
              icon: Icon(active != null
                  ? Icons.play_circle_outline
                  : Icons.play_arrow),
              label: Text(active != null
                  ? 'Resume ${resumeDay.name}'
                  : 'Start workout'),
            ),
          ),
        ],
      ),
    );
  }

  /// Rule-based coverage nudge: muscles that were getting regular work but
  /// have gone a week untouched. Hidden when coverage is balanced.
  Widget _neglectedChip(ThemeData theme, List<String> muscles) {
    if (muscles.isEmpty) return const SizedBox.shrink();
    final color = SpotterColors.caution;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.hourglass_empty, size: 18, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Not trained in 7+ days: ${muscles.take(3).join(', ')}',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _streakChip(ThemeData theme, int thisWeek, int goalDays) {
    final met = thisWeek >= goalDays;
    final color = met ? SpotterColors.up : theme.colorScheme.primary;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
                met
                    ? Icons.local_fire_department
                    : Icons.calendar_today_outlined,
                size: 18,
                color: color),
            const SizedBox(width: 8),
            Text(
              met
                  ? '$thisWeek of $goalDays this week — goal hit!'
                  : '$thisWeek of $goalDays sessions this week',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startOrResume(
    BuildContext context,
    WidgetRef ref, {
    required Workout? active,
    required ProgramDay day,
    required ProgramDay resumeDay,
  }) async {
    final db = ref.read(dbProvider);
    // startWorkout is synchronous (offline-safe): the id exists immediately
    // and the doc syncs in the background.
    final workoutId = active?.id ?? db.startWorkout(day.id);
    final dayId = active?.programDayId ?? day.id;
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ActiveWorkoutScreen(workoutId: workoutId, dayId: dayId),
    ));
  }
}

class _SlotTile extends StatelessWidget {
  final ProgramSlot slot;
  final Exercise? exercise;
  final List<SessionData>? sessions;

  const _SlotTile({required this.slot, this.exercise, this.sessions});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = exercise?.name ?? slot.exerciseId;
    final reps =
        slot.repLow == slot.repHigh ? '${slot.repLow}' : '${slot.repLow}–${slot.repHigh}';
    final increment = exercise?.incrementKg ?? 2.5;

    ProgressionResult? rec;
    LastPerformance? last;
    if (sessions != null) {
      rec = recommendFromHistory(sessions!, slot, increment,
          bodyweight: exercise?.bodyweight ?? false);
      last = lastPerformanceFor(sessions!, slot.exerciseId, slot.repLow);
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      // Tap for the how-to sheet: animation, muscle map, form notes.
      child: InkWell(
        onTap: exercise == null
            ? null
            : () => showExerciseInfoSheet(context, exercise!),
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    Text('${slot.sets} sets of $reps reps',
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              _recommendation(theme, rec, last),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recommendation(
      ThemeData theme, ProgressionResult? rec, LastPerformance? last) {
    if (rec == null) {
      return Text('…',
          style:
              TextStyle(color: theme.colorScheme.onSurfaceVariant));
    }
    final muted =
        theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    if (rec.recommendedWeightKg == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
              exercise?.cardio == true
                  ? 'cardio'
                  : exercise?.bodyweight == true
                      ? 'body wt'
                      : 'first time',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          if (last == null && exercise?.cardio != true)
            Text('no history', style: muted),
        ],
      );
    }

    final isUp = rec.action == ProgressionAction.increaseWeight;
    final isDown = rec.action == ProgressionAction.deload;
    final color = isUp
        ? SpotterColors.up
        : (isDown ? SpotterColors.caution : theme.colorScheme.onSurface);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${fmtKg(rec.recommendedWeightKg)} kg',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600, color: color)),
            if (isUp)
              Icon(Icons.north_east, size: 15, color: color),
            if (isDown) Icon(Icons.south_east, size: 15, color: color),
          ],
        ),
        Text(
          last == null
              ? 'first time'
              : 'last ${fmtKg(last.workingWeightKg)} × ${last.reps.join('/')}',
          style: muted,
        ),
      ],
    );
  }
}
