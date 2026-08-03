import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/util.dart';
import '../models/enums.dart';

class LoggedSet {
  final int reps;
  final double weight;
  final double? rpe;
  final SetType type;

  /// Cardio only — minutes converted to seconds by the sheet.
  final int? durationSec;
  const LoggedSet(
      {required this.reps,
      required this.weight,
      this.rpe,
      this.type = SetType.normal,
      this.durationSec});
}

/// Manual set entry — a fast bottom sheet with steppers. Always available as a
/// first-class path (voice is layered on top later). Cardio exercises swap the
/// reps/weight steppers for a single minutes stepper.
Future<LoggedSet?> showLogSetSheet(
  BuildContext context, {
  required String exerciseName,
  required double initialWeight,
  required int initialReps,
  required double increment,
  required bool bodyweight,
  bool cardio = false,
  bool dumbbellPair = false,
  int initialDurationMin = 20,
  double? initialRpe,
  SetType initialType = SetType.normal,
  String confirmLabel = 'Log set',
}) {
  return showModalBottomSheet<LoggedSet>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _LogSetSheet(
      exerciseName: exerciseName,
      initialWeight: initialWeight,
      initialReps: initialReps,
      increment: increment,
      bodyweight: bodyweight,
      cardio: cardio,
      dumbbellPair: dumbbellPair,
      initialDurationMin: initialDurationMin,
      initialRpe: initialRpe,
      initialType: initialType,
      confirmLabel: confirmLabel,
    ),
  );
}

class _LogSetSheet extends StatefulWidget {
  final String exerciseName;
  final double initialWeight;
  final int initialReps;
  final double increment;
  final bool bodyweight;
  final bool cardio;
  final bool dumbbellPair;
  final int initialDurationMin;
  final double? initialRpe;
  final SetType initialType;
  final String confirmLabel;

  const _LogSetSheet({
    required this.exerciseName,
    required this.initialWeight,
    required this.initialReps,
    required this.increment,
    required this.bodyweight,
    required this.cardio,
    required this.dumbbellPair,
    required this.initialDurationMin,
    this.initialRpe,
    required this.initialType,
    required this.confirmLabel,
  });

  @override
  State<_LogSetSheet> createState() => _LogSetSheetState();
}

class _LogSetSheetState extends State<_LogSetSheet> {
  late int _reps = widget.initialReps;
  late double _weight = widget.initialWeight;
  late double? _rpe = widget.initialRpe;
  late int _minutes = widget.initialDurationMin;
  late SetType _type = widget.initialType;

  bool get _canLog => widget.cardio ? _minutes > 0 : _reps > 0;

