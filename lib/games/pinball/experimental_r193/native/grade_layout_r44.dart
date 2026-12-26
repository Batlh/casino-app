import 'dart:math' as m;

import 'integrated_lab.dart';
import 'divider_layout_r41.dart';
import 'spatial.dart';
import 'plunger.dart';
import 'unified_mechanisms.dart';
import 'timeline_mechanisms.dart';
import 'table_geometry_gate.dart';

class GradedUpper {
  final IntegratedLab lab;
  final double degrees;
  GradedUpper(this.lab, this.degrees) {
    if (!degrees.isFinite || degrees < 0 || degrees >= 8)
      throw ArgumentError('grade');
  }
  double get angle => degrees * m.pi / 180;
  double get grade => m.tan(angle);
  double get height => lab.upper.base.base.lab.height;
  V rotate(V p) => V(
    m.cos(angle) * p.x + m.sin(angle) * p.z,
    p.y,
    -m.sin(angle) * p.x + m.cos(angle) * p.z,
  );
  V get origin => V(0, 0, height + 50 * grade);
  V upperPoint(V p) => origin + rotate(p - V(0, 0, height));
  V gradePoint(V p) => V(p.x, p.y, p.z + grade * (50 - p.x));
  Triangle transform(Triangle f, V Function(V) map) => Triangle(
    f.id,
    map(f.a),
    map(f.b),
    map(f.c),
    f.rebound,
    friction: f.friction,
    partId: f.partId,
  );
  bool deckPart(String id) =>
      id == 'high' ||
      id.startsWith('upper-') ||
      id == 'left-1' ||
      id == 'right-1';
  TimelineMechanismTable raw({int side = 1, int first = 720, int? selected}) {
    final b = dividerRelief(
      lab,
      endX: 300,
      side: side,
      first: first,
      selected: selected,
    );
    if (degrees == 0) return b;
    final fs = [
      for (final f in b.scene.surfaces)
        if (f.partId == 'pop-switch')
          transform(f, upperPoint)
        else if (deckPart(f.partId))
          transform(f, gradePoint)
        else
          f,
    ];
    final rails = [
      for (final r in b.rails)
        CoupledMeshRail(
          Scene(r.shape.radius, [
            for (final f in r.shape.surfaces) transform(f, rotate),
          ]),
          PinballPlunger(
            origin: upperPoint(r.drive.origin),
            axis: rotate(r.drive.axis),
            mass: r.drive.mass,
            radius: r.drive.radius,
            min: r.drive.min,
            max: r.drive.max,
            equilibrium: r.drive.equilibrium,
            spring: r.drive.spring,
            damping: r.drive.damping,
            restitution: r.drive.restitution,
            q: r.drive.q,
            speed: r.drive.speed,
          ),
        ),
    ];
    final ball = Ball(
      upperPoint(b.ball.p),
      rotate(b.ball.v),
      omega: rotate(b.ball.omega),
      mass: b.ball.mass,
    );
    return TimelineMechanismTable(
      Scene(b.scene.radius, fs),
      ball,
      b.control,
      rails: rails,
      hinges: b.hinges,
      plungers: b.plungers,
      gravity: b.gravity,
      drain: b.drain,
    );
  }

  List<RouteContract> get routes {
    if (degrees == 0) return lab.routes;
    final routes = lab.routes,
        r = routes.first,
        k = m.tan(10 * m.pi / 180),
        rad = 10.0;
    final x =
        50 +
        rad * (m.sqrt(1 + k * k) - m.sqrt(1 + grade * grade)) / (k - grade);
    double z(double x) =>
        height + grade * (50 - x) + rad * m.sqrt(1 + grade * grade);
    return [
      RouteContract(
        r.id,
        [V(45, 0, z(45)), V(x, 0, z(x)), ...r.centers.skip(2)],
        r.supportParts,
        ramp: r.ramp,
        maxGrade: r.maxGrade,
        maxTurn: r.maxTurn,
      ),
      ...routes.skip(1),
    ];
  }
}
