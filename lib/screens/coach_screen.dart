import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../coaching/coaching_provider.dart';
import '../coaching/deepseek_provider.dart';
import '../coaching/report_data.dart';
import '../coaching/rule_based_report.dart';
import '../engine/engine.dart';
import '../models/models.dart';
import '../state/coaching_providers.dart';
import '../state/providers.dart';

class CoachScreen extends ConsumerStatefulWidget {
  const CoachScreen({super.key});

  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> {
  bool _loadingReport = false;
  String? _aiReport;
  CostInfo? _reportCost;
  String? _reportError;

  final _qCtrl = TextEditingController();
  bool _loadingAnswer = false;
  String? _answer;
  CostInfo? _answerCost;
  String? _answerError;

  @override
  void dispose() {
    _qCtrl.dispose();
    super.dispose();
  }

  Future<void> _generate(CoachingProvider p, WeeklyReportData data) async {
    setState(() {
      _loadingReport = true;
      _reportError = null;
    });
    try {
      final r = await p.weeklyReport(data);
      if (!mounted) return;
      setState(() {
        _aiReport = r.text;
        _reportCost = r.cost;
      });
      // Persist it so the week reads back for free after a restart.
      final now = DateTime.now();
      ref.read(dbProvider).saveWeeklyReport(WeeklyReport(
            id: weekKey(now),
            weekStart: mondayOf(now),
            text: r.text,
            source: 'llm',
            createdAt: now,
            costUsd: r.cost?.usd,
          ));
    } on CoachingException catch (e) {
      if (mounted) setState(() => _reportError = e.message);
    } catch (e) {
      if (mounted) setState(() => _reportError = '$e');
    } finally {
      if (mounted) setState(() => _loadingReport = false);
    }
  }

  Future<void> _ask(CoachingProvider p, WeeklyReportData data) async {
    final q = _qCtrl.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loadingAnswer = true;
      _answerError = null;
    });
    try {
      final r = await p.ask(q, data);
      if (!mounted) return;
      setState(() {
        _answer = r.text;
        _answerCost = r.cost;
      });
    } on CoachingException catch (e) {
      if (mounted) setState(() => _answerError = e.message);
    } catch (e) {
      if (mounted) setState(() => _answerError = '$e');
    } finally {
      if (mounted) setState(() => _loadingAnswer = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = ref.watch(weeklyReportDataProvider);
    final provider = ref.watch(coachingProvider);
    final historyFailed = ref.watch(recentSessionsProvider).hasError;
    final reports = ref.watch(weeklyReportsProvider).value ?? const [];
    final thisWeek = weekKey(DateTime.now());
    final saved =
        reports.where((r) => r.id == thisWeek).firstOrNull;
    // This week's saved report is rendered above only when a key is present;
    // with no key it belongs in the journal so it stays readable.
    final past = provider == null
        ? reports
        : reports.where((r) => r.id != thisWeek).toList();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text('Coach', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('This week', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: historyFailed
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Couldn\'t load your training history.',
                            style: theme.textTheme.bodyLarge),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () =>
                              ref.invalidate(recentSessionsProvider),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    )
                  : Text(
                      data == null
                          ? 'Loading your week…'
                          : ruleBasedWeeklyReport(data),
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          if (provider == null)
            Card(
              color: theme.colorScheme.surfaceContainerHigh,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_outlined,
                        color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Add a DeepSeek API key in Settings to unlock AI '
                        'narrative reports and free-form Q&A. The summary above '
                        'always works, free.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            FilledButton.icon(
              onPressed: (data == null || _loadingReport)
                  ? null
                  : () => _generate(provider, data),
              icon: _loadingReport
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_awesome),
              label: Text(_loadingReport
                  ? 'Generating…'
                  : saved != null && _aiReport == null
                      ? 'Regenerate AI report (${provider.name})'
                      : 'Generate AI report (${provider.name})'),
            ),
            if (_reportError != null)
              _errorText(theme, _reportError!),
            // Show this session's fresh report, else the one saved for this
            // week — no need to pay for it twice.
            if (_aiReport != null)
              _resultCard(theme, _aiReport!, _reportCost)
            else if (saved != null)
              _resultCard(theme, saved.text, null,
                  footer: 'Saved ${DateFormat('d MMM').format(saved.weekStart)}'
                      ' — this week\'s report'),
            const SizedBox(height: 20),
            Text('Ask Spotter', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _qCtrl,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'e.g. my shoulder is tight on incline — what do I sub in?',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: (data == null || _loadingAnswer)
                    ? null
                    : () => _ask(provider, data),
                icon: _loadingAnswer
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send),
                label: const Text('Ask'),
              ),
            ),
            if (_answerError != null) _errorText(theme, _answerError!),
            if (_answer != null) _resultCard(theme, _answer!, _answerCost),
          ],
          ..._journal(theme, past),
        ],
      ),
    );
  }

  Widget _errorText(ThemeData theme, String msg) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(msg,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.error)),
      );

  Widget _resultCard(ThemeData theme, String text, CostInfo? cost,
          {String? footer}) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _aiText(text, theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
                if (cost != null || footer != null) ...[
                  const SizedBox(height: 10),
                  Text(footer ?? cost!.label,
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ],
            ),
          ),
        ),
      );

  /// The model is asked for plain text, but markdown still slips through (and
  /// older saved reports contain it). Render the common bits — **bold**,
  /// `#` headings, `- ` bullets — instead of showing raw asterisks.
  Widget _aiText(String text, TextStyle? base) {
    final lines = text.split('\n');
    final spans = <TextSpan>[];
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];
      var heading = false;
      final h = RegExp(r'^\s*#{1,6}\s+').firstMatch(line);
      if (h != null) {
        line = line.substring(h.end);
        heading = true;
      }
      line = line.replaceFirstMapped(
          RegExp(r'^(\s*)[-*]\s+'), (m) => '${m[1]}•  ');
      spans.addAll(_inlineSpans(line, bold: heading));
      if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
    }
    return Text.rich(TextSpan(children: spans), style: base);
  }

  List<TextSpan> _inlineSpans(String line, {required bool bold}) {
    const boldStyle = TextStyle(fontWeight: FontWeight.w600);
    final parts = line.split('**');
    // An even part count means an unpaired ** — leave the line untouched
    // rather than bolding the wrong half.
    if (parts.length.isEven) {
      return [TextSpan(text: line, style: bold ? boldStyle : null)];
    }
    return [
      for (var j = 0; j < parts.length; j++)
        if (parts[j].isNotEmpty)
          TextSpan(
              text: parts[j], style: (bold || j.isOdd) ? boldStyle : null),
    ];
  }

  /// Past weeks, read-only — the coach's paper trail.
  List<Widget> _journal(ThemeData theme, List<WeeklyReport> past) {
    if (past.isEmpty) return const [];
    return [
      const SizedBox(height: 24),
      Text('Past weeks', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      ...past.map((r) => Card(
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 16),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              title: Text(
                  'Week of ${DateFormat('d MMM yyyy').format(r.weekStart)}'),
              subtitle: Text(r.isAi ? 'AI report' : 'Summary',
                  style: theme.textTheme.labelSmall),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: _aiText(r.text,
                      theme.textTheme.bodyMedium?.copyWith(height: 1.5)),
                ),
              ],
            ),
          )),
    ];
  }
}
