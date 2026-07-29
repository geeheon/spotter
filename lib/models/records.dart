import 'converters.dart';

/// One dated scale-weight measurement (users/{uid}/bodyweight).
class BodyweightEntry {
  final String id;
  final DateTime date;
  final double kg;

  const BodyweightEntry({
    required this.id,
    required this.date,
    required this.kg,
  });

  factory BodyweightEntry.fromMap(String id, Map<String, dynamic> m) =>
      BodyweightEntry(
        id: id,
        date: asDateTime(m['date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        kg: asDouble(m['kg']),
      );

  Map<String, dynamic> toMap() => {'date': date, 'kg': kg};
}

/// A saved coach report for one training week
/// (users/{uid}/weekly_reports/{weekStart}), so past weeks read back as a
/// training journal instead of being regenerated — and paid for — every view.
class WeeklyReport {
  /// Monday of the week, formatted yyyy-MM-dd — also the document id.
  final String id;
  final DateTime weekStart;
  final String text;

  /// 'llm' when DeepSeek wrote it, 'rule' for the deterministic summary.
  final String source;
  final DateTime? createdAt;
  final double? costUsd;

  const WeeklyReport({
    required this.id,
    required this.weekStart,
    required this.text,
    required this.source,
    this.createdAt,
    this.costUsd,
  });

  bool get isAi => source == 'llm';

  factory WeeklyReport.fromMap(String id, Map<String, dynamic> m) =>
      WeeklyReport(
        id: id,
        weekStart: asDateTime(m['week_start']) ??
            DateTime.fromMillisecondsSinceEpoch(0),
        text: m['text'] as String? ?? '',
        source: m['source'] as String? ?? 'rule',
        createdAt: asDateTime(m['created_at']),
        costUsd: asDoubleOrNull(m['cost_usd']),
      );

  Map<String, dynamic> toMap() => {
        'week_start': weekStart,
        'text': text,
        'source': source,
        'created_at': createdAt,
        'cost_usd': costUsd,
      };
}

/// All-time personal record for one exercise (users/{uid}/prs/{exerciseId}).
/// Weighted lifts track best estimated 1RM; zero-load bodyweight movements
/// track best reps. Updated when a workout is finished.
class PrRecord {
  final String exerciseId;
  final double est1RM;
  final double weightKg;
  final int reps; // reps of the est-1RM best set
  final DateTime? date;
  final int bestReps; // best single-set reps at 0 kg (bodyweight movements)
  final DateTime? bestRepsDate;

  const PrRecord({
    required this.exerciseId,
    this.est1RM = 0,
    this.weightKg = 0,
    this.reps = 0,
    this.date,
    this.bestReps = 0,
    this.bestRepsDate,
  });

  factory PrRecord.fromMap(String id, Map<String, dynamic> m) => PrRecord(
        exerciseId: id,
        est1RM: asDouble(m['est_1rm']),
        weightKg: asDouble(m['weight_kg']),
        reps: asInt(m['reps']),
        date: asDateTime(m['date']),
        bestReps: asInt(m['best_reps']),
        bestRepsDate: asDateTime(m['best_reps_date']),
      );

  Map<String, dynamic> toMap() => {
        'est_1rm': est1RM,
        'weight_kg': weightKg,
        'reps': reps,
        'date': date,
        'best_reps': bestReps,
        'best_reps_date': bestRepsDate,
      };
}
