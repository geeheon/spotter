import '../models/models.dart';
import '../voice/set_parser.dart';
import 'report_data.dart';

/// Cost of a single LLM call, surfaced to the user (BYOK — they pay the provider).
class CostInfo {
  final int promptTokens;
  final int completionTokens;
  final double usd;
  const CostInfo({
    required this.promptTokens,
    required this.completionTokens,
    required this.usd,
  });

  String get label {
    final cost = usd >= 0.0001 ? '\$${usd.toStringAsFixed(4)}' : '<\$0.0001';
    return '$cost · ${promptTokens + completionTokens} tokens';
  }
}

class CoachingResult {
  final String text;
  final CostInfo? cost;
  const CoachingResult(this.text, {this.cost});
}

/// Layer-B interface. Implemented by DeepSeek now; other providers can be added
/// behind this later without touching the UI.
/// Inputs for AI program generation.
class ProgramRequest {
  final Profile profile;
  final List<Exercise> library;

  /// Owned equipment classes from the my-equipment picker, so the model can
  /// reason about what the athlete actually has.
  final List<String> equipment;
  const ProgramRequest(
      {required this.profile, required this.library, this.equipment = const []});
}

class GeneratedProgram {
  final Program program;
  final CostInfo? cost;
  const GeneratedProgram(this.program, {this.cost});
}

abstract class CoachingProvider {
  String get name;

  /// Narrative synthesis of the deterministic weekly snapshot.
  Future<CoachingResult> weeklyReport(WeeklyReportData data);

  /// Free-form Q&A, grounded in the user's recent training context.
  Future<CoachingResult> ask(String question, WeeklyReportData context);

  /// Low-confidence voice fallback: turn a messy transcript into a set.
  Future<ParsedSet?> parseTranscript(String transcript);

  /// Proposes a tailored program from the user's profile + exercise library.
  /// The user reviews and locks it in; it then runs deterministically.
  /// Returns null if generation fails.
  Future<GeneratedProgram?> generateProgram(ProgramRequest request);

  /// A short, in-session reaction to the latest set. The caller supplies the
  /// deterministic facts as [situation]; the provider only phrases them.
  Future<CoachingResult> coachSet(String situation);
}
