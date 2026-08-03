import 'dart:ui';

/// Key-pose data for the minimal line-figure exercise animations, keyed by
/// exercise id. The bundled library has no animations for barbell/cable/
/// machine lifts, so these are drawn in-app by `ExerciseFigureView`
/// (lib/widgets/exercise_figure.dart): a side-view jointed figure tweened
/// between [FigurePose]s on a fixed 480 x 420 canvas (same aspect as the
/// library's Lottie files). The figure faces LEFT — x decreases toward the
/// front of the movement.
///
/// test/data/exercise_figures_test.dart checks every pose stays on-canvas
/// and that shin/thigh/torso lengths stay consistent between poses (arms are
/// exempt: bent arms foreshorten in side view).

class FigurePose {
  final Offset head; // centre of the head circle
  final Offset shoulder;
  final Offset hip;
  final Offset knee;
  final Offset ankle;
  final Offset toe;
  final Offset elbow;
  final Offset hand;

  const FigurePose({
    required this.head,
    required this.shoulder,
    required this.hip,
    required this.knee,
    required this.ankle,
    required this.toe,
    required this.elbow,
    required this.hand,
  });

  static FigurePose lerp(FigurePose a, FigurePose b, double t) => FigurePose(
        head: Offset.lerp(a.head, b.head, t)!,
        shoulder: Offset.lerp(a.shoulder, b.shoulder, t)!,
        hip: Offset.lerp(a.hip, b.hip, t)!,
        knee: Offset.lerp(a.knee, b.knee, t)!,
        ankle: Offset.lerp(a.ankle, b.ankle, t)!,
        toe: Offset.lerp(a.toe, b.toe, t)!,
        elbow: Offset.lerp(a.elbow, b.elbow, t)!,
        hand: Offset.lerp(a.hand, b.hand, t)!,
      );
}

/// What the figure holds, drawn at the hand (or ankle for [anklePad]).
enum FigureEquipment { none, barbell, dumbbell, cableHandle, anklePad }

/// A static line in the scene — bench, bar, upright, pad.
class FigureProp {
  final Offset from;
  final Offset to;
  final double width;
  const FigureProp(this.from, this.to, this.width);
}

class FigureSpec {
  /// Exactly two key poses; playback tweens A -> B -> A with ease-in-out.
  final FigurePose down;
  final FigurePose up;
  final FigureEquipment equipment;

  /// Cable machines: a line is drawn from here to the hand.
  final Offset? cableAnchor;
  final List<FigureProp> props;

  /// Draw the floor line (off for hanging/suspended movements).
  final bool ground;

  const FigureSpec({
    required this.down,
    required this.up,
    this.equipment = FigureEquipment.none,
    this.cableAnchor,
    this.props = const [],
    this.ground = true,
  });
}

