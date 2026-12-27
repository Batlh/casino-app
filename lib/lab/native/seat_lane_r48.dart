import 'dart:math' as m;

import 'spatial.dart';
import 'player_pull_r47.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'mechanic_control.dart';
import 'timeline_mechanisms.dart';
import 'table_geometry_gate.dart';

/// Isolated virtual pinball seating/return test channel, not an integrated table.
class SeatLane {
  final double grade;
  final double halfWidth, slot;
  SeatLane({this.grade = 1, this.halfWidth = 15, this.slot = 5}) {
    if (!grade.isFinite ||
        grade < 0 ||
        grade > 4 ||
        halfWidth < 12 ||
        halfWidth > 40 ||
        slot < 3 ||
        slot >= 9)
      throw ArgumentError('lane');
  }
  double get angle => grade * m.pi / 180;
  V world(V p) => V(
    m.cos(angle) * p.x - m.sin(angle) * p.z,
    p.y,
    m.sin(angle) * p.x + m.cos(angle) * p.z,
  );
  V local(V p) => V(
    m.cos(angle) * p.x + m.sin(angle) * p.z,
    p.y,
    -m.sin(angle) * p.x + m.cos(angle) * p.z,
  );
  V get axis => world(const V(1, 0, 0));
  List<Triangle> get faces {
    final fs = <Triangle>[];
    void quad(String id, V a, V b, V c, V d, double rebound, double friction) {
      fs.addAll([
        Triangle(
          '$id-a',
          world(a),
          world(b),
          world(c),
          rebound,
          friction: friction,
          partId: id,
        ),
        Triangle(
          '$id-b',
          world(a),
          world(c),
          world(d),
          rebound,
          friction: friction,
          partId: id,
        ),
      ]);
    }

    final w = halfWidth;
    quad(
      'seat-floor',
      V(-10, -w, 0),
      V(100, -w, 0),
      V(100, w, 0),
      V(-10, w, 0),
      0,
      .3,
    );
    for (final s in [-1.0, 1.0]) {
      final y = s * w;
      quad(
        'lane-wall:$s',
        V(-10, y, 0),
        V(100, y, 0),
        V(100, y, 25),
        V(-10, y, 25),
        .2,
        .1,
      );
      quad(
        'seat-lip:$s',
        V(0, s * slot, 0),
        V(0, y, 0),
        V(0, y, 25),
        V(0, s * slot, 25),
        .1,
        .1,
      );
    }
    return fs;
  }

  List<RouteContract> get routes => [
    RouteContract(
      'clear-downstream-channel',
      [world(const V(25, 0, 10)), world(const V(80, 0, 10))],
      [
        {'seat-floor'},
      ],
    ),
  ];
  TimelineMechanismTable raw({
    int release = 2000,
    double strength = 2500,
    double spawnX = 11.1,
    double spawnY = 0,
  }) {
    final p = PlayerPlunger(
      PinballPlunger(
        origin: world(const V(-5, 0, 10)),
        axis: axis,
        mass: .08,
        radius: 2,
        min: 0,
        max: 4,
        equilibrium: 4,
        spring: 500,
        damping: .03,
        restitution: .5,
        q: 4,
      ),
    );
    return TimelineMechanismTable(
      Scene(10, faces),
      Ball(world(V(spawnX, spawnY, 10)), const V(0, 0, 0)),
      SeatInput(release, strength),
      plungers: [p],
    );
  }
}

class SeatInput extends MechanicControl {
  final int release;
  final double strength;
  SeatInput(this.release, this.strength) : super([]) {
    if (release < 0 || !strength.isFinite || strength < 0)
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
    (linear.single as PlayerPlunger).pullForce = (time * 1000).round() < release
        ? strength
        : 0;
  }
}
