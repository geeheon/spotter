import 'package:flutter/material.dart';

import '../data/exercise_figures.dart';
import '../theme.dart';

/// Draws one [FigureSpec] as a looping side-view line-figure animation:
/// down-pose to up-pose and back, ease-in-out. Drawn for the info sheet's
/// white figure card, so the palette is fixed rather than theme-derived.
class ExerciseFigureView extends StatefulWidget {
  final FigureSpec spec;
  const ExerciseFigureView(this.spec, {super.key});

  @override
  State<ExerciseFigureView> createState() => _ExerciseFigureViewState();
}

class _ExerciseFigureViewState extends State<ExerciseFigureView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved =
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    return AnimatedBuilder(
      animation: curved,
      builder: (_, _) => CustomPaint(
        painter: FigurePainter(
          FigurePose.lerp(widget.spec.down, widget.spec.up, curved.value),
          widget.spec,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class FigurePainter extends CustomPainter {
  static const _canvas = Size(480, 420);
  static const _figure = Color(0xFF455A64);
  static const _prop = Color(0xFFCFD8DC);
  static const _cable = Color(0xFFB0BEC5);
  static const _accent = SpotterColors.up;

  final FigurePose pose;
  final FigureSpec spec;
  const FigurePainter(this.pose, this.spec);

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide == 0
        ? 1.0
        : (size.width / _canvas.width < size.height / _canvas.height
            ? size.width / _canvas.width
            : size.height / _canvas.height);
    canvas.translate((size.width - _canvas.width * scale) / 2,
        (size.height - _canvas.height * scale) / 2);
    canvas.scale(scale);

    if (spec.ground) {
      canvas.drawLine(const Offset(130, 382), const Offset(370, 382),
          _stroke(_prop, 4));
    }
    for (final p in spec.props) {
      canvas.drawLine(p.from, p.to, _stroke(_prop, p.width));
    }
    if (spec.cableAnchor != null) {
      canvas.drawLine(spec.cableAnchor!, pose.hand, _stroke(_cable, 4));
    }

    final leg = Path()
      ..moveTo(pose.toe.dx, pose.toe.dy)
      ..lineTo(pose.ankle.dx, pose.ankle.dy)
      ..lineTo(pose.knee.dx, pose.knee.dy)
      ..lineTo(pose.hip.dx, pose.hip.dy);
    canvas.drawPath(leg, _stroke(_figure, 12));
    canvas.drawLine(pose.hip, pose.shoulder, _stroke(_figure, 14));
    final arm = Path()
      ..moveTo(pose.shoulder.dx, pose.shoulder.dy)
      ..lineTo(pose.elbow.dx, pose.elbow.dy)
      ..lineTo(pose.hand.dx, pose.hand.dy);
    canvas.drawPath(arm, _stroke(_figure, 10));
    canvas.drawCircle(pose.head, 22, Paint()..color = _figure);

    switch (spec.equipment) {
      case FigureEquipment.barbell:
        canvas.drawCircle(pose.hand, 36, _stroke(_accent, 10));
        canvas.drawCircle(pose.hand, 7, Paint()..color = _accent);
      case FigureEquipment.dumbbell:
        canvas.drawLine(pose.hand - const Offset(14, 0),
            pose.hand + const Offset(14, 0), _stroke(_accent, 6));
        canvas.drawCircle(
            pose.hand - const Offset(14, 0), 10, Paint()..color = _accent);
        canvas.drawCircle(
            pose.hand + const Offset(14, 0), 10, Paint()..color = _accent);
      case FigureEquipment.cableHandle:
        canvas.drawCircle(pose.hand, 9, Paint()..color = _accent);
      case FigureEquipment.anklePad:
        canvas.drawCircle(pose.ankle, 12, Paint()..color = _accent);
      case FigureEquipment.none:
        break;
    }
  }

  @override
  bool shouldRepaint(FigurePainter old) =>
      old.pose != pose || old.spec != spec;
}
