import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../engine/util.dart';
import '../models/models.dart';
import '../voice/set_parser.dart';
import 'coaching_provider.dart';
import 'report_data.dart';

class CoachingException implements Exception {
  final String message;
  CoachingException(this.message);
  @override
  String toString() => message;
}

/// DeepSeek implementation of [CoachingProvider] — OpenAI-compatible chat API,
/// called directly from the device with the user's key (BYOK).
class DeepSeekProvider implements CoachingProvider {
  final String apiKey;
  final http.Client _client;

  DeepSeekProvider(this.apiKey, {http.Client? client})
      : _client = client ?? http.Client();

  /// Frees the underlying connection pool when the provider is replaced
  /// (e.g. the key changes).
  void dispose() => _client.close();

  static final Uri _endpoint =
      Uri.parse('https://api.deepseek.com/chat/completions');
  static const _model = 'deepseek-chat';
  // Approximate DeepSeek pricing (USD per 1M tokens); surfaced as an estimate.
  static const _inPricePerM = 0.27;
  static const _outPricePerM = 1.10;

  @override
  String get name => 'DeepSeek';

  @override
  Future<CoachingResult> weeklyReport(WeeklyReportData data) {
    return _chat([
      {'role': 'system', 'content': _system},
      {'role': 'user', 'content': _reportPrompt(data)},
    ]);
  }

  @override
  Future<CoachingResult> ask(String question, WeeklyReportData context) {
    return _chat([
      {'role': 'system', 'content': _system},
      {
        'role': 'user',
        'content':
            'My recent training:\n${_contextSummary(context)}\n\nQuestion: $question'
      },
    ]);
  }

