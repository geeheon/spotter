/// Formats a weight, dropping the decimal for whole numbers (60, 62.5).
String fmtKg(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Formats a duration as m:ss (1:38). For short spans like rest timers.
String mmss(Duration d) {
  final s = d.inSeconds.abs();
  final m = s ~/ 60;
  final r = s % 60;
  return '$m:${r.toString().padLeft(2, '0')}';
}

/// Formats a duration in h/m/s units ("1h 24m 29s", "45m 12s", "38s").
/// For session-length spans, where "1424:29" reads as nonsense.
String hms(Duration d) {
  final s = d.inSeconds.abs();
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final r = s % 60;
  if (h > 0) return '${h}h ${m}m ${r}s';
  if (m > 0) return '${m}m ${r}s';
  return '${r}s';
}
