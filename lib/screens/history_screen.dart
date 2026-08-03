import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../data/exercise_library.dart';
import '../data/history.dart';
import '../engine/engine.dart';
import '../models/models.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../widgets/session_detail_sheet.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String? _exerciseId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sessionsAsync = ref.watch(recentSessionsProvider);
    final exMap = ref.watch(exerciseMapProvider);
    final program = ref.watch(programProvider).value;
    final prMap = ref.watch(prMapProvider);

    return SafeArea(
      child: sessionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
            child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Could not load history.\n$e',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => ref.invalidate(recentSessionsProvider),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ))),
        data: (sessions) {
          final withSets = sessions.where((s) => s.sets.isNotEmpty).toList();
          if (withSets.isEmpty) return _empty(theme);

          final exIds = <String>{};
          for (final s in withSets) {
            for (final st in s.sets) {
              exIds.add(st.exerciseId);
            }
          }
          final exList = exIds.toList();
          final selected = (_exerciseId != null && exIds.contains(_exerciseId))
              ? _exerciseId!
              : exList.first;
          final points = _pointsFor(withSets, selected);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              Text('Progress', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 12),
              _weekStatsRow(theme, withSets),
              const SizedBox(height: 12),
              _heatmapCard(theme, withSets),
              const SizedBox(height: 12),
              _weeklyVolumeCard(theme, withSets),
              const SizedBox(height: 20),
              Text('Strength trend', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              DropdownButton<String>(
                value: selected,
                isExpanded: true,
                items: exList
                    .map((id) => DropdownMenuItem(
                        value: id, child: Text(exMap[id]?.name ?? id)))
                    .toList(),
                onChanged: (v) => setState(() => _exerciseId = v),
              ),
              const SizedBox(height: 8),
              _chartCard(theme, points),
              const SizedBox(height: 12),
              _standardsCard(theme, withSets, exMap),
              const SizedBox(height: 12),
              _muscleCard(theme, withSets, exMap),
              const SizedBox(height: 12),
              _bodyweightCard(theme),
              const SizedBox(height: 20),
              ..._pbSection(
                  theme, personalBests(withSets, exMap, prs: prMap)),
              Text('Recent sessions', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              ...withSets.map((s) => _sessionTile(theme, s, exMap, program)),
            ],
          );
        },
      ),
    );
  }

  Widget _empty(ThemeData theme) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insights_outlined,
                  size: 48, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text('No sessions yet', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Log a workout and your progress charts appear here.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      );

  // --- This week at a glance -------------------------------------------------

  /// Latest scale weight (falls back to the profile figure) — feeds the
  /// honest-volume credit for bodyweight movements.
  double? get _bodyweightKg {
    final entries = ref.read(bodyweightProvider).value;
    if (entries != null && entries.isNotEmpty) return entries.first.kg;
    return ref.read(profileProvider).value?.weightKg;
  }

  Widget _weekStatsRow(ThemeData theme, List<SessionData> sessions) {
    final now = DateTime.now();
    final goalDays = ref.watch(profileProvider).value?.daysPerWeek ?? 3;
    final thisWeek = sessionsThisWeek(sessions, now);
    final monday = mondayOf(now);
    final exMap = ref.read(exerciseMapProvider);
    final bw = _bodyweightKg;
    var sets = 0;
    var volume = 0.0;
    for (final s in sessions) {
      if (s.workout.date.isBefore(monday)) continue;
      sets += s.sets.where((x) => !x.isWarmup).length;
      volume += honestSessionVolume(s.sets, exMap, bw);
    }
    final met = thisWeek >= goalDays;
    return Row(
      children: [
        _statChip(theme, '$thisWeek/$goalDays', 'sessions',
            color: met ? SpotterColors.up : null),
        const SizedBox(width: 8),
        _statChip(theme, '$sets', 'sets'),
        const SizedBox(width: 8),
        _statChip(theme, '${volume.round()}', 'kg this week'),
      ],
    );
  }

  Widget _statChip(ThemeData theme, String value, String label,
      {Color? color}) {
    final c = color ?? theme.colorScheme.primary;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(value,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700, color: c)),
            Text(label,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }

  // --- Consistency heatmap ---------------------------------------------------

  Widget _heatmapCard(ThemeData theme, List<SessionData> sessions) {
    const weeks = 12;
    final now = DateTime.now();
    final days = trainedDays(sessions.map((s) => s.workout.date));
    final firstMonday = addDays(mondayOf(now), -7 * (weeks - 1));
    final today = DateTime(now.year, now.month, now.day);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Consistency — last $weeks weeks',
                style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(weeks, (w) {
                return Column(
                  children: List.generate(7, (d) {
                    final day = addDays(firstMonday, w * 7 + d);
                    final trained = days.contains(day);
                    final future = day.isAfter(today);
                    return Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.all(1.5),
                      decoration: BoxDecoration(
                        color: trained
                            ? theme.colorScheme.primary
                            : future
                                ? Colors.transparent
                                : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  // --- Weekly tonnage --------------------------------------------------------

  Widget _weeklyVolumeCard(ThemeData theme, List<SessionData> sessions) {
    final exMap = ref.read(exerciseMapProvider);
    final bw = _bodyweightKg;
    final aggs = weeklyAggregates(
      sessions: sessions
          .map((s) => SessionStat(
                date: s.workout.date,
                tonnageKg: honestSessionVolume(s.sets, exMap, bw),
                sets: s.sets.where((x) => !x.isWarmup).length,
              ))
          .toList(),
      now: DateTime.now(),
      weeks: 8,
    );
    if (aggs.every((a) => a.tonnageKg == 0)) return const SizedBox.shrink();
    final maxY = aggs.map((a) => a.tonnageKg).reduce((a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Weekly volume (kg)', style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 140,
              child: BarChart(BarChartData(
                maxY: maxY * 1.15,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(),
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i >= aggs.length || i.isOdd) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            DateFormat('d/M').format(aggs[i].weekStart),
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    // Pair the background with the onInverseSurface text below,
                    // rather than relying on fl_chart's default.
                    getTooltipColor: (_) => theme.colorScheme.inverseSurface,
                    getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                      '${rod.toY.round()} kg\n'
                      '${aggs[group.x].sessionCount} session'
                      '${aggs[group.x].sessionCount == 1 ? '' : 's'}',
                      theme.textTheme.labelMedium!
                          .copyWith(color: theme.colorScheme.onInverseSurface),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < aggs.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: aggs[i].tonnageKg,
                        width: 18,
                        borderRadius: BorderRadius.circular(4),
                        color: i == aggs.length - 1
                            ? theme.colorScheme.primary
                            : theme.colorScheme.primary
                                .withValues(alpha: 0.45),
                      ),
                    ]),
                ],
              )),
            ),
          ],
        ),
      ),
    );
  }

  // --- Estimated 1RM trend ---------------------------------------------------

  List<({FlSpot spot, DateTime date, String setLabel})> _pointsFor(
      List<SessionData> sessions, String exId) {
    final asc = sessions.reversed.toList();
    final out = <({FlSpot spot, DateTime date, String setLabel})>[];
    var i = 0;
    for (final s in asc) {
      final es = s.setsFor(exId);
      if (es.isEmpty) continue;
      WorkoutSet best = es.first;
      var bestE = 0.0;
      for (final st in es) {
        final e = epley1RM(st.weightKg, st.reps);
        if (e > bestE) {
          bestE = e;
          best = st;
        }
      }
      if (bestE <= 0) continue;
      out.add((
        spot: FlSpot(i.toDouble(), double.parse(bestE.toStringAsFixed(1))),
        date: s.workout.date,
        setLabel: '${fmtKg(best.weightKg)} kg × ${best.reps}',
      ));
      i++;
    }
    return out;
  }

  Widget _chartCard(
      ThemeData theme, List<({FlSpot spot, DateTime date, String setLabel})> points) {
    if (points.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Bodyweight movement — track reps in Personal bests.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        ),
      );
    }
    final ys = points.map((e) => e.spot.y).toList();
    final minY = (ys.reduce((a, b) => a < b ? a : b) - 5).clamp(0, 100000);
    final maxY = ys.reduce((a, b) => a > b ? a : b) + 5;
    final peak = ys.reduce((a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Estimated 1RM (kg)', style: theme.textTheme.titleSmall),
                const Spacer(),
                Text(
                  '${DateFormat('d MMM').format(points.first.date)} – '
                  '${DateFormat('d MMM').format(points.last.date)}',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: points.length < 2
                  ? Center(
                      child: Text(
                          '${points.first.spot.y.round()} kg — log another session for a trend',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant)))
                  : LineChart(LineChartData(
                      minY: minY.toDouble(),
                      maxY: maxY,
                      gridData: const FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: 10),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        bottomTitles: const AxisTitles(),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 34,
                            getTitlesWidget: (v, meta) => Text(
                              v.round().toString(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ),
                        ),
                      ),
                      lineTouchData: LineTouchData(
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipColor: (_) =>
                              theme.colorScheme.inverseSurface,
                          getTooltipItems: (spots) => spots.map((s) {
                            final p = points[s.spotIndex];
                            return LineTooltipItem(
                              '${DateFormat('d MMM').format(p.date)}\n'
                              '${p.setLabel} → ${s.y.round()} kg',
                              theme.textTheme.labelMedium!.copyWith(
                                  color:
                                      theme.colorScheme.onInverseSurface),
                            );
                          }).toList(),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: points.map((e) => e.spot).toList(),
                          isCurved: true,
                          barWidth: 3,
                          color: theme.colorScheme.primary,
                          dotData: FlDotData(
                            show: true,
                            getDotPainter: (spot, _, _, _) =>
                                FlDotCirclePainter(
                              radius: spot.y >= peak ? 5 : 3,
                              color: spot.y >= peak
                                  ? SpotterColors.up
                                  : theme.colorScheme.primary,
                              strokeWidth: 0,
                            ),
                          ),
                        ),
                      ],
                    )),
            ),
          ],
        ),
      ),
    );
  }

  // --- Strength standards ----------------------------------------------------

  /// Grades the big barbell lifts against population strength standards —
  /// level badge + progress toward the next level. Pure Layer A maths.
  Widget _standardsCard(ThemeData theme, List<SessionData> sessions,
      Map<String, Exercise> exMap) {
    final bw = _bodyweightKg;
    if (bw == null || bw <= 0) return const SizedBox.shrink();
    final sex = ref.watch(profileProvider).value?.sex ?? '';
    final prMap = ref.watch(prMapProvider);

    // Best est-1RM per standard lift, from all-time PRs merged with recent
    // history (same sources the PB list uses).
    final bestByLift = <StandardLift, ({String name, double est1RM})>{};
    void offer(String exId, double est) {
      final ex = exMap[exId];
      if (ex == null || est <= 0) return;
      if (ex.loadType != LoadType.barbell) return;
      final lift = standardLiftForName(ex.name);
      if (lift == null) return;
      final cur = bestByLift[lift];
      if (cur == null || est > cur.est1RM) {
        bestByLift[lift] = (name: ex.name, est1RM: est);
      }
    }

    for (final pr in prMap.values) {
      offer(pr.exerciseId, pr.est1RM);
    }
    for (final s in sessions) {
      for (final st in s.sets) {
        if (st.isWarmup) continue;
        offer(st.exerciseId, epley1RM(st.weightKg, st.reps));
      }
    }
    if (bestByLift.isEmpty) return const SizedBox.shrink();

    final rows = <Widget>[];
    for (final lift in StandardLift.values) {
      final best = bestByLift[lift];
      if (best == null) continue;
      final st = strengthStanding(
          lift: lift, est1RM: best.est1RM, bodyweightKg: bw, sex: sex);
      if (st == null) continue;
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text(standardLiftLabel(lift),
                        style: theme.textTheme.bodyLarge)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(strengthLevelLabel(st.level),
                      style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                  value: st.progress, minHeight: 5),
            ),
            const SizedBox(height: 2),
            Text(
              st.nextLevel == null
                  ? 'est 1RM ${best.est1RM.round()} kg · ${st.ratio.toStringAsFixed(2)}× bodyweight'
                  : 'est 1RM ${best.est1RM.round()} kg · '
                      '${strengthLevelLabel(st.nextLevel!).toLowerCase()} at '
                      '${st.nextTargetKg!.round()} kg',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ));
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Strength standards', style: theme.textTheme.titleSmall),
            Text('Benchmarks for your bodyweight — motivation, not gospel.',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 6),
            ...rows,
          ],
        ),
      ),
    );
  }

  // --- Muscle balance --------------------------------------------------------

  Widget _muscleCard(ThemeData theme, List<SessionData> sessions,
      Map<String, Exercise> exMap) {
    // Weighted by the library's per-muscle engagement percentages where
    // available, so "Shoulders 12" becomes "Side delts 4.5 · Rear delts 2…".
    final lib = ref.watch(exerciseLibraryProvider).value;
    final byMuscle = lib == null
        ? {
            for (final e
                in setsPerMuscleThisWeek(sessions, exMap, DateTime.now())
                    .entries)
              e.key: e.value.toDouble()
          }
        : weightedSetsPerMuscle(
            sessions, exMap, lib.findByName, DateTime.now());
    if (byMuscle.isEmpty) return const SizedBox.shrink();
    final entries = byMuscle.entries
        .where((e) => e.value >= 0.5) // hide trace engagement noise
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    String fmt(double v) {
      final r = (v * 2).round() / 2; // halves read cleaner than decimals
      return r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(1);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sets per muscle — last 7 days',
                style: theme.textTheme.titleSmall),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: entries
                  .map((e) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary
                              .withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('${e.key} ${fmt(e.value)}',
                            style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600)),
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  // --- Bodyweight ------------------------------------------------------------

  Widget _bodyweightCard(ThemeData theme) {
    final entries = ref.watch(bodyweightProvider).value ?? const [];
    final latest = entries.isNotEmpty ? entries.first : null;

    String? trendLabel;
    if (latest != null) {
      final cutoff = latest.date.subtract(const Duration(days: 28));
      BodyweightEntry? old;
      for (final e in entries) {
        if (e.date.isBefore(cutoff)) break;
        old = e;
      }
      if (old != null && old.id != latest.id) {
        final diff = latest.kg - old.kg;
        if (diff.abs() >= 0.1) {
          trendLabel =
              '${diff > 0 ? '+' : '−'}${fmtKg(diff.abs())} kg in 4 weeks';
        } else {
          trendLabel = 'steady over 4 weeks';
        }
      }
    }

    final asc = entries.take(60).toList().reversed.toList();
    final smoothed = _smoothedBodyweight(asc);
    final weekly = _weeklyBodyweightChanges(entries);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Bodyweight', style: theme.textTheme.titleSmall),
                const Spacer(),
                TextButton.icon(
                  onPressed: _logBodyweight,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Log'),
                ),
              ],
            ),
            if (latest == null)
              Text(
                'Weigh in weekly — lifts up while weight holds means recomp; '
                'both flat means eat more.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              )
            else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${fmtKg(latest.kg)} kg',
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 10),
                  if (trendLabel != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(trendLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                    ),
                ],
              ),
              if (asc.length >= 2) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 72,
                  child: LineChart(LineChartData(
                    gridData: const FlGridData(show: false),
                    titlesData: const FlTitlesData(show: false),
                    borderData: FlBorderData(show: false),
                    lineTouchData: const LineTouchData(enabled: false),
                    lineBarsData: [
                      // Raw daily weigh-ins, faded: scale noise.
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < asc.length; i++)
                            FlSpot(i.toDouble(), asc[i].kg),
                        ],
                        isCurved: false,
                        barWidth: 1.5,
                        color: theme.colorScheme.primary
                            .withValues(alpha: 0.35),
                        dotData: const FlDotData(show: false),
                      ),
                      // 7-day moving average: the actual trend.
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < smoothed.length; i++)
                            FlSpot(i.toDouble(), smoothed[i]),
                        ],
                        isCurved: true,
                        barWidth: 2.5,
                        color: theme.colorScheme.primary,
                        dotData: const FlDotData(show: false),
                      ),
                    ],
                  )),
                ),
              ],
              if (weekly.length >= 2) ...[
                const SizedBox(height: 14),
                Text('Change per week (kg)',
                    style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                SizedBox(
                  height: 80,
                  child: _weeklyChangeChart(theme, weekly),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// 7-day trailing moving average over the ascending weigh-in list — daily
  /// scale readings are noise; this line is the number that tells the truth.
  List<double> _smoothedBodyweight(List<BodyweightEntry> asc) {
    final out = <double>[];
    for (var i = 0; i < asc.length; i++) {
      final windowStart = asc[i].date.subtract(const Duration(days: 7));
      var sum = 0.0;
      var n = 0;
      for (var j = i; j >= 0 && asc[j].date.isAfter(windowStart); j--) {
        sum += asc[j].kg;
        n++;
      }
      out.add(sum / n);
    }
    return out;
  }

  /// Week-over-week change in average bodyweight, oldest → newest, capped at
  /// the last 8 deltas. Weeks with no weigh-in simply don't produce a bar.
  List<({DateTime weekStart, double delta})> _weeklyBodyweightChanges(
      List<BodyweightEntry> entries) {
    final byWeek = <DateTime, List<double>>{};
    for (final e in entries) {
      byWeek.putIfAbsent(mondayOf(e.date), () => []).add(e.kg);
    }
    final weeks = byWeek.keys.toList()..sort();
    final out = <({DateTime weekStart, double delta})>[];
    for (var i = 1; i < weeks.length; i++) {
      double avg(DateTime w) =>
          byWeek[w]!.reduce((a, b) => a + b) / byWeek[w]!.length;
      // Consecutive *recorded* weeks can be more than one calendar week
      // apart; the raw difference over a 3-week gap shown as "per week"
      // would read as dangerously fast loss. Normalise by the gap.
      // .round() so a DST-shortened week still counts as exactly one.
      final gapWeeks =
          (weeks[i].difference(weeks[i - 1]).inDays / 7).round().clamp(1, 999);
      out.add((
        weekStart: weeks[i],
        delta: (avg(weeks[i]) - avg(weeks[i - 1])) / gapWeeks,
      ));
    }
    return out.length > 8 ? out.sublist(out.length - 8) : out;
  }

  Widget _weeklyChangeChart(
      ThemeData theme, List<({DateTime weekStart, double delta})> weekly) {
    var maxAbs = 0.0;
    for (final w in weekly) {
      if (w.delta.abs() > maxAbs) maxAbs = w.delta.abs();
    }
    maxAbs = maxAbs < 0.5 ? 0.5 : maxAbs;
    return BarChart(BarChartData(
      maxY: maxAbs * 1.2,
      minY: -maxAbs * 1.2,
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        leftTitles: const AxisTitles(),
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 20,
            getTitlesWidget: (v, meta) {
              final i = v.toInt();
              if (i < 0 || i >= weekly.length) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  DateFormat('d/M').format(weekly[i].weekStart),
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              );
            },
          ),
        ),
      ),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (_) => theme.colorScheme.inverseSurface,
          getTooltipItem: (group, _, rod, _) => BarTooltipItem(
            '${rod.toY >= 0 ? '+' : '−'}${rod.toY.abs().toStringAsFixed(1)} kg',
            theme.textTheme.labelMedium!
                .copyWith(color: theme.colorScheme.onInverseSurface),
          ),
        ),
      ),
      barGroups: [
        for (var i = 0; i < weekly.length; i++)
          BarChartGroupData(x: i, barRods: [
            BarChartRodData(
              toY: double.parse(weekly[i].delta.toStringAsFixed(2)),
              width: 14,
              borderRadius: BorderRadius.circular(3),
              color: weekly[i].delta <= 0
                  ? theme.colorScheme.primary
                  : theme.colorScheme.primary.withValues(alpha: 0.45),
            ),
          ]),
      ],
    ));
  }

  Future<void> _logBodyweight() async {
    final entries = ref.read(bodyweightProvider).value ?? const [];
    final profile = ref.read(profileProvider).value;
    var kg = entries.isNotEmpty
        ? entries.first.kg
        : (profile?.weightKg ?? 63.0);

    final saved = await showDialog<double>(
      context: context,
      builder: (dctx) => StatefulBuilder(
        builder: (dctx, setDState) => AlertDialog(
          title: const Text('Log bodyweight'),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                  onPressed: () => setDState(() => kg = (kg - 0.1).clamp(30, 300)),
                  icon: const Icon(Icons.remove)),
              SizedBox(
                width: 90,
                child: Text('${kg.toStringAsFixed(1)} kg',
                    textAlign: TextAlign.center,
                    style: Theme.of(dctx).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ),
              IconButton.filledTonal(
                  onPressed: () => setDState(() => kg = (kg + 0.1).clamp(30, 300)),
                  icon: const Icon(Icons.add)),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(dctx).pop(null),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.of(dctx).pop(kg),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved == null || !mounted) return;
    final db = ref.read(dbProvider);
    db.saveBodyweight(BodyweightEntry(
      id: const Uuid().v4(),
      date: DateTime.now(),
      kg: double.parse(saved.toStringAsFixed(1)),
    ));
    // Keep the profile's single weight in sync for program generation.
    final p = ref.read(profileProvider).value;
    if (p != null) db.saveProfile(p.copyWith(weightKg: saved));
  }

  // --- Personal bests --------------------------------------------------------

  List<Widget> _pbSection(ThemeData theme, List<PersonalBest> pbs) {
    if (pbs.isEmpty) return const [];
    return [
      Text('Personal bests', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      ...pbs.take(10).map((pb) => Card(
            child: ListTile(
              leading: Icon(
                  pb.isRepRecord
                      ? Icons.repeat
                      : Icons.emoji_events_outlined,
                  color: theme.colorScheme.primary),
              title: Text(pb.name),
              subtitle: Text(pb.isRepRecord
                  ? 'best ${pb.reps} reps in a set'
                  : 'est 1RM ${pb.est1RM.round()} kg · '
                      '${fmtKg(pb.topWeightKg)} kg × ${pb.reps}'),
              trailing: Text(DateFormat('d MMM').format(pb.date),
                  style: theme.textTheme.labelSmall),
            ),
          )),
      const SizedBox(height: 20),
    ];
  }

  // --- Sessions --------------------------------------------------------------

  Widget _sessionTile(ThemeData theme, SessionData s,
      Map<String, Exercise> exMap, Program? program) {
    final vol = honestSessionVolume(s.sets, exMap, _bodyweightKg).round();
    final date = DateFormat('EEE d MMM').format(s.workout.date);
    final dayName = program?.dayById(s.workout.programDayId)?.name ??
        'Workout ${s.workout.programDayId}';
    return Card(
      child: ListTile(
        title: Text('$date · $dayName'),
        subtitle: Text(vol > 0
            ? '${s.sets.length} sets · $vol kg volume'
            : '${s.sets.length} sets'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showSessionDetailSheet(
          context,
          session: s,
          exMap: exMap,
          dayName: dayName,
          bodyweightKg: _bodyweightKg,
          onDelete: () async {
            final db = ref.read(dbProvider);
            await db.deleteWorkout(s.workout.id);
            // PRs only ratchet upward on finish — rebuild from what's left
            // so a best set from the deleted session doesn't live on.
            await db.rebuildPrs();
            if (!mounted) return;
            ref.invalidate(recentSessionsProvider);
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Session deleted')));
          },
        ),
      ),
    );
  }
}
