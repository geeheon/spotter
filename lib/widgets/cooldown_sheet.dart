import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/cooldown_stretches.dart';
import '../theme.dart';
import 'loop_video.dart';

/// Guided post-workout stretch flow: one stretch at a time with its video
/// demo and a hold countdown. Auto-advances on completion; entirely
/// skippable — closing early is always fine.
Future<void> showCooldownSheet(
    BuildContext context, List<CooldownStretch> stretches) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _CooldownSheet(stretches: stretches),
  );
}

class _CooldownSheet extends StatefulWidget {
  final List<CooldownStretch> stretches;
  const _CooldownSheet({required this.stretches});

  @override
  State<_CooldownSheet> createState() => _CooldownSheetState();
}

class _CooldownSheetState extends State<_CooldownSheet> {
  int _index = 0;
  int _remaining = cooldownHoldSeconds;
  Timer? _timer;

  bool get _running => _timer != null;
  CooldownStretch get _current => widget.stretches[_index];
  bool get _isLast => _index >= widget.stretches.length - 1;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _timer = null);
      return;
    }
    setState(() {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    });
  }

  void _tick() {
    if (_remaining > 1) {
      setState(() => _remaining--);
      return;
    }
    HapticFeedback.mediumImpact();
    if (_isLast) {
      // Cancel before popping: dispose only runs after the exit animation,
      // and one more tick during it would pop the summary sheet underneath.
      _timer?.cancel();
      _timer = null;
      Navigator.of(context).pop();
    } else {
      // Auto-advance keeps the countdown RUNNING — the lifter is mid-stretch
      // with their hands occupied; landing paused would defeat the flow.
      setState(() {
        _index++;
        _remaining = cooldownHoldSeconds;
      });
    }
  }

  void _next() {
    if (_isLast) {
      _timer?.cancel();
      _timer = null;
      Navigator.of(context).pop();
      return;
    }
    // Manual skip keeps the current run/pause state.
    setState(() {
      _index++;
      _remaining = cooldownHoldSeconds;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = _current;
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Cool-down',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ),
              Text('${_index + 1} / ${widget.stretches.length}', style: muted),
            ],
          ),
          const SizedBox(height: 12),
          // Demo, name and written steps scroll; the countdown and controls
          // below stay pinned — mid-stretch the lifter's hands are occupied
          // and the timer must never be the thing that scrolled away.
          Flexible(
            child: SingleChildScrollView(
              // Reset the scroll offset for each stretch, or step 4 of the
              // previous one is what greets the next.
              key: ValueKey(s.exercise.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Clips are drawn on white — same white card as the info
                  // sheet.
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SizedBox(
                      height: 260,
                      // Keyed so the player is rebuilt for each stretch.
                      child: KeyedSubtree(
                        key: ValueKey(s.exercise.id),
                        child: LoopVideo(
                            asset: s.exercise.video!, thumb: s.exercise.thumb),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(s.exercise.name,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  Text(s.regionLabel, style: muted),
                  // The video shows the shape; the steps say how to get into
                  // it. A handful of entries ship none — then the clip alone
                  // has to carry it.
                  if (s.exercise.steps.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    for (var i = 0; i < s.exercise.steps.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 22,
                              child: Text('${i + 1}.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                      color:
                                          theme.colorScheme.onSurfaceVariant)),
                            ),
                            Expanded(
                              child: Text(s.exercise.steps[i],
                                  style: theme.textTheme.bodyMedium),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '$_remaining s',
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: _running ? SpotterColors.up : null,
              ),
            ),
          ),
          Center(
            child: Text(
              'hold — sides with a left/right version get '
              '$cooldownHoldSeconds s each',
              style: muted,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _toggle,
            icon: Icon(_running ? Icons.pause : Icons.play_arrow),
            label: Text(_running ? 'Pause' : 'Start hold'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _next,
            child: Text(_isLast ? 'Done' : 'Next stretch'),
          ),
        ],
      ),
    );
  }
}
