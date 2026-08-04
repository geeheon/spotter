// Regression guard for the cool-down card layout on the finish sheet.
//
// The app theme sets FilledButton minimumSize to Size.fromHeight(52) — an
// INFINITE minimum width. In a Column that is what makes buttons full-bleed,
// but the cool-down card puts a button in a Row: the button demanded the whole
// row, the Expanded label beside it collapsed to roughly one character per
// line, and "Start" was pushed off the sheet entirely — so the guided
// stretch flow was unreachable.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/cooldown_stretches.dart';
import 'package:spotter/data/exercise_library.dart';
import 'package:spotter/engine/cooldown.dart';
import 'package:spotter/theme.dart';
import 'package:spotter/widgets/workout_summary_sheet.dart';

const _summary = WorkoutSummaryData(
  dayName: 'Workout B',
  duration: Duration(minutes: 59, seconds: 6),
  volumeKg: 2980,
  setsDone: 18,
  setsPlanned: 18,
  prLines: [],
  exercises: [
    SummaryExerciseLine(name: 'Bench Press (Flat)', topSet: '30 kg × 12'),
  ],
);

const _stretches = [
  CooldownStretch(
    region: StretchRegion.chest,
    exercise: LibraryExercise(
      source: LibrarySource.fit,
      id: 691,
      name: 'Chest muscles stretch',
      instructions: '',
      primaryMuscles: [],
      secondaryMuscles: [],
    ),
  ),
  CooldownStretch(
    region: StretchRegion.triceps,
    exercise: LibraryExercise(
      source: LibrarySource.fit,
      id: 479,
      name: 'Overhead triceps stretch',
      instructions: '',
      primaryMuscles: [],
      secondaryMuscles: [],
    ),
  ),
];

void main() {
  testWidgets('cool-down card keeps its label readable beside the button',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: spotterTheme(Brightness.dark),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showWorkoutSummarySheet(context, _summary,
                  stretches: _stretches),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // The button must not eat the row. Before the fix it took the full width
    // and the label wrapped one letter at a time.
    final button = find.widgetWithText(FilledButton, 'Start');
    expect(button, findsOneWidget);
    final buttonWidth = tester.getSize(button).width;
    final sheetWidth = tester.getSize(find.byType(MaterialApp)).width;
    expect(buttonWidth, lessThan(sheetWidth / 3));

    // And the label still fits on one line, not one glyph per line.
    final title = tester.getSize(find.text('Cool-down'));
    expect(title.width, greaterThan(60));
    expect(title.height, lessThan(40));
  });
}
