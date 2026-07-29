import 'package:flutter/services.dart';

/// Speaks coaching lines aloud through Android's built-in TTS engine, so the
/// phone can sit on the floor and still coach. No plugin — see MainActivity.kt.
class Speaker {
  static const _channel = MethodChannel('spotter/tts');

  /// Speaks [text], replacing anything currently being spoken. Silently does
  /// nothing if TTS is unavailable — never break a workout over a voice line.
  static Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await _channel.invokeMethod('speak', {'text': text});
    } catch (_) {
      // Best effort only.
    }
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod('stop');
    } catch (_) {
      // Best effort only.
    }
  }
}
