import 'dart:math' as m;

import 'spatial.dart';
import 'return_r63.dart';
import 'timeline_r62.dart';
import 'mechanic_control.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'unified_mechanisms.dart';

/// Separate, explicitly commissioned virtual underdeck unloading fixture.
/// Retains live R63 ball and remaining moving-body objects; the receiver is
/// latched at its measured parked pose and its geometry joins a stationary
/// continuation. Two local enclosure changes
/// are required, so this is deliberately not an integrated R63-prefix scene.
class UnloadLayout {
  final bool blockedPortal;
  UnloadLayout({this.blockedPortal = false});
  static const double gateX = 600.5, portalX = 620, half = 14, slot = 1;
  static void quad(
    List<Triangle> f,
    String name,
    V a,
    V b,
    V c,
    V d, {
    double mu = .25,
  }) {
    f.add(Triangle('$name:a', a, b, c, 0, friction: mu, partId: name));
    f.add(Triangle('$name:b', a, c, d, 0, friction: mu, partId: name));
  }

  List<Triangle> guide({double startX = 600.0}) {
    final fs = <Triangle>[];
    // Floor joins R63 receiver at x600, while sides leave a 1mm gate slot.
    final knots = [
      (startX, -95.0),
      (621.0, -97.0),
      (655.0, -105.0),
      (675.0, -99.0),
      (690.0, -94.0),
    ];
    for (var i = 0; i < knots.length - 1; i++) {
      final (x, z) = knots[i];
      final (xx, zz) = knots[i + 1];
      for (final sign in [-1.0, 1.0]) {
        final y = half * sign;
        quad(
          fs,
          'unload:floor:$i:$sign',
          V(x, 0, z),
          V(xx, 0, zz),
          V(xx, y, zz),
          V(x, y, z),
        );
        final sideX = i == 0 ? x + slot : x;
        final sideZ = z + (zz - z) * (sideX - x) / (xx - x);
        quad(
          fs,
          'unload:side:$i:$sign',
          V(sideX, y, sideZ),
          V(xx, y, zz),
          V(xx, y, -73),
          V(sideX, y, -73),
        );
      }
    }
    quad(
      fs,
      'unload:end',
      const V(690, -14, -94),
      const V(690, 14, -94),
      const V(690, 14, -73),
      const V(690, -14, -73),
    );
    return fs;
  }

  List<Triangle> portal(List<Triangle> old) {
    final wall = old.where((f) => f.partId == 'catch:wall:1').toList();
    if (wall.length != 2 ||
        wall.any((f) => [f.a, f.b, f.c].any((v) => v.x != portalX)))
      throw StateError('unexpected catcher wall');
    if (blockedPortal) return old;
    final fs = old.where((f) => f.partId != 'catch:wall:1').toList();
    for (final (lo, hi) in [(-170.0, -18.0), (18.0, 170.0)]) {
      quad(
        fs,
        'unload:portal:$lo',
        V(portalX, lo, -100),
        V(portalX, hi, -100),
        V(portalX, hi, -65),
        V(portalX, lo, -65),
        mu: .35,
      );
    }
    return fs;
  }

  CoupledMeshRail gate() {
    final f = <Triangle>[];
    quad(
      f,
      'unload:gate',
      const V(0, -14, -91.8),
      const V(0, 14, -91.8),
      const V(0, 14, -74),
      const V(0, -14, -74),
    );
    return CoupledMeshRail(
      Scene(10, f),
      PinballPlunger(
        origin: const V(gateX, 0, 0),
        axis: const V(0, 1, 0),
        mass: .5,
        radius: 1,
        min: 0,
        max: 36,
        equilibrium: 0,
        spring: 0,
        damping: 50,
        restitution: 0,
        q: 0,
      ),
    );
  }

  CoupledMeshRail push() {
    final f = <Triangle>[];
    quad(
      f,
      'unload:push',
      const V(0, -9, -91.8),
      const V(0, 9, -91.8),
      const V(0, 9, -78),
      const V(0, -9, -78),
      mu: 0,
    );
    return CoupledMeshRail(
      Scene(10, f),
      PinballPlunger(
        origin: const V(565, 0, 0),
        axis: const V(1, 0, 0),
        mass: .5,
        radius: 1,
        min: 0,
        max: 21,
        equilibrium: 0,
        spring: 0,
        damping: 50,
        restitution: 0,
        q: 0,
      ),
    );
  }
}

