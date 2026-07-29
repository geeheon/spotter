import 'package:flutter/services.dart';

/// Toggles Android's FLAG_KEEP_SCREEN_ON so the display stays lit during an
/// active workout (chalky hands shouldn't have to unlock a phone mid-session).
class ScreenAwake {
  static const _channel = MethodChannel('spotter/screen');

  static Future<void> enable() => _set(true);
  static Future<void> disable() => _set(false);

  static Future<void> _set(bool on) async {
    try {
      await _channel.invokeMethod('keepAwake', on);
    } catch (_) {
      // Best effort — a failed platform call must never break the workout.
    }
  }
}
