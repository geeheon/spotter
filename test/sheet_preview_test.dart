// Temporary visual-dump harness, not a real test: renders the info sheet at
// phone size to PNG so layout can be eyeballed without a device.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/models/models.dart';
import 'package:spotter/theme.dart';
import 'package:spotter/widgets/exercise_info_sheet.dart';

void main() {
  final outDir = Directory('build/sheet_previews')..createSync(recursive: true);

  Future<void> dump(WidgetTester tester, Exercise ex, String name) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: spotterTheme(Brightness.light),
        // The modal sheet lives in the Navigator overlay, so the capture
        // boundary must wrap the whole app, not just the home screen.
        builder: (_, child) => RepaintBoundary(key: key, child: child!),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showExerciseInfoSheet(context, ex),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    // Bounded pumps: the sheet can host looping animations, so
    // pumpAndSettle would never settle. runAsync lets assets decode and
    // the library parse for real.
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 300));
    }

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('${outDir.path}/$name.png').writeAsBytesSync(bytes!);
    // Close the sheet for the next round.
    await tester.tapAt(const Offset(10, 10));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('dump info sheets to PNG', (tester) async {
    await dump(
        tester,
        const Exercise(
            id: 'squat',
            name: 'Squat',
            primaryMuscle: 'Quads',
            repRangeLow: 5,
            repRangeHigh: 6),
        'squat_guide');
    await dump(
        tester,
        const Exercise(
            id: 'custom_plank',
            name: 'Plank',
            primaryMuscle: 'Core',
            repRangeLow: 1,
            repRangeHigh: 1),
        'plank_home_fallback');
    await dump(
        tester,
        const Exercise(
            id: 'custom_hack',
            name: 'Hack Squat · Machine',
            primaryMuscle: 'Quads',
            repRangeLow: 8,
            repRangeHigh: 12),
        'hack_squat_gym_fallback');
  });
}
