/// Helpers for reading dynamic Firestore values without importing
/// cloud_firestore into the model layer. Firestore returns a `Timestamp` for
/// date fields; we duck-type `.toDate()` to avoid the dependency here.
DateTime? asDateTime(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  try {
    final d = (v as dynamic).toDate();
    return d is DateTime ? d : null;
  } catch (_) {
    return null; // one bad field skips a row instead of failing the whole stream
  }
}

double asDouble(dynamic v, [double fallback = 0]) =>
    v == null ? fallback : (v as num).toDouble();

double? asDoubleOrNull(dynamic v) => v == null ? null : (v as num).toDouble();

int asInt(dynamic v, [int fallback = 0]) =>
    v == null ? fallback : (v as num).toInt();

int? asIntOrNull(dynamic v) => v == null ? null : (v as num).toInt();
