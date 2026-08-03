import 'package:flutter/services.dart';

/// Rest-timer chime + "rest done" notification through a MethodChannel — same
/// no-plugin pattern as [Speaker] and [ScreenAwake]. Everything is best
/// effort: a missing permission or engine must never break a workout.
class Notify {
  static const _channel = MethodChannel('spotter/notify');

  /// Short double beep that works with the screen off / phone in a pocket.
  static Future<void> chime() async {
    try {
      await _channel.invokeMethod('chime');
    } catch (_) {}
  }

  /// Posts (or replaces) the rest-done notification — used when the app is
  /// backgrounded so the cue still reaches the lifter.
  static Future<void> restDone(String title, String body) async {
    try {
      await _channel.invokeMethod('notifyRest', {'title': title, 'body': body});
    } catch (_) {}
  }

  /// Clears the rest notification (back in the app, or workout over).
  static Future<void> cancel() async {
    try {
      await _channel.invokeMethod('cancelRest');
    } catch (_) {}
  }

  /// Asks for POST_NOTIFICATIONS on Android 13+ (no-op below). Safe to call
  /// repeatedly; the system only prompts while it's still undecided.
  static Future<void> requestPermission() async {
    try {
      await _channel.invokeMethod('requestPermission');
    } catch (_) {}
  }
}
