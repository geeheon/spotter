import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotter/coaching/deepseek_provider.dart';
import 'package:spotter/coaching/report_data.dart';
import 'package:spotter/models/models.dart';

void main() {
  test('parseChatResponse extracts trimmed text and computes cost', () {
    final body = jsonEncode({
      'choices': [
        {
          'message': {'content': '  Great work this week!  '}
        }
      ],
      'usage': {'prompt_tokens': 1000, 'completion_tokens': 500},
    });
    final r = DeepSeekProvider.parseChatResponse(body);
    expect(r.text, 'Great work this week!');
    expect(r.cost!.promptTokens, 1000);
    expect(r.cost!.completionTokens, 500);
    // 1000/1e6*0.27 + 500/1e6*1.10 = 0.00082
    expect(r.cost!.usd, closeTo(0.00082, 1e-9));
  });

  test('extractJsonObject pulls JSON out of surrounding prose', () {
    expect(
      extractJsonObject('Sure! {"reps": 8, "weight_kg": 60} hope that helps'),
      '{"reps": 8, "weight_kg": 60}',
    );
    expect(extractJsonObject('no json here'), '{}');
  });

  test('weeklyReport posts correctly and returns narrative + cost', () async {
    final mock = MockClient((req) async {
      expect(req.url.host, 'api.deepseek.com');
      expect(req.headers['Authorization'], 'Bearer test-key');
      final sent = jsonDecode(req.body) as Map<String, dynamic>;
      expect(sent['model'], 'deepseek-chat');
      expect(sent['stream'], false);
      return http.Response(
        jsonEncode({
          'choices': [
            {
              'message': {'content': 'Solid week — keep it up.'}
            }
          ],
          'usage': {'prompt_tokens': 10, 'completion_tokens': 20},
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final provider = DeepSeekProvider('test-key', client: mock);
    final data = WeeklyReportData(
      from: DateTime(2026, 6, 16),
      to: DateTime(2026, 6, 23),
      sessionCount: 2,
      totalVolume: 3200,
      lifts: const [],
      goal: Goal.both,
    );
    final r = await provider.weeklyReport(data);
    expect(r.text, 'Solid week — keep it up.');
    expect(r.cost!.completionTokens, 20);
  });

  test('non-200 surfaces a friendly CoachingException', () async {
    final mock = MockClient((req) async => http.Response('nope', 401));
    final provider = DeepSeekProvider('bad-key', client: mock);
    expect(
      () => provider.ask('what next?',
          WeeklyReportData(
              from: DateTime(2026), to: DateTime(2026), sessionCount: 0,
              totalVolume: 0, lifts: const [], goal: Goal.both)),
      throwsA(isA<CoachingException>()),
    );
  });

  test('parseProgramJson builds a program and drops unknown exercise ids', () {
    const json =
        '{"name":"AI plan","rotation":["A"],"days":[{"id":"A","name":"Day A",'
        '"focus":"full","slots":[{"exercise_id":"squat","sets":4,"rep_low":5,'
        '"rep_high":6},{"exercise_id":"made_up","sets":3,"rep_low":8,'
        '"rep_high":10}]}]}';
    final p = parseProgramJson(json, {'squat', 'bench_flat'});
    expect(p, isNotNull);
    expect(p!.days.length, 1);
    expect(p.days.first.slots.length, 1); // hallucinated id dropped
    expect(p.days.first.slots.first.exerciseId, 'squat');
  });

  test('parseProgramJson returns null when nothing usable remains', () {
    expect(parseProgramJson('{"days":[]}', {'squat'}), isNull);
    expect(parseProgramJson('not json at all', {'squat'}), isNull);
  });
}
