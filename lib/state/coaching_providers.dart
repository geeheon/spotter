import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coaching/api_key_store.dart';
import '../coaching/coaching_provider.dart';
import '../coaching/deepseek_provider.dart';
import '../coaching/report_data.dart';
import '../models/models.dart';
import 'providers.dart';

final apiKeyStoreProvider = Provider<ApiKeyStore>((ref) => const ApiKeyStore());

/// Current API key (null when none stored). Invalidate after save/clear.
final apiKeyProvider =
    FutureProvider<String?>((ref) => ref.watch(apiKeyStoreProvider).read());

/// The active LLM provider, or null when no key is present (graceful
/// degradation — the app is fully usable without it).
final coachingProvider = Provider<CoachingProvider?>((ref) {
  final key = ref.watch(apiKeyProvider).value;
  if (key == null || key.isEmpty) return null;
  final provider = DeepSeekProvider(key);
  ref.onDispose(provider.dispose);
  return provider;
});

/// Deterministic weekly snapshot the report (rule-based or LLM) is built from.
final weeklyReportDataProvider = Provider<WeeklyReportData?>((ref) {
  final sessions = ref.watch(recentSessionsProvider).value;
  if (sessions == null) return null;
  final exMap = ref.watch(exerciseMapProvider);
  final profile = ref.watch(profileProvider).value;
  final goal = profile?.goal ?? Goal.both;
  return buildWeeklyReportData(sessions, exMap, goal,
      now: DateTime.now(), bodyweightKg: profile?.weightKg);
});
