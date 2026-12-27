import 'dart:math' as m;

import 'spatial.dart';
import 'timeline_r58.dart';
import 'timeline_mechanisms.dart';
import 'ordered_shots_r37.dart';
import 'mechanic_control.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'unified_mechanisms.dart';

/// All original playfield triangles stay in the same Scene as this geometry.
/// Top is below the lowest original wall and > one ball radius below drain.
class LiftCatcher {
  final bool openFloor;
  final double halfWidth, top, rim, bottom;
  LiftCatcher({
    this.openFloor = false,
    this.halfWidth = 170,
    this.top = -65,
    this.rim = -100,
    this.bottom = -165,
  });
  static const cx = 450.0, half = 4.5;
  final double cupHalf = 3.7;
  List<Triangle> get faces {
    final fs = <Triangle>[];
    void quad(String name, V a, V b, V c, V d) {
      fs.add(Triangle('$name:a', a, b, c, 0, friction: .35, partId: name));
      fs.add(Triangle('$name:b', a, c, d, 0, friction: .35, partId: name));
    }

    final outer = [
      V(cx - halfWidth, -halfWidth, rim),
      V(cx + halfWidth, -halfWidth, rim),
      V(cx + halfWidth, halfWidth, rim),
      V(cx - halfWidth, halfWidth, rim),
    ];
    final inner = [
      V(cx - half, -half, bottom),
      V(cx + half, -half, bottom),
      V(cx + half, half, bottom),
      V(cx - half, half, bottom),
    ];
    for (var i = 0; i < 4; i++) {
      final j = (i + 1) % 4;
      if (!openFloor)
        quad('catch:funnel:$i', outer[i], outer[j], inner[j], inner[i]);
      quad(
        'catch:wall:$i',
        outer[i],
        outer[j],
        V(outer[j].x, outer[j].y, top),
        V(outer[i].x, outer[i].y, top),
      );
    }
    // Deliberate aperture: 9mm square, less than the ball diameter.
    // No plate in the opening; four edges support the sphere.
    return fs;
  }

  TimelineMechanismTableR58 join(TimelineMechanismTable t) {
    if (t.tick != 0 ||
        t.drained ||
        t.failed ||
        t.scene.radius != 10 ||
        t.drain == null)
      throw StateError('fresh original lab required');
    final old = t.scene.surfaces, added = faces;
    final z0 = old.expand((s) => [s.a.z, s.b.z, s.c.z]).reduce(m.min);
    final z1 = added.expand((s) => [s.a.z, s.b.z, s.c.z]).reduce(m.max);
    if (z1 >= z0 ||
        z1 >= t.drain!.z - t.scene.radius ||
        halfWidth <= 0 ||
        top <= rim ||
        rim <= bottom)
      throw StateError('underdeck static clearance');
    if (cupHalf >= half || 2 * half >= 2 * t.scene.radius)
      throw StateError('cup cannot pass aperture or aperture loses ball');
    final rail = buildLift();
    final control = LiftControl(t.control, rail.drive);
    return TimelineMechanismTableR58(
      Scene(t.scene.radius, [...old, ...added]),
      t.ball,
      control,
      rails: [...t.rails, rail],
      hinges: t.hinges,
      plungers: t.plungers,
      gravity: t.gravity,
      drain: t.drain,
    );
  }

  CoupledMeshRail buildLift() {
    final fs = <Triangle>[];
    void quad(String name, V a, V b, V c, V d) {
      fs.add(Triangle('$name:a', a, b, c, 0, friction: .25, partId: name));
      fs.add(Triangle('$name:b', a, c, d, 0, friction: .25, partId: name));
    }

    final outer = [
      V(-cupHalf, -cupHalf, 0),
      V(cupHalf, -cupHalf, 0),
      V(cupHalf, cupHalf, 0),
      V(-cupHalf, cupHalf, 0),
    ];
    const inner = [
      V(-.5, -.5, -2),
      V(.5, -.5, -2),
      V(.5, .5, -2),
      V(-.5, .5, -2),
    ];
    for (var i = 0; i < 4; i++) {
      final j = (i + 1) % 4;
      quad('lift:cup:$i', outer[i], outer[j], inner[j], inner[i]);
    }
    quad('lift:base', inner[0], inner[1], inner[2], inner[3]);
    return CoupledMeshRail(
      Scene(10, fs),
      PinballPlunger(
        origin: V(cx, 0, -175),
        axis: const V(0, 0, 1),
        mass: .25,
        radius: 1,
        min: 0,
        max: 80,
        equilibrium: 0,
        spring: 0,
        damping: 60,
        restitution: 0,
        q: 0,
      ),
    );
  }
}