  @override
  Future<ParsedSet?> parseTranscript(String transcript) async {
    final res = await _chat([
      {
        'role': 'system',
        'content':
            'Extract ONE strength set from the text as strict JSON only, no prose: '
                '{"reps": int, "weight_kg": number, "rpe": number or null}.'
      },
      {'role': 'user', 'content': transcript},
    ], maxTokens: 80, temperature: 0);
    try {
      final m = jsonDecode(extractJsonObject(res.text)) as Map<String, dynamic>;
      final reps = (m['reps'] as num?)?.toInt();
      final weight = (m['weight_kg'] as num?)?.toDouble();
      if (reps == null && weight == null) return null;
      return ParsedSet(
        reps: reps,
        weightKg: weight,
        rpe: (m['rpe'] as num?)?.toDouble(),
        confidence: 0.6,
        transcript: transcript,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<GeneratedProgram?> generateProgram(ProgramRequest request) async {
    final res = await _chat([
      {'role': 'system', 'content': _programSystem},
      {'role': 'user', 'content': _programPrompt(request)},
    ], maxTokens: 1400, temperature: 0.4, timeout: const Duration(seconds: 90));
    final program =
        parseProgramJson(res.text, request.library.map((e) => e.id).toSet());
    if (program == null) return null;
    return GeneratedProgram(program, cost: res.cost);
  }

  static const _programSystem =
      'You are a strength coach. Output a training program as STRICT JSON only — '
      'no prose, no markdown fences.';

  String _programPrompt(ProgramRequest r) {
    final p = r.profile;
    final ex = r.library
        .map((e) => '${e.id} (${e.name}, ${e.primaryMuscle})')
        .join('; ');
    return 'Design a ${p.daysPerWeek}-day strength program.\n'
        'Athlete: ${p.sex.isEmpty ? 'sex unspecified' : p.sex}, '
        '${p.weightKg?.round() ?? '?'} kg, goal ${p.goal.name}.\n'
        '${r.equipment.isEmpty ? '' : 'Equipment on hand: ${r.equipment.join(', ')}.\n'}'
        'Use ONLY these exercise ids: $ex\n'
        'Rules: each day has 4-6 exercises; compound lifts first; 2-4 sets each; '
        'rep ranges suit the goal (strength ~4-6, hypertrophy ~8-15, fatLoss '
        '~10-15 full-body with short rests). Balance the '
        'week across push/pull/legs. Provide a rotation like ["A","B","A","C"].\n'
        'Return JSON exactly in this shape:\n'
        '{"name":"...","rotation":["A","B"],"days":[{"id":"A","name":"Workout A",'
        '"focus":"lower","slots":[{"exercise_id":"squat","sets":4,"rep_low":5,'
        '"rep_high":6}]}]}';
  }

  @override
  Future<CoachingResult> coachSet(String situation) {
    return _chat([
      {
        'role': 'system',
        'content':
            'You are a strength coach speaking to a lifter mid-workout. In ONE or '
                'TWO short, punchy sentences, react to their last set and tell them '
                'what to do on the next one. Specific and encouraging. No markdown, '
                'no preamble.'
      },
      {'role': 'user', 'content': situation},
    ], maxTokens: 90, temperature: 0.6);
  }

  Future<CoachingResult> _chat(List<Map<String, String>> messages,
      {int maxTokens = 600,
      double temperature = 0.7,
      Duration timeout = const Duration(seconds: 25)}) async {
    http.Response resp;
    try {
      resp = await _client
          .post(
            _endpoint,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode({
              'model': _model,
              'messages': messages,
              'max_tokens': maxTokens,
              'temperature': temperature,
              'stream': false,
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw CoachingException(
          'DeepSeek timed out — check your connection and try again. '
          'Logging still works without it.');
    } catch (e) {
      throw CoachingException('No connection to DeepSeek — logging still '
          'works, coaching will return when you\'re back online.');
    }
    if (resp.statusCode != 200) {
      throw CoachingException(switch (resp.statusCode) {
        401 => 'DeepSeek rejected the API key — double-check it in Settings.',
        402 => 'DeepSeek balance is empty — top up at platform.deepseek.com.',
        429 => 'DeepSeek is rate-limiting — wait a moment and try again.',
        >= 500 => 'DeepSeek is having trouble right now — try again later. '
            'Your logging still works.',
        _ => 'DeepSeek returned ${resp.statusCode}. Check your API key and balance.',
      });
    }
    return parseChatResponse(utf8.decode(resp.bodyBytes));
  }

  // --- pure helpers (unit-tested without the network) ---

  /// Parses an OpenAI-compatible chat completion body into text + cost.
  static CoachingResult parseChatResponse(String body) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      // A 200 with a non-JSON body (captive portal, proxy error page) should
      // read as a coaching hiccup, not a raw FormatException.
      throw CoachingException('Unexpected response from DeepSeek — try again.');
    }
    final choices = data['choices'] as List?;
    if (choices == null || choices.isEmpty) {
      throw CoachingException('Empty response from DeepSeek.');
    }
    final content = (choices.first as Map)['message']?['content'] as String?;
    if (content == null) {
      throw CoachingException('Empty response from DeepSeek.');
    }
    final text = content.trim();
    CostInfo? cost;
    final usage = data['usage'] as Map<String, dynamic>?;
    if (usage != null) {
      final pt = (usage['prompt_tokens'] as num?)?.toInt() ?? 0;
      final ct = (usage['completion_tokens'] as num?)?.toInt() ?? 0;
      cost = CostInfo(
        promptTokens: pt,
        completionTokens: ct,
        usd: pt / 1e6 * _inPricePerM + ct / 1e6 * _outPricePerM,
      );
    }
    return CoachingResult(text, cost: cost);
  }

  static const _system =
      'You are Spotter, a concise and encouraging strength coach. The numbers, '
      'progression calls, and rest/fatigue flags are already computed for you — '
      'your job is natural-language synthesis, not arithmetic. Be specific, warm '
      'and brief. Never invent numbers the data does not contain. No medical advice. '
      'Write in plain text: no markdown, no ** or # symbols — the app does not '
      'render them. Short paragraphs and simple "- " lists are fine.';

  String _reportPrompt(WeeklyReportData d) {
    final b = StringBuffer();
    b.writeln(
        'Write a short, motivating weekly training report. Goal: ${d.goal.name}.');
    b.writeln(
        'Sessions: ${d.sessionCount}. Total volume: ${d.totalVolume.round()} kg.');
    b.writeln('Per lift (top set this week, then the next-session call):');
    for (final l in d.lifts) {
      b.writeln(
          '- ${l.name}: ${fmtKg(l.topWeightKg)} kg x ${l.topReps}, est 1RM ${l.est1RM.round()} kg. Call: ${l.next.rationale}');
    }
    return b.toString();
  }

  String _contextSummary(WeeklyReportData d) {
    if (d.isEmpty) return '(no recent sessions)';
    return d.lifts
        .map((l) =>
            '${l.name}: ${fmtKg(l.topWeightKg)} kg x ${l.topReps}, next ${fmtKg(l.next.recommendedWeightKg)} kg')
        .join('\n');
  }
}

/// Extracts the first balanced {...} block from [text] (LLMs sometimes wrap
/// JSON in prose despite instructions).
String extractJsonObject(String text) {
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end <= start) return '{}';
  return text.substring(start, end + 1);
}

/// Parses an AI-generated program, dropping any slot whose exercise id is not
/// in [validIds]. Returns null if nothing usable remains.
Program? parseProgramJson(String text, Set<String> validIds) {
  try {
    final m = jsonDecode(extractJsonObject(text)) as Map<String, dynamic>;
    final days = <ProgramDay>[];
    for (final d in (m['days'] as List? ?? const [])) {
      final dm = Map<String, dynamic>.from(d as Map);
      final slots = <ProgramSlot>[];
      for (final s in (dm['slots'] as List? ?? const [])) {
        final sm = Map<String, dynamic>.from(s as Map);
        final id = sm['exercise_id'] as String?;
        if (id == null || !validIds.contains(id)) continue;
        slots.add(ProgramSlot(
          exerciseId: id,
          sets: (sm['sets'] as num?)?.toInt() ?? 3,
          repLow: (sm['rep_low'] as num?)?.toInt() ?? 8,
          repHigh: (sm['rep_high'] as num?)?.toInt() ?? 12,
        ));
      }
      if (slots.isEmpty) continue;
      final letter = String.fromCharCode(65 + days.length);
      final rawId = (dm['id'] as String?)?.trim();
      days.add(ProgramDay(
        id: (rawId != null && rawId.isNotEmpty) ? rawId : letter,
        name: (dm['name'] as String?) ?? 'Workout $letter',
        focus: (dm['focus'] as String?) ?? '',
        slots: slots,
      ));
    }
    if (days.isEmpty) return null;
    // Keep only rotation entries that point at a surviving day id.
    final validDayIds = days.map((d) => d.id).toSet();
    final rotation = (m['rotation'] as List?)
        ?.map((e) => e.toString())
        .where(validDayIds.contains)
        .toList();
    return Program(
      id: 'main',
      name: (m['name'] as String?) ?? 'AI program',
      rotation: (rotation == null || rotation.isEmpty)
          ? days.map((d) => d.id).toList()
          : rotation,
      days: days,
    );
  } catch (_) {
    return null;
  }
}
