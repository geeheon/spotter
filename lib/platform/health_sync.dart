import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

/// Write-only Health Connect sync: each finished workout is recorded as a
/// strength-training exercise session, so watches/other apps see the training
/// day. Everything is best effort — Health Connect missing, permission
/// denied, or any plugin error must never break the finish flow.
class HealthSync {
  static final Health _health = Health();
  static bool _configured = false;

  static Future<void> _ensureConfigured() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  /// Asks Health Connect for write access to workouts. Returns whether the
  /// permission is granted (false covers "not installed" too).
  static Future<bool> requestPermission() async {
    try {
      await _ensureConfigured();
      return await _health.requestAuthorization(
        [HealthDataType.WORKOUT],
        permissions: [HealthDataAccess.WRITE],
      );
    } catch (e) {
      debugPrint('HealthSync.requestPermission: $e');
      return false;
    }
  }

  /// Records [start]–[end] as a strength-training session titled [title].
  static Future<bool> writeWorkout({
    required DateTime start,
    required DateTime end,
    required String title,
  }) async {
    try {
      await _ensureConfigured();
      return await _health.writeWorkoutData(
        activityType: HealthWorkoutActivityType.STRENGTH_TRAINING,
        start: start,
        end: end,
        title: title,
      );
    } catch (e) {
      debugPrint('HealthSync.writeWorkout: $e');
      return false;
    }
  }
}
