import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';
import 'mechanic_control.dart';
import 'plunger.dart';
import 'timeline_mechanisms.dart';
import 'rule_events.dart';
import 'table_geometry_gate.dart';
import 'moving_geometry_gate.dart';

/// Union of disjoint bounded apertures. Never scores the gaps between them.
class DrainMouths extends DrainGate {
  final List<DrainGate> mouths;
  DrainMouths(List<DrainGate> entries)
    : mouths = List.unmodifiable(entries),
      super(0, 400, -140, 140, entries.first.z) {
    if (entries.length != 3 || entries.any((e) => e.z != z))
      throw ArgumentError('mouths');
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
  }
  @override
  double? crossing(V p, V v, double horizon) {
    double? earliest;
    for (final gate in mouths) {
      final t = gate.crossing(p, v, horizon);
      if (t != null && (earliest == null || t < earliest)) earliest = t;
    }
    return earliest;
  }
}

/// Virtual independent commands: two flippers, no ball access.
class DualInput extends MechanicControl {
  final int selected, start, end;
  DualInput(this.selected, this.start, this.end) : super(const []) {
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
    for (int i = 0; i < hinges.length; i++) {
      hinges[i].energized = i == selected && tick >= start && tick < end;
    }
  }
}

class DualLaneLab {
  final double width;
  DualLaneLab({this.width = 50}) {
    if (!width.isFinite || width < 21 || width > 70)
      throw ArgumentError('width');
  }
  double get slope => m.tan(4 * m.pi / 180);
  double floor(double x) => -slope * x.clamp(0.0, 280.0);
  double get ballHeight => 10 * m.sqrt(1 + slope * slope);
  V p(double x, double y, double h) => V(x, y, floor(x) + h);
  Scene get scene {
    final f = <Triangle>[];
    void quad(String id, V a, V b, V c, V d, {double e = .25, double mu = 0}) {
      f.addAll([
        Triangle('$id-a', a, b, c, e, partId: id, friction: mu),
        Triangle('$id-b', a, c, d, e, partId: id, friction: mu),
      ]);
    }

    void deck(String id, double x0, double x1, double y0, double y1) => quad(
      id,
      p(x0, y0, 0),
      p(x1, y0, 0),
      p(x1, y1, 0),
      p(x0, y1, 0),
      e: 0,
      mu: .02,
    );
    void wall(
      String id,
      double x0,
      double y0,
      double x1,
      double y1, {
      double bottom = 0,
      double top = 35,
    }) => quad(
      id,
      p(x0, y0, bottom),
      p(x1, y1, bottom),
      p(x1, y1, top),
      p(x0, y0, top),
    );
    deck('main', 0, 280, -85, 85);
    for (final s in [-1, 1]) {
      final k = s < 0 ? 'left' : 'right';
      deck('$k-outlane', 0, 240, s * 85.0, s * (85 + width));
      wall('$k-inlane-guide', 0, s * 35.0, 145, s * 35.0);
      wall('$k-divider', 0, s * 85.0, 240, s * 85.0);
      wall('$k-wall', 0, s * (85 + width), 240, s * (85 + width));
      wall('$k-out-chute-inner', 240, s * 85.0, 350, s * 85.0, bottom: -35);
      wall(
        '$k-out-chute-outer',
        240,
        s * (85 + width),
        350,
        s * (85 + width),
        bottom: -35,
      );
      wall('$k-funnel', 230, s * 85.0, 280, s * 30.0);
      wall('$k-center-chute', 280, s * 30.0, 370, s * 30.0, bottom: -35);
    }
    return Scene(10, f);
  }

  List<Flipper> get hinges => [
    for (final s in [-1, 1])
      Flipper(
        pivot: p(190, s * 75.0, 11),
        length: 55,
        radius: 7,
        inertia: 800,
        restAngle: m.pi / 2,
        maxAngle: m.pi / 2 + .15,
        direction: -s.toDouble(),
        spring: 10000,
        damping: 1000,
        drive: 600000,
        friction: .15,
        rebound: .3,
      ),
  ];
  DrainMouths get drain {
    final z = floor(280) - 20;
    return DrainMouths([
      DrainGate(240, 350, -85 - width + 10, -95, z),
      DrainGate(280, 370, -20, 20, z),
      DrainGate(240, 350, 95, 85 + width - 10, z),
    ]);
  }

  List<RouteContract> get routes => [
    RouteContract(
      'center',
      [p(20, 0, ballHeight), p(270, 0, ballHeight)],
      [
        {'main'},
      ],
    ),
    for (final s in [-1, 1]) ...[
      RouteContract(
        'inlane:$s',
        [p(20, s * 60.0, ballHeight), p(155, s * 60.0, ballHeight)],
        [
          {'main'},
        ],
      ),
      RouteContract(
        'outlane:$s',
        [
          p(20, s * (85 + width / 2), ballHeight),
          p(225, s * (85 + width / 2), ballHeight),
        ],
        [
          {s < 0 ? 'left-outlane' : 'right-outlane'},
        ],
      ),
    ],
  ];
  TimelineMechanismTable raw(
    double laneY, {
    int selected = -1,
    int start = 0,
    int end = 0,
    double speed = 160,
  }) {
    return TimelineMechanismTable(
      scene,
      Ball(p(20, laneY, ballHeight + .01), V(speed, 0, -slope * speed)),
      DualInput(selected, start, end),
      hinges: hinges,
      drain: drain,
    );
  }

  MovingGeometryReport gate() => validateMovingTimelineGeometry(raw(0), routes);
}