const exerciseFigures = <String, FigureSpec>{
  'squat': FigureSpec(
    equipment: FigureEquipment.barbell,
    up: FigurePose(
      head: Offset(229, 120),
      shoulder: Offset(233, 152),
      hip: Offset(240, 238),
      knee: Offset(240, 310),
      ankle: Offset(240, 380),
      toe: Offset(205, 380),
      elbow: Offset(258, 196),
      hand: Offset(256, 140),
    ),
    down: FigurePose(
      head: Offset(236, 200),
      shoulder: Offset(242, 232),
      hip: Offset(272, 310),
      knee: Offset(205, 318),
      ankle: Offset(240, 380),
      toe: Offset(205, 380),
      elbow: Offset(266, 276),
      hand: Offset(262, 220),
    ),
  ),
  'bench_flat': FigureSpec(
    equipment: FigureEquipment.barbell,
    props: [FigureProp(Offset(155, 305), Offset(360, 305), 14)],
    up: FigurePose(
      head: Offset(348, 278),
      shoulder: Offset(312, 290),
      hip: Offset(226, 290),
      knee: Offset(155, 300),
      ankle: Offset(150, 370),
      toe: Offset(122, 372),
      elbow: Offset(300, 240),
      hand: Offset(292, 190),
    ),
    down: FigurePose(
      head: Offset(348, 278),
      shoulder: Offset(312, 290),
      hip: Offset(226, 290),
      knee: Offset(155, 300),
      ankle: Offset(150, 370),
      toe: Offset(122, 372),
      elbow: Offset(335, 272),
      hand: Offset(292, 248),
    ),
  ),
  'deadlift': FigureSpec(
    equipment: FigureEquipment.barbell,
    down: FigurePose(
      head: Offset(228, 194),
      shoulder: Offset(240, 225),
      hip: Offset(300, 280),
      knee: Offset(232, 315),
      ankle: Offset(240, 380),
      toe: Offset(205, 380),
      elbow: Offset(233, 283),
      hand: Offset(227, 341),
    ),
    up: FigurePose(
      head: Offset(240, 120),
      shoulder: Offset(246, 152),
      hip: Offset(244, 238),
      knee: Offset(240, 310),
      ankle: Offset(240, 380),
      toe: Offset(205, 380),
      elbow: Offset(243, 210),
      hand: Offset(240, 268),
    ),
  ),
  'lat_pulldown': FigureSpec(
    equipment: FigureEquipment.cableHandle,
    cableAnchor: Offset(235, 45),
    props: [FigureProp(Offset(225, 310), Offset(295, 310), 12)],
    up: FigurePose(
      head: Offset(274, 186),
      shoulder: Offset(276, 218),
      hip: Offset(262, 302),
      knee: Offset(196, 308),
      ankle: Offset(192, 378),
      toe: Offset(164, 378),
      elbow: Offset(258, 172),
      hand: Offset(245, 120),
    ),
    down: FigurePose(
      head: Offset(274, 186),
      shoulder: Offset(276, 218),
      hip: Offset(262, 302),
      knee: Offset(196, 308),
      ankle: Offset(192, 378),
      toe: Offset(164, 378),
      elbow: Offset(290, 252),
      hand: Offset(258, 208),
    ),
  ),
  'seated_row': FigureSpec(
    equipment: FigureEquipment.cableHandle,
    cableAnchor: Offset(120, 255),
    props: [
      FigureProp(Offset(250, 308), Offset(320, 308), 12),
      FigureProp(Offset(160, 330), Offset(185, 300), 10),
    ],
    down: FigurePose(
      head: Offset(295, 182),
      shoulder: Offset(298, 215),
      hip: Offset(288, 300),
      knee: Offset(222, 292),
      ankle: Offset(172, 308),
      toe: Offset(158, 292),
      elbow: Offset(262, 232),
      hand: Offset(215, 242),
    ),
    up: FigurePose(
      head: Offset(295, 182),
      shoulder: Offset(298, 215),
      hip: Offset(288, 300),
      knee: Offset(222, 292),
      ankle: Offset(172, 308),
      toe: Offset(158, 292),
      elbow: Offset(330, 240),
      hand: Offset(285, 245),
    ),
  ),
  'dips': FigureSpec(
    ground: false,
    props: [
      FigureProp(Offset(300, 218), Offset(365, 218), 8),
      FigureProp(Offset(332, 218), Offset(332, 395), 8),
    ],
    up: FigurePose(
      head: Offset(322, 88),
      shoulder: Offset(328, 120),
      hip: Offset(310, 205),
      knee: Offset(322, 272),
      ankle: Offset(348, 318),
      toe: Offset(342, 342),
      elbow: Offset(330, 170),
      hand: Offset(332, 218),
    ),
    down: FigurePose(
      head: Offset(315, 140),
      shoulder: Offset(322, 172),
      hip: Offset(302, 255),
      knee: Offset(315, 322),
      ankle: Offset(342, 365),
      toe: Offset(336, 388),
      elbow: Offset(352, 180),
      hand: Offset(332, 218),
    ),
  ),
  'iso_bicep_curl': FigureSpec(
    equipment: FigureEquipment.dumbbell,
    props: [
      FigureProp(Offset(255, 308), Offset(325, 308), 12),
      FigureProp(Offset(302, 268), Offset(226, 252), 12),
    ],
    down: FigurePose(
      head: Offset(294, 182),
      shoulder: Offset(297, 215),
      hip: Offset(292, 300),
      knee: Offset(226, 304),
      ankle: Offset(222, 378),
      toe: Offset(195, 378),
      elbow: Offset(240, 248),
      hand: Offset(218, 300),
    ),
    up: FigurePose(
      head: Offset(294, 182),
      shoulder: Offset(297, 215),
      hip: Offset(292, 300),
      knee: Offset(226, 304),
      ankle: Offset(222, 378),
      toe: Offset(195, 378),
      elbow: Offset(240, 248),
      hand: Offset(248, 206),
    ),
  ),
  'tricep_pulldown': FigureSpec(
    equipment: FigureEquipment.cableHandle,
    cableAnchor: Offset(200, 40),
    up: FigurePose(
      head: Offset(252, 120),
      shoulder: Offset(258, 153),
      hip: Offset(250, 238),
      knee: Offset(247, 310),
      ankle: Offset(247, 380),
      toe: Offset(212, 380),
      elbow: Offset(272, 212),
      hand: Offset(242, 180),
    ),
    down: FigurePose(
      head: Offset(252, 120),
      shoulder: Offset(258, 153),
      hip: Offset(250, 238),
      knee: Offset(247, 310),
      ankle: Offset(247, 380),
      toe: Offset(212, 380),
      elbow: Offset(272, 212),
      hand: Offset(240, 256),
    ),
  ),
  'incline_db_press': FigureSpec(
    equipment: FigureEquipment.dumbbell,
    props: [FigureProp(Offset(190, 335), Offset(310, 248), 14)],
    down: FigurePose(
      head: Offset(312, 232),
      shoulder: Offset(288, 258),
      hip: Offset(220, 315),
      knee: Offset(152, 322),
      ankle: Offset(150, 378),
      toe: Offset(122, 378),
      elbow: Offset(318, 295),
      hand: Offset(295, 258),
    ),
    up: FigurePose(
      head: Offset(312, 232),
      shoulder: Offset(288, 258),
      hip: Offset(220, 315),
      knee: Offset(152, 322),
      ankle: Offset(150, 378),
      toe: Offset(122, 378),
      elbow: Offset(295, 208),
      hand: Offset(300, 158),
    ),
  ),
  'cable_fly_mid': FigureSpec(
    equipment: FigureEquipment.cableHandle,
    cableAnchor: Offset(420, 168),
    down: FigurePose(
      head: Offset(254, 122),
      shoulder: Offset(260, 155),
      hip: Offset(256, 238),
      knee: Offset(253, 310),
      ankle: Offset(253, 380),
      toe: Offset(218, 380),
      elbow: Offset(308, 172),
      hand: Offset(355, 190),
    ),
    up: FigurePose(
      head: Offset(254, 122),
      shoulder: Offset(260, 155),
      hip: Offset(256, 238),
      knee: Offset(253, 310),
      ankle: Offset(253, 380),
      toe: Offset(218, 380),
      elbow: Offset(212, 172),
      hand: Offset(165, 190),
    ),
  ),
  'pullups': FigureSpec(
    ground: false,
    props: [FigureProp(Offset(210, 88), Offset(350, 88), 8)],
    down: FigurePose(
      head: Offset(264, 158),
      shoulder: Offset(279, 188),
      hip: Offset(287, 272),
      knee: Offset(278, 340),
      ankle: Offset(296, 382),
      toe: Offset(288, 402),
      elbow: Offset(277, 138),
      hand: Offset(275, 88),
    ),
    up: FigurePose(
      head: Offset(264, 88),
      shoulder: Offset(280, 128),
      hip: Offset(288, 212),
      knee: Offset(279, 280),
      ankle: Offset(297, 322),
      toe: Offset(289, 342),
      elbow: Offset(300, 140),
      hand: Offset(275, 88),
    ),
  ),
  'decline_bench': FigureSpec(
    equipment: FigureEquipment.barbell,
    props: [
      FigureProp(Offset(165, 268), Offset(355, 310), 14),
      FigureProp(Offset(168, 240), Offset(168, 268), 10),
    ],
    up: FigurePose(
      head: Offset(345, 282),
      shoulder: Offset(315, 292),
      hip: Offset(230, 272),
      knee: Offset(168, 252),
      ankle: Offset(180, 310),
      toe: Offset(204, 316),
      elbow: Offset(318, 242),
      hand: Offset(315, 192),
    ),
    down: FigurePose(
      head: Offset(345, 282),
      shoulder: Offset(315, 292),
      hip: Offset(230, 272),
      knee: Offset(168, 252),
      ankle: Offset(180, 310),
      toe: Offset(204, 316),
      elbow: Offset(338, 278),
      hand: Offset(295, 250),
    ),
  ),
  'ab_tower_knee_raise': FigureSpec(
    ground: false,
    props: [
      FigureProp(Offset(308, 135), Offset(308, 400), 12),
      FigureProp(Offset(238, 205), Offset(305, 205), 12),
    ],
    down: FigurePose(
      head: Offset(290, 132),
      shoulder: Offset(296, 165),
      hip: Offset(294, 250),
      knee: Offset(288, 320),
      ankle: Offset(292, 388),
      toe: Offset(276, 398),
      elbow: Offset(258, 202),
      hand: Offset(215, 202),
    ),
    up: FigurePose(
      head: Offset(290, 132),
      shoulder: Offset(296, 165),
      hip: Offset(288, 242),
      knee: Offset(232, 238),
      ankle: Offset(258, 290),
      toe: Offset(246, 308),
      elbow: Offset(258, 202),
      hand: Offset(215, 202),
    ),
  ),
  'leg_ext_curl': FigureSpec(
    equipment: FigureEquipment.anklePad,
    props: [
      FigureProp(Offset(252, 300), Offset(330, 300), 14),
      FigureProp(Offset(332, 210), Offset(338, 296), 12),
    ],
    down: FigurePose(
      head: Offset(298, 174),
      shoulder: Offset(302, 207),
      hip: Offset(295, 292),
      knee: Offset(230, 288),
      ankle: Offset(238, 356),
      toe: Offset(228, 372),
      elbow: Offset(305, 255),
      hand: Offset(298, 296),
    ),
    up: FigurePose(
      head: Offset(298, 174),
      shoulder: Offset(302, 207),
      hip: Offset(295, 292),
      knee: Offset(230, 288),
      ankle: Offset(162, 280),
      toe: Offset(140, 290),
      elbow: Offset(305, 255),
      hand: Offset(298, 296),
    ),
  ),
};
