// Temporary visual-dump harness, not a real test: renders every figure pose
// to PNG so the poses can be eyeballed without a device. Delete freely.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/exercise_figures.dart';
import 'package:spotter/widgets/exercise_figure.dart';

void main() {
  final outDir = Directory('build/figure_previews')..createSync(recursive: true);

  testWidgets('dump figure poses to PNG', (tester) async {
    for (final entry in exerciseFigures.entries) {
      for (final (t, label) in [(0.0, 'down'), (0.5, 'mid'), (1.0, 'up')]) {
        final key = GlobalKey();
        final pose = FigurePose.lerp(entry.value.down, entry.value.up, t);
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: RepaintBoundary(
                key: key,
                child: Container(
                  width: 480,
                  height: 420,
                  color: Colors.white,
                  child: CustomPaint(
                      painter: FigurePainter(pose, entry.value),
                      size: const Size(480, 420)),
                ),
              ),
            ),
          ),
        );
        final boundary = key.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final bytes = await tester.runAsync(() async {
          final image = await boundary.toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          return data!.buffer.asUint8List();
        });
        File('${outDir.path}/${entry.key}_$label.png')
            .writeAsBytesSync(bytes!);
      }
    }
  });
}
