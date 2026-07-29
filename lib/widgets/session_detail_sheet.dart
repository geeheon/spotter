import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/history.dart';
import '../engine/engine.dart';
import '../models/models.dart';

/// Read-only breakdown of a past session: per-exercise sets, volume, duration,
/// and the note taken at finish.
Future<void> showSessionDetailSheet(
  BuildContext context, {
  required SessionData session,
  required Map<String, Exercise> exMap,
  required String dayName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SessionDetailSheet(
        session: session, exMap: exMap, dayName: dayName),
  );
}

class _SessionDetailSheet extends StatelessWidget {
  final SessionData session;
  final Map<String, Exercise> exMap;
  final String dayName;

  const _SessionDetailSheet({
    required this.session,
    required this.exMap,
    required this.dayName,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final w = session.workout;
    final volume = sessionVolume(toEntries(session.sets)).round();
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
          Text(dayName,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600)),
          Text(
            [
              DateFormat('EEEE d MMMM').format(w.date),
              if (duration != null) '${mmss(duration)} long',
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
            ...session.setsFor(exId).asMap().entries.map((e) {
              final s = e.value;
              final label = s.weightKg == 0
                  ? '${s.reps} reps'
                  : '${fmtKg(s.weightKg)} kg × ${s.reps}';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(
                        width: 48,
                        child:
                            Text('Set ${e.key + 1}', style: muted)),
                    Text(label, style: theme.textTheme.bodyMedium),
                    if (s.rpe != null) ...[
                      const SizedBox(width: 8),
                      Text('RPE ${fmtKg(s.rpe!)}', style: muted),
                    ],
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
