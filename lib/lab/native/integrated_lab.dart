import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';
import 'plunger.dart';
import 'mechanic_control.dart';
import 'timeline_mechanisms.dart';
import 'table_geometry_gate.dart';
import 'moving_geometry_gate.dart';
import 'sloped_lab.dart';
import 'dual_lane_lab.dart';
import 'rule_events.dart';

/// A union with truthful bounding metadata; actual crossing checks the
/// individual disjoint rectangles rather than the overall envelope.
class IntegratedDrain extends DrainGate {
  final List<DrainGate> mouths;
  factory IntegratedDrain(List<DrainGate> entries) {
    if (entries.length != 3 || entries.any((e) => e.z != entries.first.z))
      throw ArgumentError('three coplanar mouths');
    for (int i = 0; i < entries.length; i++) {
      for (int j = i + 1; j < entries.length; j++) {
        final a = entries[i], b = entries[j];
        if (a.minX <= b.maxX &&
            b.minX <= a.maxX &&
            a.minY <= b.maxY &&
            b.minY <= a.maxY)
          throw ArgumentError('overlap');
      }
    }
    return IntegratedDrain._(List.unmodifiable(entries));
  }
  IntegratedDrain._(this.mouths)
    : super(
        mouths.map((e) => e.minX).reduce(m.min),
        mouths.map((e) => e.maxX).reduce(m.max),
        mouths.map((e) => e.minY).reduce(m.min),
        mouths.map((e) => e.maxY).reduce(m.max),
        mouths.first.z,
      );
  @override
  double? crossing(V p, V v, double horizon) {
    double? first;
    for (final gate in mouths) {
      final t = gate.crossing(p, v, horizon);
      if (t != null && (first == null || t < first)) first = t;
    }
    return first;
  }
}

/// One continuous actual upper and lower scene. No position changes after serve.
class IntegratedInput extends MechanicControl {
  final int selected, start, end;
  IntegratedInput(this.selected, this.start, this.end)
    : super([
        PulseBinding(
          sensor: 'mesh:pop-switch',
          mechanism: 0,
          linear: true,
          duration: .03,
          cooldown: .2,
          force: 1800,
        ),
      ]) {
    if (selected < -1 || selected > 1 || start < 0 || end < start)
      throw ArgumentError('input');
  }
  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    super.beginTick(time, dt, hinges, linear);
    final tick = (time * 1000).round();
    for (int i = 0; i < hinges.length; i++)
      hinges[i].energized = i == selected && tick >= start && tick < end;
  }
}

class IntegratedLab {
  final double drive, travel;
  final upper = SlopedLab(), lower = DualLaneLab();
  IntegratedLab({this.drive = 600000, this.travel = .15}) {
    if (!drive.isFinite ||
        drive < 0 ||
        drive > 5000000 ||
        !travel.isFinite ||
        travel <= 0 ||
        travel > .5)
      throw ArgumentError('mechanic');
  }
  V shift(V p) => p + const V(150, 0, 0);
  TimelineMechanismTable raw({
    double? laneY,
    int selected = -1,
    int start = 0,
    int end = 0,
  }) {
    final t = upper.raw(const []);
    final faces = <Triangle>[];
    for (final f in t.scene.surfaces) {
      if (f.partId == 'low' ||
          f.partId.startsWith('lower-') ||
          f.partId.startsWith('end-') ||
          f.partId.startsWith('funnel-') ||
          f.partId.startsWith('drain-guide-'))
        continue;
      faces.add(f);
    }
    for (final f in lower.scene.surfaces) {
      faces.add(
        Triangle(
          'lower:${f.id}',
          shift(f.a),
          shift(f.b),
          shift(f.c),
          f.rebound,
          partId: 'lower:${f.partId}',
          friction: f.friction,
        ),
      );
    }
    final hs = [
      for (final h in lower.hinges)
        Flipper(
          pivot: shift(h.pivot),
          length: h.length,
          radius: h.radius,
          inertia: h.inertia,
          restAngle: h.restAngle,
          maxAngle: h.restAngle + travel,
          direction: h.direction,
          spring: h.spring,
          damping: h.damping,
          drive: drive,
          rebound: h.rebound,
          friction: h.friction,
        ),
    ];
    final drain = IntegratedDrain(
      lower.drain.mouths
          .map(
            (g) => DrainGate(g.minX + 150, g.maxX + 150, g.minY, g.maxY, g.z),
          )
          .toList(),
    );
    final b = laneY == null
        ? t.ball
        : Ball(
            shift(lower.p(20, laneY, lower.ballHeight + .01)),
            V(160, 0, -lower.slope * 160),
          );
    return TimelineMechanismTable(
      Scene(10, faces),
      b,
      IntegratedInput(selected, start, end),
      rails: t.rails,
      hinges: hs,
      drain: drain,
    );
  }

  List<RouteContract> get routes {
    final r = upper.routes.first;
    return [
      RouteContract(
        r.id,
        r.centers,
        [
          for (final p in r.supportParts)
            p.map((v) => v == 'low' ? 'lower:main' : v).toSet(),
        ],
        ramp: r.ramp,
        maxGrade: r.maxGrade,
        maxTurn: r.maxTurn,
      ),
      for (final q in lower.routes)
        RouteContract('lower:${q.id}', q.centers.map(shift).toList(), [
          for (final p in q.supportParts) p.map((v) => 'lower:$v').toSet(),
        ]),
    ];
  }

  MovingGeometryReport gate() => validateMovingTimelineGeometry(raw(), routes);
}
