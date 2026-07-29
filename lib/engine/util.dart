/// Formats a weight, dropping the decimal for whole numbers (60, 62.5).
String fmtKg(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Formats a duration as m:ss (1:38).
String mmss(Duration d) {
  final s = d.inSeconds.abs();
  final m = s ~/ 60;
  final r = s % 60;
  return '$m:${r.toString().padLeft(2, '0')}';
}
