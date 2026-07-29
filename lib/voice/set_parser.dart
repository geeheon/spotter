import 'number_words.dart';

/// Result of parsing a short spoken (or typed) set utterance. Any field may be
/// null when it couldn't be confidently extracted — the UI always shows a
/// confirm/edit sheet pre-filled with whatever was found.
class ParsedSet {
  final int? reps;
  final double? weightKg;
  final double? rpe;
  final double confidence; // 0..1
  final String transcript;

  const ParsedSet({
    this.reps,
    this.weightKg,
    this.rpe,
    required this.confidence,
    required this.transcript,
  });

  bool get hasRepsAndWeight => reps != null && weightKg != null;
}

const _weightUnit =
    r'(kgs|kg|kilograms|kilogram|kilos|kilo|pounds|pound|lbs|lb)';

/// Parses a short set utterance locally (no network). Examples:
///   "five by five sixty five kilos rpe seven" -> reps 5, 65 kg, rpe 7
///   "135 for 8"                                -> 135 kg, reps 8
///   "8 reps 60 kilos felt easy"                -> reps 8, 60 kg
ParsedSet parseSetUtterance(String transcript) {
  final raw = transcript.trim();
  // "sixty-five" -> "sixty five" so hyphenated number words normalize too.
  var s = normalizeNumberWords(raw.toLowerCase().replaceAll('-', ' '));
  // "5x5" / "5 x 5" -> "5 by 5"
  s = s.replaceAllMapped(
      RegExp(r'(\d)\s*[x×]\s*(\d)'), (m) => '${m[1]} by ${m[2]}');

  int? reps;
  double? weight;
  double? rpe;
  var conf = 0.0;

  String blank(String input, RegExpMatch m) =>
      input.replaceRange(m.start, m.end, ' ');

  // RPE
  final rpeM = RegExp(r'\brpe\s*(\d+(?:\.\d+)?)').firstMatch(s);
  if (rpeM != null) {
    rpe = double.parse(rpeM.group(1)!);
    s = blank(s, rpeM);
    conf += 0.1;
  }

  // Weight with an explicit unit.
  final wM = RegExp('(\\d+(?:\\.\\d+)?)\\s*$_weightUnit\\b').firstMatch(s);
  if (wM != null) {
    final v = double.parse(wM.group(1)!);
    final unit = wM.group(2)!;
    weight = (unit.startsWith('lb') || unit.startsWith('pound')) ? _lbToKg(v) : v;
    s = blank(s, wM);
    conf += 0.5;
  }

  // Reps with an explicit label.
  final rM = RegExp(r'(\d+)\s*reps?\b').firstMatch(s);
  if (rM != null) {
    reps = int.parse(rM.group(1)!);
    s = blank(s, rM);
    conf += 0.5;
  }

  // "W for R" (e.g. "135 for 8").
  if (weight == null || reps == null) {
    final m = RegExp(r'(\d+(?:\.\d+)?)\s*for\s*(\d+)').firstMatch(s);
    if (m != null) {
      weight ??= double.parse(m.group(1)!);
      reps ??= int.parse(m.group(2)!);
      s = blank(s, m);
      conf += 0.4;
    }
  }

  // "R at W" (e.g. "8 at 60").
  if (weight == null || reps == null) {
    final m = RegExp(r'(\d+)\s*at\s*(\d+(?:\.\d+)?)').firstMatch(s);
    if (m != null) {
      reps ??= int.parse(m.group(1)!);
      weight ??= double.parse(m.group(2)!);
      s = blank(s, m);
      conf += 0.4;
    }
  }

  // "A by B": usually sets-by-reps ("5 by 5"), but a large A with a small B is
  // gym-speak for weight-by-reps ("65 by 5") — don't silently drop the weight.
  if (reps == null) {
    final m = RegExp(r'(\d+(?:\.\d+)?)\s*by\s*(\d+)').firstMatch(s);
    if (m != null) {
      final a = double.parse(m.group(1)!);
      final b = int.parse(m.group(2)!);
      if (weight == null && a > 30 && b <= 15) {
        weight = a;
        reps = b;
        conf += 0.35;
      } else {
        reps = b;
        conf += 0.2;
      }
      s = blank(s, m);
    }
  }

  // Whatever bare numbers remain.
  final remaining = RegExp(r'\d+(?:\.\d+)?')
      .allMatches(s)
      .map((m) => double.parse(m.group(0)!))
      .toList();

  if (reps == null && weight == null) {
    if (remaining.length >= 2) {
      remaining.sort();
      weight = remaining.last;
      reps = remaining.first.round();
      conf += 0.15;
    } else if (remaining.length == 1) {
      final v = remaining.first;
      if (v <= 30 && v == v.roundToDouble()) {
        reps = v.round();
      } else {
        weight = v;
      }
      conf += 0.1;
    }
  } else if (reps == null && remaining.isNotEmpty) {
    final cand = remaining.firstWhere(
        (v) => v == v.roundToDouble() && v <= 50,
        orElse: () => remaining.first);
    reps = cand.round();
    conf += 0.2;
  } else if (weight == null && remaining.isNotEmpty) {
    weight = remaining.first;
    conf += 0.2;
  }

  return ParsedSet(
    reps: reps,
    weightKg: weight,
    rpe: rpe,
    confidence: conf.clamp(0.0, 1.0),
    transcript: raw,
  );
}

double _lbToKg(double lb) {
  final kg = lb * 0.45359237;
  return (kg * 2).round() / 2; // nearest 0.5 kg
}
