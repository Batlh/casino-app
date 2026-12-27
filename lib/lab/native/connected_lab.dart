import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';
import 'plunger.dart';
import 'mechanic_control.dart';
import 'shaped_mechanics.dart';
import 'unified_mechanisms.dart';
import 'timeline_mechanisms.dart';
import 'rule_events.dart';
import 'table_geometry_gate.dart';
import 'moving_geometry_gate.dart';

/// Bounded synthetic virtual-pinball layout: the bumper is on the high deck,
/// the return descends in the actual ejection direction and meets a flipper on
/// the low deck. No physics correction or scripted transfer is applied.
class ConnectedInput {
  final double returnWidth, gradeDeg, hingeX;
  const ConnectedInput({
    this.returnWidth = 80,
    this.gradeDeg = 10,
    this.hingeX = 200,
  });
  void validate() {
    if (![returnWidth, gradeDeg, hingeX].every((v) => v.isFinite) ||
        returnWidth < 8 ||
        returnWidth > 120 ||
        gradeDeg < 2 ||
        gradeDeg > 15 ||
        hingeX < 195 ||
        hingeX > 250)
      throw ArgumentError('connected geometry bounds');
  }
}

class ConnectedLab {
  final ConnectedInput input;
  final Scene scene;
  final List<RouteContract> routes;
  final double height;
  ConnectedLab._(this.input, this.scene, this.routes, this.height);
  factory ConnectedLab.build(ConnectedInput input) {
    input.validate();
    final slope = m.tan(input.gradeDeg * m.pi / 180),
        h = 100 * slope,
        half = input.returnWidth / 2;
    const r = 10.0;
    final f = <Triangle>[];
    void deck(String id, double x0, double x1, double z0, double z1) {
      f.addAll([
        Triangle(
          '$id-a',
          V(x0, -120, z0),
          V(x1, -120, z1),
          V(x1, 120, z1),
          0,
          friction: .02,
          partId: id,
        ),
        Triangle(
          '$id-b',
          V(x0, -120, z0),
          V(x1, 120, z1),
          V(x0, 120, z0),
          0,
          friction: .02,
          partId: id,
        ),
      ]);
    }

    void wall(String id, double y, double x0, double x1, double z0, double z1) {
      f.addAll([
        Triangle(
          '$id-a',
          V(x0, y, z0),
          V(x1, y, z1),
          V(x1, y, z1 + 30),
          .2,
          partId: id,
        ),
        Triangle(
          '$id-b',
          V(x0, y, z0),
          V(x1, y, z1 + 30),
          V(x0, y, z0 + 30),
          .2,
          partId: id,
        ),
      ]);
    }

    deck('high', -180, 50, h, h);
    deck('return', 50, 150, h, 0);
    deck('low', 150, 330, 0, 0);
    for (final (id, y) in [('left', -half), ('right', half)]) {
      wall('$id-1', y, 45, 50, h, h);
      wall('$id-2', y, 50, 150, h, 0);
      wall('$id-3', y, 150, 175, 0, 0);
    }
    final shift = V(0, 0, h);
    f.addAll([
      for (final t in skirt('pop-switch', 9, 0, 5, 32, 0))
        Triangle(
          t.id,
          t.a + shift,
          t.b + shift,
          t.c + shift,
          t.rebound,
          partId: t.partId,
        ),
    ]);
    final s = r * (m.sqrt(1 + slope * slope) - 1) / slope;
    final routes = [
      RouteContract(
        'descending-return',
        [
          V(45, 0, h + r),
          V(50 + s, 0, h + r),
          V(150 + s, 0, r),
          const V(175, 0, r),
        ],
        [
          {'high'},
          {'return'},
          {'low'},
        ],
        ramp: true,
        maxGrade: 20,
        maxTurn: 20,
      ),
    ];
    return ConnectedLab._(input, Scene(r, f), List.unmodifiable(routes), h);
  }
  TimelineMechanismTable raw({bool enabled = true, double launchAngle = .1}) {
    if (!launchAngle.isFinite || launchAngle.abs() > .3)
      throw ArgumentError('synthetic launch angle');
    final ring = [
      for (final t in annularRing('pop-ring', 12, 32, 25, 39, 32, .4))
        Triangle(
          t.id,
          t.a,
          t.b,
          t.c,
          t.rebound,
          friction: .03,
          partId: t.partId,
        ),
    ];
    final drive = PinballPlunger(
      origin: V(0, 0, height),
      axis: const V(0, 0, -1),
      mass: .15,
      radius: .01,
      min: 0,
      max: 12,
      equilibrium: 0,
      spring: 50,
      damping: 1,
      restitution: 0,
      q: 0,
    );
    final hinge = Flipper(
      pivot: V(input.hingeX, -35, 10),
      length: 80,
      radius: 7,
      inertia: 500,
      restAngle: -m.pi / 2,
      maxAngle: -m.pi / 2 + .7,
      direction: -1,
      spring: 1000,
      damping: 20,
      drive: 0,
      friction: .08,
      rebound: .4,
    );
    final a = V(m.cos(launchAngle), m.sin(launchAngle), 0);
    return TimelineMechanismTable(
      scene,
      Ball(a * 24 + V(0, 0, height + 10), a * (-100)),
      MechanicControl(
        enabled
            ? [
                PulseBinding(
                  sensor: 'mesh:pop-switch',
                  mechanism: 0,
                  linear: true,
                  duration: .03,
                  cooldown: .2,
                  force: 1800,
                ),
              ]
            : [],
      ),
      rails: [CoupledMeshRail(Scene(10, ring), drive)],
      hinges: [hinge],
      drain: DrainGate(-180, 500, 120, 500, -20),
    );
  }

  MovingGeometryReport gate() => validateMovingTimelineGeometry(raw(), routes);
  TimelineMechanismTable admit({bool enabled = true, double launchAngle = .1}) {
    if (!gate().accepted) throw StateError('geometry rejected');
    return raw(enabled: enabled, launchAngle: launchAngle);
  }
}