class UnloadControl extends MechanicControl {
  final ReturnControl old;
  final PinballPlunger gate, pusher;
  final double startTime;
  final bool keepGateClosed;
  int requests = 0, dwell = 0;
  UnloadControl(
    this.old,
    this.gate,
    this.pusher,
    this.startTime, {
    this.keepGateClosed = false,
  }) : super([]);
  void arm() {
    if (requests != 0) throw StateError('duplicate unload');
    requests++;
  }

  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hs,
    List<PinballPlunger> ls,
  ) {
    if (!identical(ls[ls.length - 2], gate) || !identical(ls.last, pusher))
      throw StateError('actuators');
    if (!identical(ls[ls.length - 4], old.lifter) ||
        !identical(ls[ls.length - 3], old.pusher))
      throw StateError('old actuator layout');
    // Parked receiver is mechanically latched in this separate fixture. The
    // other old mechanisms remain, with their old states and clock offset.
    old.original.beginTick(
      startTime + time,
      dt,
      hs,
      ls.sublist(0, ls.length - 4),
    );
    void force(PinballPlunger p, double f) {
      p.speed += f * dt / p.mass;
      p.clampStop();
    }

    force(old.lifter, -2400);
    force(old.pusher, -6000);
    if (requests == 1) {
      force(gate, keepGateClosed ? -1500 : 1500);
      if (gate.q >= 35.99 && gate.speed.abs() < 5)
        dwell++;
      else
        dwell = 0;
      // Mechanical interlock: no push unless gate physically clear.
      if (dwell >= 20) force(pusher, 12000);
    } else {
      force(gate, -1000);
      force(pusher, -1000);
    }
  }
}

class UnloadStage {
  static final claimed = Expando<bool>();
  final LiftObserverR63 source;
  final TimelineMechanismTableR62 table;
  final UnloadControl control;
  final Ball ball;
  final double startTime;
  final int startTick, score;
  final CoupledMeshRail receiver, gate, pusher;
  int? firstPush, firstGuide, clearGate, clearPortal;
  int stable = 0, guideTicks = 0;
  bool arrived = false, escaped = false;
  double maxX = 0, maxDrift = 0, maxSpeed = 0, maxSpin = 0, maxGap = 0;
  V? anchor;
  final parts = <String>{};
  UnloadStage._(
    this.source,
    this.table,
    this.control,
    this.ball,
    this.startTime,
    this.startTick,
    this.score,
    this.receiver,
    this.gate,
    this.pusher,
  );
  factory UnloadStage.begin(
    LiftObserverR63 s,
    UnloadLayout layout, {
    bool keepGateClosed = false,
  }) {
    final old = s.table, b = s.ball;
    if (claimed[s] == true ||
        !s.returned ||
        s.returnCompleteTick != old.tick ||
        s.returnFailed ||
        old.failed ||
        !old.drained ||
        s.ledger.active != 0 ||
        s.ledger.drained != 1 ||
        s.motor.returnStage != 2 ||
        s.receiver.drive.q >= .01 ||
        s.receiver.drive.speed.abs() >= 5 ||
        s.pusher.drive.q != 0 ||
        s.rail.drive.q != 0)
      throw StateError('actual qualified R63 state required');
    final p = b.p,
        v = b.v,
        w = b.omega,
        q = s.receiver.drive.q,
        rs = s.receiver.drive.speed;
    final end = s.receiver.shape.surfaces
        .where((f) => f.partId == 'receive:end')
        .toList();
    if (end.length != 2) throw StateError('unexpected receiver end');
    final recv = CoupledMeshRail(
      Scene(
        10,
        s.receiver.shape.surfaces
            .where((f) => f.partId != 'receive:end')
            .toList(),
      ),
      s.receiver.drive,
    );
    final g = layout.gate(), push = layout.push();
    final parked = recv.shape.surfaces
        .map(
          (f) => Triangle(
            f.id,
            f.a + recv.offset,
            f.b + recv.offset,
            f.c + recv.offset,
            f.rebound,
            friction: f.friction,
            partId: f.partId,
          ),
        )
        .toList();
    final fixtures = layout.guide(startX: 526 + recv.offset.x);
    final scene = Scene(10, [
      ...layout.portal(old.scene.surfaces),
      ...parked,
      ...fixtures,
    ]);
    final ctrl = UnloadControl(
      s.motor,
      g.drive,
      push.drive,
      old.time,
      keepGateClosed: keepGateClosed,
    );
    final rails = [
      for (final r in old.rails)
        if (!identical(r, s.receiver)) r,
      g,
      push,
    ];
    final t = TimelineMechanismTableR62(
      scene,
      b,
      ctrl,
      rails: rails,
      hinges: old.hinges,
      plungers: old.plungers,
      gravity: old.gravity,
    );
    if (!identical(b, t.ball) ||
        !identical(b.p, p) ||
        !identical(b.v, v) ||
        !identical(b.omega, w) ||
        recv.drive.q != q ||
        recv.drive.speed != rs)
      throw StateError('state changed');
    // Assert new static fixtures and gate/pusher do not initially overlap ball.
    if (fixtures.any((f) => (b.p - f.closest(b.p)).length < 10 - 1e-7))
      throw StateError('initial added fixture overlaps ball');
    claimed[s] = true;
    return UnloadStage._(
      s,
      t,
      ctrl,
      b,
      old.time,
      old.tick,
      s.ledger.score,
      recv,
      g,
      push,
    );
  }
  int get tick => startTick + table.tick;
  double get time => startTime + table.time;
  void request() {
    if (arrived || escaped) throw StateError('unload terminal');
    control.arm();
  }