/// Virtual linear cup motor; only actuator force, no ball state access.
class LiftControl extends MechanicControl {
  final MechanicControl original;
  final PinballPlunger lifter;
  bool _armed = false;
  int liftCount = 0;
  LiftControl(this.original, this.lifter) : super([]);
  void arm() {
    if (_armed) throw StateError('duplicate lift request');
    _armed = true;
    liftCount++;
  }

  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    // Keep the original control's array and index contract exact.
    if (!identical(linear.last, lifter))
      throw StateError('wrong lift actuator');
    original.beginTick(time, dt, hinges, linear.sublist(0, linear.length - 1));
    if (_armed) {
      final force = lifter.q > 79.5 ? 1000.0 : 2400.0;
      lifter.speed += force / lifter.mass * dt;
      lifter.clampStop();
    }
  }

  @override
  void observe(String sensor, double time) => original.observe(sensor, time);
}

/// Committed physical samples only. A single real drain retires the ledger;
/// subsequent physical collection steps never call the ledger again.
class LiftObserver {
  final TimelineMechanismTableR58 table;
  final OrderedShotLedger ledger;
  final LiftCatcher catcher;
  final V minimum, maximum;
  final Ball ball;
  final List<Triangle> bank, catchFaces;
  int drainEvents = 0, stable = 0;
  int? firstImpact, firstSeat;
  bool collected = false, escaped = false;
  V? stableAnchor;
  final stableParts = <String>{};
  double maxDrift = 0, maxSpeed = 0, maxSpin = 0;
  LiftObserver(
    this.table,
    this.ledger,
    this.catcher,
    this.minimum,
    this.maximum,
  ) : ball = table.ball,
      bank = table.scene.surfaces
          .where((s) => s.partId == 'upper-bank')
          .toList(),
      catchFaces = table.scene.surfaces
          .where((s) => s.partId.startsWith('catch:'))
          .toList() {
    if (table.tick != 0 ||
        table.failed ||
        table.drained ||
        bank.isEmpty ||
        catchFaces.isEmpty)
      throw StateError('fresh integrated lab required');
    ledger.serve('same', ball.p);
  }
  int? collectedTick, firstLiftContact, aboveRimTick, outputTick;
  int liftStable = 0;
  bool output = false;
  V? liftAnchor;
  double liftDrift = 0, maxCupGap = 0, liftMaxSpeed = 0, liftMaxSpin = 0;
  final liftParts = <String>{};
  LiftControl get motor => table.control as LiftControl;
  CoupledMeshRail get rail => table.rails.last;
  int get liftActivations => motor.liftCount;
  void requestLift() {
    if (!collected || escaped || output || collectedTick == null)
      throw StateError('uncollected ball cannot lift');
    motor.arm();
  }

  void outputStep() {
    if (!collected || escaped || output || table.failed)
      throw StateError('not in lift phase');
    final oldScore = ledger.score;
    table.step(.001);
    if (!identical(ball, table.ball) ||
        table.failed ||
        ledger.score != oldScore ||
        ledger.drained != 1 ||
        ledger.active != 0 ||
        table.lastFrame.any((e) => e.id == 'drain') ||
        (table.time - table.tick * .001).abs() > 1e-8)
      throw StateError('post-drain discontinuity');
    if (table.lastFrame.any(
      (e) => e.id.startsWith('rail:${table.rails.length - 1}:lift:'),
    ))
      firstLiftContact ??= table.tick;
    final p = ball.p;
    if (p.x < 280 ||
        p.x > 620 ||
        p.y.abs() > 170 ||
        p.z < catcher.bottom - 35 ||
        p.z > 0) {
      escaped = true;
      return;
    }
    final local = p - rail.offset;
    final gap = rail.shape.surfaces
        .map((f) => (local - f.closest(local)).length - 10)
        .reduce(m.min);
    final parts = table.lastFrame
        .where((e) => e.id.startsWith('rail:${table.rails.length - 1}:lift:'))
        .map((e) => e.id)
        .toSet();
    if (p.z - 10 > catcher.rim && firstLiftContact != null)
      aboveRimTick ??= table.tick;
    final inOutput =
        rail.drive.q > 79.0 &&
        p.z - 10 > catcher.rim &&
        (p.x - LiftCatcher.cx).abs() < 1 &&
        p.y.abs() < 1 &&
        parts.isNotEmpty &&
        gap >= -1e-5 &&
        gap < .02 &&
        ball.v.length < 10 &&
        ball.omega.length < 1;
    if (inOutput) {
      if (liftAnchor == null || (p - liftAnchor!).length > .25) {
        liftStable = 0;
        liftAnchor = p;
        liftDrift = maxCupGap = liftMaxSpeed = liftMaxSpin = 0;
        liftParts.clear();
      }
      liftParts.addAll(parts);
      maxCupGap = m.max(maxCupGap, gap);
      liftMaxSpeed = m.max(liftMaxSpeed, ball.v.length);
      liftMaxSpin = m.max(liftMaxSpin, ball.omega.length);
      liftDrift = m.max(liftDrift, (p - liftAnchor!).length);
      liftStable++;
      if (liftStable >= 250 && liftParts.length >= 2) {
        output = true;
        outputTick = table.tick;
      }
    } else {
      liftStable = 0;
      liftAnchor = null;
      liftDrift = maxCupGap = liftMaxSpeed = liftMaxSpin = 0;
      liftParts.clear();
    }
  }

