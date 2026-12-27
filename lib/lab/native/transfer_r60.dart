import 'dart:math' as m;

import 'collection_r59.dart';
import 'spatial.dart';
import 'timeline_r58.dart';
import 'mechanic_control.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'unified_mechanisms.dart';

/// Candidate virtual underdeck receiving lane, not present in R59 while the
/// ball is being collected. This is a separately qualified handoff stage.
class Receiver {
  final bool missingFloor;
  Receiver({this.missingFloor = false});
  List<Triangle> get faces {
    final fs = <Triangle>[];
    void quad(String name, V a, V b, V c, V d) {
      fs.add(Triangle('$name:a', a, b, c, 0, friction: .25, partId: name));
      fs.add(Triangle('$name:b', a, c, d, 0, friction: .25, partId: name));
    }

    final knots = [(461.0, -97.0), (510.0, -101.0), (526.0, -95.0)];
    for (var i = 0; i < knots.length - 1; i++) {
      final (x, z) = knots[i];
      final (xx, zz) = knots[i + 1];
      if (!missingFloor) {
        quad(
          'receive:floor:$i:+',
          V(x, 0, z),
          V(xx, 0, zz),
          V(xx, 14, zz + 3),
          V(x, 14, z + 3),
        );
        quad(
          'receive:floor:$i:-',
          V(x, 0, z),
          V(x, -14, z + 3),
          V(xx, -14, zz + 3),
          V(xx, 0, zz),
        );
      }
      for (final sign in [-1.0, 1.0]) {
        final y = 14 * sign;
        quad(
          'receive:side:$i:$sign',
          V(x, y, z + 3),
          V(xx, y, zz + 3),
          V(xx, y, -74),
          V(x, y, -74),
        );
      }
    }
    // Side guidance reaches back through the cup-to-lane gap, but is
    // clear of the cup and ball at the start of this separate phase.
    for (final y in [-14.0, 14.0]) {
      quad(
        'receive:entry:$y',
        V(442, y, -105),
        V(461, y, -105),
        V(461, y, -74),
        V(442, y, -74),
      );
    }
    quad(
      'receive:end',
      const V(526, -14, -95),
      const V(526, 14, -95),
      const V(526, 14, -74),
      const V(526, -14, -74),
    );
    return fs;
  }

  CoupledMeshRail buildPusher() {
    final fs = [
      Triangle(
        'pusher:a',
        const V(0, -10, -5),
        const V(0, 10, -5),
        const V(0, 10, 6),
        0,
        friction: 0,
        partId: 'receive:pusher',
      ),
      Triangle(
        'pusher:b',
        const V(0, -10, -5),
        const V(0, 10, 6),
        const V(0, -10, 6),
        0,
        friction: 0,
        partId: 'receive:pusher',
      ),
    ];
    return CoupledMeshRail(
      Scene(10, fs),
      PinballPlunger(
        origin: const V(425, 0, -86.2),
        axis: const V(1, 0, 0),
        mass: .10,
        radius: 1,
        min: 0,
        max: 32,
        equilibrium: 0,
        spring: 0,
        damping: 50,
        restitution: 0,
        q: 0,
      ),
    );
  }
}

class TransferControl extends MechanicControl {
  final PinballPlunger cup, pusher;
  int requests = 0;
  TransferControl(this.cup, this.pusher) : super([]);
  void arm() {
    if (requests != 0) throw StateError('duplicate transfer');
    requests++;
  }

  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    super.beginTick(time, dt, hinges, linear);
    for (final h in hinges) h.energized = false;
    // Keep the existing physical cup holding force, no ball access.
    cup.speed += (cup.q > 79.5 ? 1000.0 : 2400.0) / cup.mass * dt;
    cup.clampStop();
    if (requests == 1) {
      pusher.speed += 1600 / pusher.mass * dt;
      pusher.clampStop();
    }
  }
}

