import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';

import '../data/exercise_guides.dart';
import '../data/exercise_library.dart';
import '../models/models.dart';
import 'loop_video.dart';

/// "How to do it" sheet for an exercise: figure (animated or anatomical),
/// muscle targeting, steps, form tips, common mistakes and breathing.
///
/// Content comes from the hand-written [exerciseGuides] for the seeded gym
/// lifts, falling back to the bundled libraries matched by name — so
/// exercises added later get info automatically when the names line up.
Future<void> showExerciseInfoSheet(BuildContext context, Exercise exercise) =>
    _show(context, _ExerciseInfoBody(exercise: exercise));

/// Same sheet fed directly from a library entry (the library browser).
Future<void> showLibraryInfoSheet(BuildContext context, LibraryExercise e) =>
    _show(
        context,
        _SheetScaffold(
          title: e.name,
          subtitle: e.primaryMuscles.join(', '),
          child: (theme, _) => _sections(theme, _Info.fromLibrary(e)),
        ));

Future<void> _show(BuildContext context, Widget body) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (_, scroll) => _SheetScroll(scroll: scroll, child: body),
      ),
    );

/// Passes the sheet's scroll controller down without each body re-plumbing it.
class _SheetScroll extends InheritedWidget {
  final ScrollController scroll;
  const _SheetScroll({required this.scroll, required super.child});

  static ScrollController of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_SheetScroll>()!
      .scroll;

  @override
  bool updateShouldNotify(_SheetScroll old) => old.scroll != scroll;
}

/// One shape for every source so the sheet renders them identically.
class _Info {
  final String? video; // looping demo clip (fit library)
  final String? thumb; // still shown while the video spins up
  final String? animation; // Lottie asset (home library)
  final List<String> mapLayers;
  final List<String> primary;
  final List<String> secondary;
  final List<MuscleShare> shares; // weighted engagement (fit library)
  final List<String> equipment;
  final String about;
  final List<String> steps;
  final List<String> tips;
  final List<String> warnings;
  final List<LibraryMistake> mistakes;
  final List<String> breathing;

  const _Info({
    this.video,
    this.thumb,
    this.animation,
    this.mapLayers = const [],
    this.primary = const [],
    this.secondary = const [],
    this.shares = const [],
    this.equipment = const [],
    this.about = '',
    this.steps = const [],
    this.tips = const [],
    this.warnings = const [],
    this.mistakes = const [],
    this.breathing = const [],
  });

  factory _Info.fromGuide(ExerciseGuide g) => _Info(
        video: g.fitVideo,
        thumb: g.fitId == null
            ? null
            : 'assets/fitlib/thumbs/${g.fitId}.webp',
        animation: g.animation,
        // The video shows the movement — the overlay diagram is only worth
        // its space when there is no moving figure at all.
        mapLayers: g.fitVideo == null && g.animation == null
            ? g.muscleMapLayers
            : const [],
        primary: g.primary.map(_pretty).toList(),
        secondary: g.secondary.map(_pretty).toList(),
        steps: g.steps,
        tips: g.formTips,
        mistakes: g.mistakes,
        breathing: g.breathing.isEmpty ? const [] : [g.breathing],
      );

  factory _Info.fromLibrary(LibraryExercise e) => _Info(
        video: e.video,
        thumb: e.thumb,
        animation: e.animation,
        mapLayers:
            e.video == null && e.animation == null ? e.muscleMapLayers : const [],
        primary: e.primaryMuscles,
        secondary: e.secondaryMuscles,
        shares: e.muscleShares,
        equipment: e.equipment,
        about: e.source == LibrarySource.fit ? e.instructions : '',
        steps: e.source == LibrarySource.fit
            ? e.steps
            : e.instructions
                .split(RegExp(r'\n+'))
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList(),
        tips: e.formTips,
        warnings: e.warnings,
        mistakes: e.commonMistakes,
        breathing: e.breathing,
      );

  static String _pretty(String key) => key.replaceAll('-', ' ');
}

class _SheetScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> Function(ThemeData, BuildContext) child;
  const _SheetScaffold(
      {required this.title, required this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      controller: _SheetScroll.of(context),
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 32 + MediaQuery.viewPaddingOf(context).bottom),
      children: [
        Text(title,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w600)),
        if (subtitle.isNotEmpty)
          Text(subtitle,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        ...child(theme, context),
      ],
    );
  }
}

class _ExerciseInfoBody extends ConsumerWidget {
  final Exercise exercise;
  const _ExerciseInfoBody({required this.exercise});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guide = exerciseGuides[exercise.id];

    _Info? info;
    var loading = false;
    if (guide != null) {
      info = _Info.fromGuide(guide);
    } else {
      // Only the name-match fallback needs the parsed libraries.
      final lib = ref.watch(exerciseLibraryProvider);
      loading = lib.isLoading;
      final match = lib.value?.findByName(exercise.name);
      if (match != null) info = _Info.fromLibrary(match);
    }

    return _SheetScaffold(
      title: exercise.name,
      subtitle: exercise.primaryMuscle,
      child: (theme, _) => [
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
          ..._sections(theme, info),
      ],
    );
  }
}

List<Widget> _sections(ThemeData theme, _Info info) => [
      // Figures and clips are drawn on white, so they sit on a white card in
      // both themes. Real video demo first, then a Lottie figure if that's
      // all the source has. The clips are portrait (~0.6 AR) — fixed height,
      // letterboxed by the matching white background.
      if (info.video != null)
        _lightCard(
          SizedBox(
            height: 320,
            child: LoopVideo(asset: info.video!, thumb: info.thumb),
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
              // pixel-aligned, so the layers stretch to the same box with no
              // positioning. BoxFit.fill is deliberate: the box aspect equals
              // the image aspect, and fill is immune to intrinsic-size
              // surprises that made contain zoom-crop on device.
              aspectRatio: 670 / 628,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final layer in info.mapLayers)
                    Image.asset(layer,
                        fit: BoxFit.fill,
                        errorBuilder: (_, _, _) => const SizedBox.shrink()),
                ],
              ),
            ),
          ),
        ),
      ],
      if (info.about.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(info.about, style: theme.textTheme.bodyMedium),
        ),
      // Weighted engagement when the source has it (chip label carries the
      // percentage); plain primary/secondary chips otherwise.
      if (info.shares.isNotEmpty)
        _section(theme, 'Muscles', [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in info.shares)
                _muscleChip(theme, '${s.name} · ${s.pct}%',
                    primary: s.pct >= 50),
            ],
          ),
        ])
      else if (info.primary.isNotEmpty || info.secondary.isNotEmpty)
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
      if (info.equipment.isNotEmpty)
        _section(theme, 'Equipment', [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in info.equipment) _pill(theme, e),
            ],
          ),
        ]),
      if (info.steps.isNotEmpty)
        _section(theme, 'How to do it', [
          for (final (i, s) in info.steps.indexed) _numbered(theme, i + 1, s),
        ]),
      if (info.tips.isNotEmpty)
        _section(
            theme, 'Form tips', [for (final t in info.tips) _bullet(theme, t)]),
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
      if (info.warnings.isNotEmpty)
        _section(theme, 'Watch out for',
            [for (final w in info.warnings) _bullet(theme, w)]),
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

Widget _pill(ThemeData theme, String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: theme.textTheme.bodyMedium),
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
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );

Widget _bullet(ThemeData theme, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('•  ', style: theme.textTheme.bodyMedium),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
