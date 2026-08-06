import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/cooldown_stretches.dart';
import '../theme.dart';
import 'loop_video.dart';

/// Guided post-workout stretch flow: one stretch at a time with its video
/// demo, a setup countdown to get into position, then the hold. Unilateral
/// stretches (quad stretch, single-leg hamstring, figure four…) run that
/// pair TWICE, once per side, so the second leg gets the same 30 s as the
/// first. Auto-advances through every phase; entirely skippable — closing
/// early is always fine.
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

/// Every hold is preceded by a setup countdown: read the steps, watch the
/// clip, get into position. Then the hold itself.
enum _Phase { setup, hold }

class _CooldownSheetState extends State<_CooldownSheet> {
  int _index = 0;

  /// 0 = first side (or the only hold), 1 = second side.
  int _side = 0;
  _Phase _phase = _Phase.setup;
  int _remaining = cooldownSetupSeconds;
  Timer? _timer;

  bool get _running => _timer != null;
  CooldownStretch get _current => widget.stretches[_index];
  bool get _isLast => _index >= widget.stretches.length - 1;
  bool get _isSetup => _phase == _Phase.setup;

  /// The other side is still owed on the current stretch.
  bool get _sidePending => _current.perSide && _side == 0;

  /// Nothing left after this phase.
  bool get _isFinalPhase => _isLast && !_sidePending && _phase == _Phase.hold;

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
    if (_isFinalPhase) {
      HapticFeedback.mediumImpact();
      // Cancel before popping: dispose only runs after the exit animation,
      // and one more tick during it would pop the summary sheet underneath.
      _timer?.cancel();
      _timer = null;
      Navigator.of(context).pop();
      return;
    }
    // Two buzzes when the hold itself starts, one for a phase that only asks
    // the lifter to move — face-down on the mat the pattern is the signal.
    HapticFeedback.mediumImpact();
    if (_isSetup) {
      Future.delayed(
          const Duration(milliseconds: 180), HapticFeedback.mediumImpact);
    }
    // Auto-advance keeps the countdown RUNNING — the lifter is mid-stretch
    // with their hands occupied; landing paused would defeat the flow.
    setState(_advance);
  }

  void _next() {
    if (_isFinalPhase) {
      _timer?.cancel();
      _timer = null;
      Navigator.of(context).pop();
      return;
    }
    // Manual skip keeps the current run/pause state.
    setState(_advance);
  }

  /// Phase order: setup → hold, then the second side (setup → hold again) if
  /// the stretch has one, then the next stretch. Wrap calls in setState.
  void _advance() {
    if (_isSetup) {
      _phase = _Phase.hold;
      _remaining = cooldownHoldSeconds;
      return;
    }
    if (_sidePending) {
      _side = 1;
      // Same position, other limb — a full setup here is dead time.
      _remaining = cooldownSwitchSeconds;
    } else {
      _index++;
      _side = 0;
      _remaining = cooldownSetupSeconds;
    }
    _phase = _Phase.setup;
  }

  /// The line under the countdown: what this phase is asking for.
  String _caption(CooldownStretch s) {
    if (_isSetup) {
      if (_side == 1) return 'switch sides — hold starts automatically';
      return 'get into position — hold starts automatically';
    }
    if (!s.perSide) return 'hold';
    return _side == 0
        ? 'hold this side — the other side gets its own $cooldownHoldSeconds s'
        : 'other side — same hold';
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
                  Text(
                      s.perSide
                          ? '${s.regionLabel} · side ${_side + 1} of 2'
                          : s.regionLabel,
                      style: muted),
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
                // Only the hold itself is "live" green; the setup countdown
                // stays neutral so a glance tells you which one is running.
                color: _running && !_isSetup ? SpotterColors.up : null,
              ),
            ),
          ),
          Center(
            child: Text(_caption(s), style: muted, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _toggle,
            icon: Icon(_running ? Icons.pause : Icons.play_arrow),
            label: Text(_running
                ? 'Pause'
                : (_isSetup ? 'Start' : 'Resume hold')),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _next,
            child: Text(_isSetup
                ? 'Start hold now'
                : (_sidePending
                    ? 'Switch sides'
                    : (_isLast ? 'Done' : 'Next stretch'))),
          ),
        ],
      ),
    );
  }
}