class TransferStage {
  static final _claimed = Expando<bool>();
  final LiftObserver source;
  final TimelineMechanismTableR58 table;
  final Receiver receiver;
  final TransferControl control;
  final Ball ball;
  final double startTime;
  final int startTick, score;
  int? firstPush, firstFloor, clearCup, arrivedTick;
  bool arrived = false, failed = false;
  int stable = 0;
  V? anchor;
  double drift = 0, maxGap = 0, maxSpeed = 0, maxSpin = 0;
  final supportParts = <String>{};
  TransferStage._(
    this.source,
    this.table,
    this.receiver,
    this.control,
    this.ball,
    this.startTime,
    this.startTick,
    this.score,
  );
  factory TransferStage.begin(LiftObserver s, Receiver receiver) {
    if (_claimed[s] == true ||
        !s.output ||
        !s.collected ||
        s.escaped ||
        s.table.failed ||
        !s.table.drained ||
        s.ledger.drained != 1 ||
        s.ledger.active != 0 ||
        s.outputTick != s.table.tick ||
        s.rail.drive.q <= 79)
      throw StateError('actual final lifted ball required');
    final old = s.table, b = old.ball, p = b.p, v = b.v, w = b.omega;
    final cup = s.rail.drive, q = cup.q, speed = cup.speed;
    final pusher = receiver.buildPusher(),
        ctrl = TransferControl(cup, pusher.drive);
    final added = receiver.faces;
    // New stage contains the exact prior stationary geometry and moving
    // bodies at their previous committed positions, plus receiving fixtures.
    final t = TimelineMechanismTableR58(
      Scene(old.scene.radius, [...old.scene.surfaces, ...added]),
      b,
      ctrl,
      rails: [...old.rails, pusher],
      hinges: old.hinges,
      plungers: old.plungers,
      gravity: old.gravity,
    );
    if (!identical(t.ball, b) ||
        !identical(b.p, p) ||
        !identical(b.v, v) ||
        !identical(b.omega, w) ||
        cup.q != q ||
        cup.speed != speed)
      throw StateError('handoff state mutated');
    _claimed[s] = true;
    return TransferStage._(
      s,
      t,
      receiver,
      ctrl,
      b,
      old.time,
      old.tick,
      s.ledger.score,
    );
  }
  double get time => startTime + table.time;
  int get tick => startTick + table.tick;
  void request() {
    if (arrived || failed) throw StateError('transfer terminal');
    control.arm();
  }

  void step() {
    if (arrived || failed) throw StateError('transfer stopped');
    table.step(.001);
    if (!identical(ball, source.ball) ||
        source.ledger.score != score ||
        source.ledger.active != 0 ||
        source.ledger.drained != 1 ||
        table.drained ||
        table.failed ||
        (table.time - table.tick * .001).abs() > 1e-8)
      throw StateError('continuity');
    final p = ball.p, events = table.lastFrame;
    final ps = 'rail:${table.rails.length - 1}:receive:pusher';
    if (events.any((e) => e.id == ps)) firstPush ??= tick;
    final floor = events
        .where((e) => e.id.startsWith('mesh:receive:floor:'))
        .toList();
    if (floor.isNotEmpty) firstFloor ??= tick;
    if (p.x > LiftCatcher.cx + source.catcher.cupHalf + 10) clearCup ??= tick;
    if (p.x < 400 || p.x > 535 || p.y.abs() > 30 || p.z < -120 || p.z > -60) {
      failed = true;
      return;
    }
    final surfaces = table.scene.surfaces.where(
      (f) => f.partId.startsWith('receive:floor:'),
    );
    final gaps = surfaces
        .map((f) => (p - f.closest(p)).length - table.scene.radius)
        .toList();
    final gap = gaps.isEmpty ? double.infinity : gaps.reduce(m.min);
    final inSeat =
        firstPush != null &&
        firstFloor != null &&
        clearCup != null &&
        p.x > 498 &&
        p.x < 516 &&
        p.y.abs() < 4 &&
        floor.isNotEmpty &&
        gap >= -1e-5 &&
        gap < .02 &&
        ball.v.length < 10 &&
        ball.omega.length < 1;
    if (inSeat) {
      if (anchor == null || (p - anchor!).length > .25) {
        stable = 0;
        anchor = p;
        supportParts.clear();
        drift = maxGap = maxSpeed = maxSpin = 0;
      }
      supportParts.addAll(floor.map((e) => e.id));
      stable++;
      drift = m.max(drift, (p - anchor!).length);
      maxGap = m.max(maxGap, gap);
      maxSpeed = m.max(maxSpeed, ball.v.length);
      maxSpin = m.max(maxSpin, ball.omega.length);
      if (stable >= 250 && supportParts.length >= 2) {
        arrived = true;
        arrivedTick = tick;
      }
    } else {
      stable = 0;
      anchor = null;
      supportParts.clear();
      drift = maxGap = maxSpeed = maxSpin = 0;
    }
  }
}
