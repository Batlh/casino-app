import 'dart:math' as m;

import 'contained_lab.dart';
import 'multi_input_lab.dart';
import 'spatial.dart';
import 'hinge.dart';
import 'timeline_mechanisms.dart';
import 'rule_events.dart';
import 'table_geometry_gate.dart';
import 'moving_geometry_gate.dart';

/// Standalone pinball geometry: real sloped floor and passive drain guides.
class SlopedLab {
  final ContainedLab base;
  final double gradeDeg, funnelStart, crossGravity;
  final bool retainExitWalls;
  SlopedLab({
    this.gradeDeg = 4,
    this.funnelStart = 250,
    this.crossGravity = 0,
    this.retainExitWalls = false,
    double bankEndX = -125,
  }) : base = ContainedLab(bankEndX: bankEndX) {
    if (!crossGravity.isFinite ||
        crossGravity.abs() > 500 ||
        !gradeDeg.isFinite ||
        gradeDeg <= 0 ||
        gradeDeg >= 9 ||
        !funnelStart.isFinite ||
        funnelStart < 235 ||
        funnelStart > 295)
      throw ArgumentError('slope geometry');
  }
  double get g => m.tan(gradeDeg * m.pi / 180);
  double floor(double x) => -g * (x.clamp(150.0, 330.0) - 150);
  V lower(V p) => V(p.x, p.y, p.z + floor(p.x));
  List<RouteContract> get routes {
    final r = base.base.lab.routes.single, s = m.tan(10 * m.pi / 180);
    final x = 150 + 10 * (m.sqrt(1 + s * s) - m.sqrt(1 + g * g)) / (s - g);
    double z(double x) => floor(x) + 10 * m.sqrt(1 + g * g);
    return [
      RouteContract(
        'descending-return',
        [r.centers[0], r.centers[1], V(x, 0, z(x)), V(175, 0, z(175))],
        r.supportParts,
        ramp: true,
        maxGrade: 20,
        maxTurn: 20,
      ),
      RouteContract(
        'drain-feed',
        [V(250, 0, z(250)), V(320, 0, z(320))],
        [
          {'low'},
        ],
      ),
    ];
  }

  TimelineMechanismTable raw(List<InputSpan> spans) {
    final t = base.raw(), old = t.hinges.single;
    final faces = <Triangle>[];
    for (final f in t.scene.surfaces) {
      final id = f.partId;
      if (!retainExitWalls && (id == 'left-3' || id == 'right-3')) continue;
      final transform =
          id == 'low' ||
          id.endsWith('-3') ||
          id.startsWith('lower-') ||
          id.startsWith('end-') ||
          id.startsWith('drain-guide-');
      faces.add(
        transform
            ? Triangle(
                f.id,
                lower(f.a),
                lower(f.b),
                lower(f.c),
                f.rebound,
                friction: f.friction,
                partId: id,
              )
            : f,
      );
    }
    for (final dir in [-1.0, 1.0]) {
      final id = dir < 0 ? 'funnel-south' : 'funnel-north';
      final a = lower(V(funnelStart, dir * 120, 0)),
          b = lower(V(330, dir * 35, 0)),
          top = const V(0, 0, 40);
      faces.addAll([
        Triangle('$id-a', a, b, b + top, .25, partId: id),
        Triangle('$id-b', a, b + top, a + top, .25, partId: id),
      ]);
    }
    final hinge = Flipper(
      pivot: lower(old.pivot),
      length: old.length,
      radius: old.radius,
      inertia: old.inertia,
      restAngle: old.restAngle,
      maxAngle: old.maxAngle,
      direction: old.direction,
      spring: old.spring,
      damping: old.damping,
      drive: old.drive,
      friction: old.friction,
      rebound: old.rebound,
    );
    return TimelineMechanismTable(
      Scene(10, faces),
      t.ball,
      MultiInputControl(spans),
      rails: t.rails,
      hinges: [hinge],
      gravity: V(
        0,
        crossGravity,
        -m.sqrt(9810 * 9810 - crossGravity * crossGravity),
      ),
      drain: DrainGate(330, 450, -25, 25, floor(330) - 20),
    );
  }

  MovingGeometryReport gate() =>
      validateMovingTimelineGeometry(raw(const []), routes);
}
