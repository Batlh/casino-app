import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';
import 'mechanic_control.dart';
import 'timeline_mechanisms.dart';
import 'rule_events.dart';
import 'table_geometry_gate.dart';
import 'moving_geometry_gate.dart';

/// Isolated mirrored side-lane specimen; not yet attached to R31 full route.
/// Downhill +X, 20 mm virtual ball. Physical separated inlane and outlane
/// with independent supporting surfaces and a real bounded outlane drop.
class LaneLab {
  final int side;
  final double width;
  LaneLab({this.side = 1, this.width = 50}) {
    if (side.abs() != 1 || !width.isFinite || width < 21 || width > 70) {
      throw ArgumentError('lane parameters');
    }
  }
  double get slope => m.tan(4 * m.pi / 180);
  double floor(double x) => -slope * x.clamp(0.0, 240.0);
  V p(double x, double y, double height) => V(x, side * y, floor(x) + height);
  double get ballHeight => 10 * m.sqrt(1 + slope * slope);
  Scene get scene {
    final f = <Triangle>[];
    void quad(
      String id,
      V a,
      V b,
      V c,
      V d, {
      double e = .25,
      double friction = 0,
    }) {
      f.addAll([
        Triangle('$id-a', a, b, c, e, partId: id, friction: friction),
        Triangle('$id-b', a, c, d, e, partId: id, friction: friction),
      ]);
    }

    void wall(String id, double y, double end, {double start = 0}) =>
        quad(id, p(start, y, 0), p(end, y, 0), p(end, y, 35), p(start, y, 35));
    // Inlane maintains support after the outlane deck terminates.
    quad(
      'inlane-deck',
      p(0, -width, 0),
      p(240, -width, 0),
      p(240, 0, 0),
      p(0, 0, 0),
      e: 0,
      friction: .02,
    );
    quad(
      'inlane-end-deck',
      p(240, -width, 0),
      p(280, -width, 0),
      p(280, 0, 0),
      p(240, 0, 0),
      e: 0,
      friction: .02,
    );
    quad(
      'outlane-deck',
      p(0, 0, 0),
      p(240, 0, 0),
      p(240, width, 0),
      p(0, width, 0),
      e: 0,
      friction: .02,
    );
    wall('divider', 0, 240);
    wall('inside-wall', -width, 240);
    wall('inside-wall-end', -width, 280, start: 240);
    wall('outside-wall', width, 240);
    // Outlane chute walls retain the ball past the actual support edge.
    for (final (id, y) in [('chute-inner', 0.0), ('chute-outer', width)]) {
      quad(id, p(240, y, -30), p(320, y, -30), p(320, y, 35), p(240, y, 35));
    }
    quad(
      'inlane-end-stop',
      p(280, -width, 0),
      p(280, 0, 0),
      p(280, 0, 35),
      p(280, -width, 35),
    );
    return Scene(10, f);
  }

  Flipper hinge() => Flipper(
    pivot: p(190, -width + 10, 11),
    length: width - 20,
    radius: 7,
    inertia: 800,
    restAngle: m.pi / 2,
    maxAngle: m.pi / 2 + .15,
    direction: side.toDouble(),
    spring: 10000,
    damping: 1000,
    drive: 600000,
    friction: .15,
    rebound: .3,
  );
  List<RouteContract> get routes => [
    for (final (id, y, end) in [
      ('inlane', -width / 2, 155.0),
      ('outlane', width / 2, 225.0),
    ])
      RouteContract(
        id,
        [p(20, y, ballHeight), p(end, y, ballHeight)],
        [
          {'$id-deck'},
        ],
      ),
  ];
  TimelineMechanismTable raw({
    required bool outlane,
    double offset = 0,
    double speed = 160,
    double lateral = 0,
  }) {
    if (!offset.isFinite ||
        offset.abs() > width / 2 - 10 ||
        speed < 0 ||
        speed > 500 ||
        !speed.isFinite ||
        !lateral.isFinite ||
        lateral.abs() > 200)
      throw ArgumentError('launch');
    final y = (outlane ? 1 : -1) * width / 2 + offset;
    final gate = side == 1
        ? DrainGate(240, 320, 10, width - 10, floor(240) - 20)
        : DrainGate(240, 320, -width + 10, -10, floor(240) - 20);
    return TimelineMechanismTable(
      scene,
      Ball(
        p(20, y, ballHeight + .01),
        V(speed, side * lateral, -slope * speed),
      ),
      MechanicControl(const []),
      hinges: [hinge()],
      drain: gate,
    );
  }

  MovingGeometryReport gate() =>
      validateMovingTimelineGeometry(raw(outlane: true), routes);
}
