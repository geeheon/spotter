import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/history.dart';
import '../engine/engine.dart';
import '../models/models.dart';

/// Breakdown of a past session: per-exercise sets, volume, duration, and the
/// note taken at finish. [onDelete] (when provided) adds a delete action that
/// removes the session permanently after confirmation.
Future<void> showSessionDetailSheet(
  BuildContext context, {
  required SessionData session,
  required Map<String, Exercise> exMap,
  required String dayName,
  double? bodyweightKg,
  Future<void> Function()? onDelete,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SessionDetailSheet(
        session: session,
        exMap: exMap,
        dayName: dayName,
        bodyweightKg: bodyweightKg,
        onDelete: onDelete),
  );
}

class _SessionDetailSheet extends StatelessWidget {
  final SessionData session;
  final Map<String, Exercise> exMap;
  final String dayName;
  final double? bodyweightKg;
  final Future<void> Function()? onDelete;

  const _SessionDetailSheet({
    required this.session,
    required this.exMap,
    required this.dayName,
    this.bodyweightKg,
    this.onDelete,
  });

  Future<void> _confirmDelete(BuildContext context) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Delete this session?'),
        content: Text(
            'Removes the ${DateFormat('d MMMM').format(session.workout.date)} '
            'session and its ${session.sets.length} sets permanently, and '
            'recalculates your PRs without it. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(dctx).pop(true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    // Close the sheet before the work, not after: the rebuild reads every
    // workout's sets, and holding the sheet open with no spinner while that
    // runs invites taps on a dying widget.
    Navigator.of(context).pop();
    await onDelete!();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final w = session.workout;
    // Same bodyweight credit as the list tile outside — the two must agree.
    final volume =
        honestSessionVolume(session.sets, exMap, bodyweightKg).round();
    Duration? duration;
    if (w.startedAt != null && w.endedAt != null) {
      duration = w.endedAt!.difference(w.startedAt!);
    }

    final order = <String>[];
    for (final s in session.sets) {
      if (!order.contains(s.exerciseId)) order.add(s.exerciseId);
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(dayName,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete session',
                  icon: Icon(Icons.delete_outline,
                      color: theme.colorScheme.onSurfaceVariant),
                  onPressed: () => _confirmDelete(context),
                ),
            ],
          ),
          Text(
            [
              DateFormat('EEEE d MMMM').format(w.date),
              if (duration != null) '${hms(duration)} long',
              if (volume > 0) '$volume kg volume',
            ].join(' · '),
            style: muted,
          ),
          if (w.notes != null && w.notes!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notes,
                      size: 16, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                      child:
                          Text(w.notes!, style: theme.textTheme.bodyMedium)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          for (final exId in order) ...[
            const SizedBox(height: 12),
            Text(exMap[exId]?.name ?? exId,
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            ...() {
              var wi = 0;
              return session.setsFor(exId).map((s) {
                final label = s.durationSec != null
                    ? '${(s.durationSec! / 60).round()} min'
                    : s.weightKg == 0
                        ? '${s.reps} reps'
                        : '${fmtKg(s.weightKg)} kg × ${s.reps}';
                final tag = switch (s.type) {
                  SetType.warmup => 'warm-up',
                  SetType.drop => 'drop',
                  SetType.failure => 'to failure',
                  SetType.normal => null,
                };
                final setLabel = s.isWarmup ? 'W-up' : 'Set ${++wi}';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(width: 48, child: Text(setLabel, style: muted)),
                      Text(label, style: theme.textTheme.bodyMedium),
                      if (tag != null && !s.isWarmup) ...[
                        const SizedBox(width: 8),
                        Text(tag, style: muted),
                      ],
                      if (s.rpe != null) ...[
                        const SizedBox(width: 8),
                        Text('RPE ${fmtKg(s.rpe!)}', style: muted),
                      ],
                    ],
                  ),
                );
              }).toList();
            }(),
          ],
        ],
      ),
    );
  }
}
