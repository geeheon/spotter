import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/data/exercise_figures.dart';
import 'package:spotter/data/exercise_guides.dart';

/// Geometry sanity checks on the hand-authored figure poses: everything on
/// the 480 x 420 canvas, and leg/torso segment lengths consistent between
/// the two key poses so limbs don't visibly stretch mid-tween. Arms are
/// exempt — a bent arm foreshortens legitimately in side view.
void main() {
  const canvas = Size(480, 420);

  List<Offset> points(FigurePose p) =>
      [p.head, p.shoulder, p.hip, p.knee, p.ankle, p.toe, p.elbow, p.hand];

  double d(Offset a, Offset b) => (a - b).distance;

  test('every seeded lift has a figure or a matching library animation', () {
    final withAnimation = exerciseGuides.entries
        .where((e) => e.value.animation != null)
        .map((e) => e.key)
        .toSet();
    for (final id in exerciseGuides.keys) {
      expect(
          exerciseFigures.containsKey(id) || withAnimation.contains(id), isTrue,
          reason: '$id has neither a figure nor an animation');
      expect(
          exerciseFigures.containsKey(id) && withAnimation.contains(id), isFalse,
          reason: '$id has both a figure and an animation');
    }
  });

  test('poses stay on canvas (head circle and stroke widths included)', () {
    exerciseFigures.forEach((id, spec) {
      for (final pose in [spec.down, spec.up]) {
        for (final pt in points(pose)) {
          expect(pt.dx, inInclusiveRange(20, canvas.width - 20),
              reason: '$id x=${pt.dx}');
          expect(pt.dy, inInclusiveRange(20, canvas.height - 10),
              reason: '$id y=${pt.dy}');
        }
      }
      for (final prop in spec.props) {
        for (final pt in [prop.from, prop.to]) {
          expect(pt.dx, inInclusiveRange(0, canvas.width), reason: id);
          expect(pt.dy, inInclusiveRange(0, canvas.height), reason: id);
        }
      }
    });
  });

  test('leg and torso segment lengths consistent between poses', () {
    exerciseFigures.forEach((id, spec) {
      final segments = {
        'torso': (FigurePose p) => d(p.hip, p.shoulder),
        'thigh': (FigurePose p) => d(p.hip, p.knee),
        'shin': (FigurePose p) => d(p.knee, p.ankle),
      };
      segments.forEach((name, len) {
        final a = len(spec.down);
        final b = len(spec.up);
        expect(a, greaterThan(20), reason: '$id $name collapsed');
        // Within 35% of each other — beyond that the tween visibly stretches.
        expect((a - b).abs() / ((a + b) / 2), lessThan(0.35),
            reason: '$id $name drifts: $a vs $b');
      });
    });
  });

  test('cable exercises declare an anchor', () {
    exerciseFigures.forEach((id, spec) {
      expect(spec.equipment == FigureEquipment.cableHandle,
          spec.cableAnchor != null,
          reason: id);
    });
  });
}