  void step() {
    if (collected || escaped || table.failed)
      throw StateError('physical terminal');
    final wasDrained = table.drained;
    final oldScore = ledger.score;
    table.step(.001);
    if (!identical(ball, table.ball) ||
        !ball.p.finite ||
        !ball.v.finite ||
        !ball.omega.finite ||
        table.maxImpactEnergyGain >= 1e-7 ||
        (table.time - table.tick * .001).abs() > 1e-8)
      throw StateError('invalid physical continuity');
    final events = table.lastFrame;
    for (var i = 0; i < events.length; i++) {
      if (events[i].tick != table.tick ||
          events[i].ordinal != i ||
          (i > 0 && events[i].time < events[i - 1].time))
        throw StateError('invalid event frame');
    }
    final de = events.where((e) => e.id == 'drain').toList();
    if (de.length != (table.drained && !wasDrained ? 1 : 0))
      throw StateError('invalid drain evidence');
    drainEvents += de.length;
    final p = ball.p;
    if (!wasDrained) {
      final pos = de.isEmpty ? p : de.single.position;
      if (de.isEmpty &&
          (p.x < minimum.x ||
              p.x > maximum.x ||
              p.y < minimum.y ||
              p.y > maximum.y ||
              p.z < minimum.z ||
              p.z > maximum.z))
        throw StateError('outside playfield');
      ledger.accept(
        ShotSample(
          'same',
          table.tick,
          pos,
          bankImpact: events.any(
            (e) =>
                e.id == 'mesh:upper-bank' &&
                (de.isEmpty || e.ordinal < de.single.ordinal),
          ),
          bankClear: bank.every(
            (f) => (pos - f.closest(pos)).length > table.scene.radius + .25,
          ),
          drain: de.isNotEmpty,
        ),
      );
    }
    if (!table.drained) return;
    if (ledger.drained != 1 ||
        ledger.active != 0 ||
        drainEvents != 1 ||
        (wasDrained && ledger.score != oldScore))
      throw StateError('inventory discontinuity');
    if (p.x < LiftCatcher.cx - catcher.halfWidth - 10 ||
        p.x > LiftCatcher.cx + catcher.halfWidth + 10 ||
        p.y.abs() > catcher.halfWidth + 10 ||
        p.z < catcher.bottom - 35 ||
        p.z > 0) {
      escaped = true;
      return;
    }
    final ids = events
        .where((e) => e.id.startsWith('mesh:catch:'))
        .map((e) => e.id)
        .toSet();
    if (ids.isNotEmpty) firstImpact ??= table.tick;
    if (ids.any((id) => id.startsWith('mesh:catch:funnel:')) &&
        (p.x - LiftCatcher.cx).abs() < 2 &&
        p.y.abs() < 2)
      firstSeat ??= table.tick;
    final support = catchFaces
        .where(
          (f) =>
              f.partId.startsWith('catch:funnel:') &&
              ((p - f.closest(p)).length - table.scene.radius).abs() < .001,
        )
        .map((f) => f.partId)
        .toSet();
    final inSeat =
        (p.x - LiftCatcher.cx).abs() < 2 &&
        p.y.abs() < 2 &&
        p.z > catcher.bottom + 7 &&
        p.z < catcher.bottom + 12;
    if (support.isNotEmpty &&
        inSeat &&
        ball.v.length < 10 &&
        ball.omega.length < 1) {
      if (stableAnchor == null || (p - stableAnchor!).length > .25) {
        stable = 0;
        stableAnchor = p;
        stableParts.clear();
        maxDrift = maxSpeed = maxSpin = 0;
      }
      stableParts.addAll(support);
      maxDrift = m.max(maxDrift, (p - stableAnchor!).length);
      maxSpeed = m.max(maxSpeed, ball.v.length);
      maxSpin = m.max(maxSpin, ball.omega.length);
      stable++;
      if (stable >= 250 && stableParts.length >= 2) {
        collected = true;
        collectedTick = table.tick;
      }
    } else {
      stable = 0;
      stableAnchor = null;
      stableParts.clear();
      maxDrift = maxSpeed = maxSpin = 0;
    }
  }
}