  void step() {
    if (arrived || escaped || table.failed) throw StateError('unload terminal');
    table.step(.001);
    if (!identical(ball, source.ball) ||
        !identical(ball, table.ball) ||
        source.ledger.score != score ||
        source.ledger.drained != 1 ||
        source.ledger.active != 0 ||
        table.drained ||
        table.failed ||
        (table.time - table.tick * .001).abs() > 1e-8)
      throw StateError('unload continuity');
    final p = ball.p, ev = table.lastFrame;
    maxX = m.max(maxX, p.x);
    if (ev.any(
      (e) => e.id.startsWith('rail:${table.rails.length - 1}:unload:push'),
    ))
      firstPush ??= tick;
    final support = ev
        .where((e) => e.id.startsWith('mesh:unload:floor:'))
        .toList();
    if (support.isNotEmpty) {
      firstGuide ??= tick;
      guideTicks++;
    }
    if (p.x > UnloadLayout.gateX + 10) clearGate ??= tick;
    if (p.x > UnloadLayout.portalX + 10) clearPortal ??= tick;
    if (p.x < 550 || p.x > 690 || p.y.abs() > 14 || p.z < -125 || p.z > -65) {
      escaped = true;
      return;
    }
    final gap = table.scene.surfaces
        .where((f) => f.partId.startsWith('unload:floor:'))
        .map((f) => (p - f.closest(p)).length - 10)
        .reduce(m.min);
    if (clearPortal != null &&
        p.x > 638 &&
        p.x < 673 &&
        p.y.abs() < 4 &&
        support.isNotEmpty &&
        gap >= -1e-5 &&
        gap < .02 &&
        ball.v.length < 10 &&
        ball.omega.length < 1) {
      if (anchor == null || (p - anchor!).length > .25) {
        stable = 0;
        anchor = p;
        parts.clear();
        maxDrift = maxSpeed = maxSpin = maxGap = 0;
      }
      stable++;
      parts.addAll(support.map((e) => e.id));
      maxDrift = m.max(maxDrift, (p - anchor!).length);
      maxSpeed = m.max(maxSpeed, ball.v.length);
      maxSpin = m.max(maxSpin, ball.omega.length);
      maxGap = m.max(maxGap, gap);
      if (stable >= 250 && parts.length >= 2) arrived = true;
    } else {
      stable = 0;
      anchor = null;
      parts.clear();
      maxDrift = maxSpeed = maxSpin = maxGap = 0;
    }
  }
}
