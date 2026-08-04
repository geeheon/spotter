import 'package:flutter/material.dart';

import 'voice_service.dart';

/// Shows a push-to-talk capture sheet and resolves to the final transcript
/// (or null if cancelled / unavailable).
Future<String?> showVoiceCaptureSheet(BuildContext context, VoiceService voice) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (_) => _VoiceCaptureSheet(voice: voice),
  );
}

class _VoiceCaptureSheet extends StatefulWidget {
  final VoiceService voice;
  const _VoiceCaptureSheet({required this.voice});

  @override
  State<_VoiceCaptureSheet> createState() => _VoiceCaptureSheetState();
}

class _VoiceCaptureSheetState extends State<_VoiceCaptureSheet> {
  String _text = '';
  String? _error;
  bool _ready = false;
  bool _done = false;
  bool _failed = false; // heard nothing — offer retry instead of vanishing

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    setState(() {
      _failed = false;
      _error = null;
      _text = '';
    });
    final ok = await widget.voice.init();
    if (!mounted) return;
    if (!ok) {
      setState(() => _error =
          'Microphone or speech recognition is unavailable. Use manual entry.');
      return;
    }
    setState(() => _ready = true);
    await widget.voice.start(
      onResult: (text, isFinal) {
        if (!mounted) return;
        setState(() => _text = text);
        if (isFinal && text.trim().isNotEmpty) _finish(text);
      },
      onStatus: (s) {
        if (!mounted) return;
        if ((s == 'done' || s == 'notListening') && !_done) {
          // An empty transcript (mumble, mic miss, error_no_match) used to pop
          // the sheet silently — show a retry state instead.
          if (_text.trim().isEmpty) {
            setState(() => _failed = true);
          } else {
            _finish(_text);
          }
        }
      },
      onError: (e) {
        if (mounted) setState(() => _error = e);
      },
    );
  }

  void _finish(String text) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(text);
  }

  @override
  void dispose() {
    widget.voice.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final navInset = MediaQuery.of(context).viewPadding.bottom;
    final unavailable = _error != null && !_ready;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 4, 24, 32 + navInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
              _failed || unavailable
                  ? Icons.mic_off
                  : Icons.mic,
              size: 48,
              color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text(
              unavailable
                  ? _error!
                  : _failed
                      ? 'Didn\'t catch that'
                      : (_ready ? 'Listening…' : 'Starting…'),
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          if (!unavailable)
            Text(
              _failed
                  ? 'Speak once the mic is on — e.g. "8 reps 60 kilos rpe 7"'
                  : _text.isEmpty
                      ? 'Say e.g. "8 reps 60 kilos rpe 7"'
                      : _text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                  color: _text.isEmpty
                      ? theme.colorScheme.onSurfaceVariant
                      : theme.colorScheme.onSurface),
            ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  child: const Text('Cancel')),
              if (_failed)
                FilledButton.icon(
                  // Finite min width — the theme's Size.fromHeight(52) would
                  // otherwise demand infinite width and overflow this Row.
                  style:
                      FilledButton.styleFrom(minimumSize: const Size(64, 44)),
                  onPressed: _begin,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                )
              else if (_error == null && _ready)
                FilledButton.icon(
                  style:
                      FilledButton.styleFrom(minimumSize: const Size(64, 44)),
                  onPressed: () async {
                    await widget.voice.stop();
                    _finish(_text);
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('Done'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
