import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../state/providers.dart';

/// Shows an AI-proposed program for review. Pops `true` if the user locks it in.
class ProgramPreviewScreen extends ConsumerWidget {
  final Program program;
  final String? costLabel;
  const ProgramPreviewScreen(
      {super.key, required this.program, this.costLabel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final exMap = ref.watch(exerciseMapProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Proposed program')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(program.name, style: theme.textTheme.headlineSmall),
          if (program.rotation.isNotEmpty)
            Text('Rotation: ${program.rotation.join(" → ")}',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          ...program.days.map((d) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.focus.isEmpty ? d.name : '${d.name} · ${d.focus}',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      ...d.slots.map((s) {
                        final name = exMap[s.exerciseId]?.name ?? s.exerciseId;
                        final reps = s.repLow == s.repHigh
                            ? '${s.repLow}'
                            : '${s.repLow}–${s.repHigh}';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text('•  $name — ${s.sets} sets of $reps reps'),
                        );
                      }),
                    ],
                  ),
                ),
              )),
          if (costLabel != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(costLabel!,
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.check),
                  label: const Text('Use this'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
