import 'package:flutter/services.dart';

/// Hands a generated file (CSV export) to the Android share sheet via a
/// MethodChannel — the native side writes it to the cache dir and fires
/// ACTION_SEND through a FileProvider. No plugin.
class ShareFile {
  static const _channel = MethodChannel('spotter/share');

  /// Returns false when sharing could not start (so the caller can snackbar).
  static Future<bool> shareText({
    required String filename,
    required String mimeType,
    required String content,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareTextFile', {
        'filename': filename,
        'mimeType': mimeType,
        'content': content,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
