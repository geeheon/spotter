import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';

import '../data/exercise_figures.dart';
import '../data/exercise_guides.dart';
import '../data/exercise_library.dart';
import '../models/models.dart';
import 'exercise_figure.dart';

/// "How to do it" sheet for an exercise: animated figure (when one exists),
/// muscle diagram, steps, form tips, common mistakes and breathing.
///
/// Content comes from the hand-written [exerciseGuides] for the seeded gym
/// lifts, falling back to the bundled 845-exercise library matched by name —
/// so exercises added later get info automatically when the names line up.
Future<void> showExerciseInfoSheet(BuildContext context, Exercise exercise) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (_, scroll) =>
            _InfoBody(exercise: exercise, scroll: scroll),
      ),
    );

/// One shape for both sources so the sheet renders them identically.
class _Info {
  final String? animation;
  final List<String> mapLayers;
  final List<String> primary;
  final List<String> secondary;
  final List<String> steps;
  final List<String> tips;
  final List<LibraryMistake> mistakes;
  final List<String> breathing;

  const _Info({
    this.animation,
    this.mapLayers = const [],
    this.primary = const [],
    this.secondary = const [],
    this.steps = const [],
    this.tips = const [],
    this.mistakes = const [],
    this.breathing = const [],
  });

  factory _Info.fromGuide(ExerciseGuide g) => _Info(
        animation: g.animation,
        mapLayers: g.muscleMapLayers,
        primary: g.primary.map(_pretty).toList(),
        secondary: g.secondary.map(_pretty).toList(),
        steps: g.steps,
        tips: g.formTips,
        mistakes: g.mistakes,
        breathing: g.breathing.isEmpty ? const [] : [g.breathing],
      );

  factory _Info.fromLibrary(LibraryExercise e) => _Info(
        animation: e.animation,
        mapLayers: e.muscleMapLayers,
        primary: e.primaryMuscles,
        secondary: e.secondaryMuscles,
        steps: e.instructions
            .split(RegExp(r'\n+'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
        tips: e.formTips,
        mistakes: e.commonMistakes,
        breathing: e.breathing,
      );

  static String _pretty(String key) => key.replaceAll('-', ' ');
}

class _InfoBody extends ConsumerWidget {
  final Exercise exercise;
  final ScrollController scroll;
  const _InfoBody({required this.exercise, required this.scroll});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final guide = exerciseGuides[exercise.id];

    _Info? info;
    var loading = false;
    if (guide != null) {
      info = _Info.fromGuide(guide);
    } else {
      // Only the name-match fallback needs the parsed library.
      final lib = ref.watch(exerciseLibraryProvider);
      loading = lib.isLoading;
      final match = lib.value?.findByName(exercise.name);
      if (match != null) info = _Info.fromLibrary(match);
    }

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Text(exercise.name,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w600)),
        if (exercise.primaryMuscle.isNotEmpty)
          Text(exercise.primaryMuscle,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (info == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'No guide for this exercise yet.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          )
        else
          ..._sections(theme, info, exerciseFigures[exercise.id]),
      ],
    );
  }

  List<Widget> _sections(ThemeData theme, _Info info, FigureSpec? figure) => [
        // The figures are drawn for a light canvas, so they sit on a white
        // card in both themes. In-app line figures cover the gym lifts the
        // library has no animation for.
        if (figure != null)
          _lightCard(
            AspectRatio(
              aspectRatio: 480 / 420,
              child: ExerciseFigureView(figure),
            ),
          )
        else if (info.animation != null)
          _lightCard(
            AspectRatio(
              aspectRatio: 480 / 420,
              child: Lottie.asset(info.animation!,
                  errorBuilder: (_, _, _) => const SizedBox.shrink()),
            ),
          ),
        if (info.mapLayers.isNotEmpty) ...[
          const SizedBox(height: 12),
          _lightCard(
            Padding(
              padding: const EdgeInsets.all(12),
              child: AspectRatio(
                // Every muscle-map image is authored on one 670 x 628 canvas,
                // pixel-aligned, so the layers stack with no positioning.
                aspectRatio: 670 / 628,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final layer in info.mapLayers)
                      Image.asset(layer,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) =>
                              const SizedBox.shrink()),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (info.primary.isNotEmpty || info.secondary.isNotEmpty)
          _section(theme, 'Muscles', [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in info.primary)
                  _muscleChip(theme, m, primary: true),
                for (final m in info.secondary)
                  _muscleChip(theme, m, primary: false),
              ],
            ),
          ]),
        if (info.steps.isNotEmpty)
          _section(theme, 'How to do it', [
            for (final (i, s) in info.steps.indexed)
              _numbered(theme, i + 1, s),
          ]),
        if (info.tips.isNotEmpty)
          _section(theme, 'Form tips',
              [for (final t in info.tips) _bullet(theme, t)]),
        if (info.mistakes.isNotEmpty)
          _section(theme, 'Common mistakes', [
            for (final m in info.mistakes)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (m.title.isNotEmpty)
                      Text(m.title,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600)),
                    if (m.detail.isNotEmpty)
                      Text(m.detail,
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
          ]),
        if (info.breathing.isNotEmpty)
          _section(theme, 'Breathing',
              [for (final b in info.breathing) _bullet(theme, b)]),
      ];

  Widget _lightCard(Widget child) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  Widget _section(ThemeData theme, String title, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary, letterSpacing: 1.2)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      );

  Widget _muscleChip(ThemeData theme, String name, {required bool primary}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: primary
                    ? theme.colorScheme.primary
                    : theme.colorScheme.primary.withValues(alpha: 0.35),
              ),
            ),
            const SizedBox(width: 7),
            Text(name, style: theme.textTheme.bodyMedium),
          ],
        ),
      );

  Widget _numbered(ThemeData theme, int n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.surfaceContainerHigh,
              ),
              alignment: Alignment.center,
              child: Text('$n',
                  style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Text(text, style: theme.textTheme.bodyMedium)),
          ],
        ),
      );

  Widget _bullet(ThemeData theme, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('•  ', style: theme.textTheme.bodyMedium),
            Expanded(
                child: Text(text, style: theme.textTheme.bodyMedium)),
          ],
        ),
      );
}