  LoggedSet get _result => widget.cardio
      ? LoggedSet(reps: 0, weight: 0, rpe: _rpe, durationSec: _minutes * 60)
      : LoggedSet(reps: _reps, weight: _weight, rpe: _rpe, type: _type);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mq = MediaQuery.of(context);
    final bottomInset = mq.viewInsets.bottom + mq.viewPadding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.exerciseName, style: theme.textTheme.titleLarge),
          const SizedBox(height: 16),
          if (widget.cardio)
            _stepper(
              label: 'Time (min)',
              value: '$_minutes',
              onMinus: () =>
                  setState(() => _minutes = (_minutes - 1).clamp(0, 600)),
              onPlus: () =>
                  setState(() => _minutes = (_minutes + 1).clamp(0, 600)),
              onTapValue: () => _typeValue(
                label: 'Time (min)',
                current: '$_minutes',
                decimal: false,
                apply: (v) => _minutes = v.round().clamp(0, 600),
              ),
            )
          else ...[
            _stepper(
              label: 'Reps',
              value: '$_reps',
              onMinus: () => setState(() => _reps = (_reps - 1).clamp(0, 100)),
              onPlus: () => setState(() => _reps = (_reps + 1).clamp(0, 100)),
              onTapValue: () => _typeValue(
                label: 'Reps',
                current: '$_reps',
                decimal: false,
                apply: (v) => _reps = v.round().clamp(0, 100),
              ),
            ),
            const SizedBox(height: 12),
            _stepper(
              label: widget.bodyweight
                  ? 'Added weight (kg)'
                  : widget.dumbbellPair
                      ? 'Weight (kg, per dumbbell)'
                      : 'Weight (kg)',
              value: fmtKg(_weight),
              onMinus: () => setState(
                  () => _weight = (_weight - widget.increment).clamp(0, 1000)),
              onPlus: () => setState(
                  () => _weight = (_weight + widget.increment).clamp(0, 1000)),
              onTapValue: () => _typeValue(
                label: 'Weight (kg)',
                current: fmtKg(_weight),
                decimal: true,
                apply: (v) => _weight = v.clamp(0, 1000),
              ),
            ),
          ],
          if (!widget.cardio) ...[
            const SizedBox(height: 10),
            // Warm-ups don't count toward volume/PRs/progression; drop sets
            // count volume only. Tucked under the steppers so the default
            // (normal) path stays two taps.
            Wrap(
              spacing: 6,
              children: SetType.values
                  .map((t) => ChoiceChip(
                        label: Text(setTypeLabel(t)),
                        visualDensity: VisualDensity.compact,
                        selected: _type == t,
                        onSelected: (_) => setState(() => _type = t),
                      ))
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),
          _stepper(
            label: 'RPE (optional)',
            value: _rpe == null ? '—' : fmtKg(_rpe!),
            onMinus: () => setState(() {
              if (_rpe == null) {
                _rpe = 8;
              } else {
                final next = _rpe! - 0.5;
                _rpe = next < 5 ? null : next;
              }
            }),
            onPlus: () => setState(
                () => _rpe = ((_rpe ?? 6.5) + 0.5).clamp(5, 10).toDouble()),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: !_canLog
                ? null
                : () => Navigator.of(context).pop(_result),
            icon: const Icon(Icons.check),
            label: Text(widget.confirmLabel),
          ),
        ],
      ),
    );
  }

  /// Numeric keypad entry for a stepper value — 16 taps of +2.5 kg is no way
  /// to get from 20 to 60.
  Future<void> _typeValue({
    required String label,
    required String current,
    required bool decimal,
    required void Function(double v) apply,
  }) async {
    final ctrl = TextEditingController(text: current);
    ctrl.selection =
        TextSelection(baseOffset: 0, extentOffset: ctrl.text.length);
    final entered = await showDialog<double>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: Text(label),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
                RegExp(decimal ? r'[\d.]' : r'\d')),
          ],
          onSubmitted: (_) =>
              Navigator.of(dctx).pop(double.tryParse(ctrl.text)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dctx).pop(null),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () =>
                  Navigator.of(dctx).pop(double.tryParse(ctrl.text)),
              child: const Text('OK')),
        ],
      ),
    );
    ctrl.dispose();
    if (entered != null && mounted) setState(() => apply(entered));
  }

  Widget _stepper({
    required String label,
    required String value,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
    VoidCallback? onTapValue,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
            child: Text(label,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
        _HoldIconButton(onTick: onMinus, icon: Icons.remove),
        SizedBox(
          width: 64,
          child: InkWell(
            onTap: onTapValue,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(value,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600)),
            ),
          ),
        ),
        _HoldIconButton(onTick: onPlus, icon: Icons.add),
      ],
    );
  }
}

/// Filled-tonal icon button that auto-repeats while held down.
class _HoldIconButton extends StatefulWidget {
  final VoidCallback onTick;
  final IconData icon;
  const _HoldIconButton({required this.onTick, required this.icon});

  @override
  State<_HoldIconButton> createState() => _HoldIconButtonState();
}

class _HoldIconButtonState extends State<_HoldIconButton> {
  Timer? _timer;

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(
        const Duration(milliseconds: 110), (_) => widget.onTick());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: (_) => _start(),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: IconButton.filledTonal(
          onPressed: widget.onTick, icon: Icon(widget.icon)),
    );
  }
}
