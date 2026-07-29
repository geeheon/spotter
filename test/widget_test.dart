import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/models/models.dart';
import 'package:spotter/theme.dart';

void main() {
  testWidgets('app theme builds and renders', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: spotterTheme(Brightness.light),
      home: const Scaffold(body: Center(child: Text('Spotter'))),
    ));
    expect(find.text('Spotter'), findsOneWidget);
  });

  test('Profile round-trips through a map', () {
    const p = Profile(
        name: 'Lifter',
        goal: Goal.both,
        daysPerWeek: 3,
        weightKg: 75,
        heightCm: 175);
    final back = Profile.fromMap(p.toMap());
    expect(back.name, 'Lifter');
    expect(back.goal, Goal.both);
    expect(back.daysPerWeek, 3);
    expect(back.weightKg, 75);
    expect(back.heightCm, 175);
  });

  test('WorkoutSet round-trips through a map', () {
    final s = WorkoutSet(
        id: 'x',
        exerciseId: 'squat',
        setIndex: 0,
        reps: 6,
        weightKg: 60,
        rpe: 7,
        loggedAt: DateTime(2026, 1, 1));
    final back = WorkoutSet.fromMap('x', s.toMap());
    expect(back.reps, 6);
    expect(back.weightKg, 60);
    expect(back.rpe, 7);
    expect(back.exerciseId, 'squat');
  });
}
