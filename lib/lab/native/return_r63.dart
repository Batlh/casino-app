import 'dart:math' as m;

import 'collection_r59.dart';
import 'transfer_r60.dart';
import 'spatial.dart';
import 'timeline_r62.dart';
import 'timeline_mechanisms.dart';
import 'mechanic_control.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'unified_mechanisms.dart';
import 'ordered_shots_r37.dart';

/// Two additional physical rails are present from the original serve.
/// Receiver retracts +74mm and travels left; planar guide moves right
/// after the receiver reaches its real stop. No geometry is inserted mid-run.
class DeployLayoutR63 {
  final Receiver receiver;
  DeployLayoutR63({bool missingFloor = false})
    : receiver = Receiver(missingFloor: missingFloor);
  CoupledMeshRail receiverRail() => CoupledMeshRail(
    Scene(10, receiver.faces),
    PinballPlunger(
      origin: const V(74, 0, 0),
      axis: const V(-1, 0, 0),
      mass: .5,
      radius: 1,
      min: 0,
      max: 74,
      equilibrium: 0,
      spring: 0,
      damping: 50,
      restitution: 0,
      q: 0,
    ),
  );
  CoupledMeshRail pusherRail() => CoupledMeshRail(
    receiver.buildPusher().shape,
    PinballPlunger(
      origin: const V(310, 0, -86.2),
      axis: const V(1, 0, 0),
      mass: .10,
      radius: 1,
      min: 0,
      max: 147,
      equilibrium: 0,
      spring: 0,
      damping: 50,
      restitution: 0,
      q: 0,
    ),
  );
  TimelineMechanismTableR62 join(
    TimelineMechanismTable raw,
    LiftCatcher catcher,
  ) {
    final base = catcher.join(raw), c = base.control as LiftControl;
    final r = receiverRail(), p = pusherRail();
    return TimelineMechanismTableR62(
      base.scene,
      base.ball,
      ReturnControl(c.original, c.lifter, r.drive, p.drive),
      rails: [...base.rails, r, p],
      hinges: base.hinges,
      plungers: base.plungers,
      gravity: base.gravity,
      drain: base.drain,
    );
  }
}

class ReturnControl extends LiftControl {
  final PinballPlunger receiver, pusher;
  int deployRequests = 0, transferRequests = 0;
  ReturnControl(
    MechanicControl original,
    PinballPlunger cup,
    this.receiver,
    this.pusher,
  ) : super(original, cup);
  void deploy() {
    if (deployRequests != 0) throw StateError('duplicate receiver request');
    deployRequests++;
  }

  void transfer() {
    if (transferRequests != 0 || deployRequests != 1)
      throw StateError('invalid transfer request');
    transferRequests++;
  }

  int returnRequests = 0, returnStage = 0, returnStageDwell = 0;
  void requestReturn() {
    if (returnRequests != 0 || transferRequests != 1 || deployRequests != 1)
      throw StateError('invalid return request');
    returnRequests++;
  }

  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    if (!identical(linear[linear.length - 2], receiver) ||
        !identical(linear.last, pusher))
      throw StateError('wrong added actuator');
    if (returnRequests == 0) {
      super.beginTick(time, dt, hinges, linear.sublist(0, linear.length - 2));
    } else {
      // The prior input mechanism is still present and shares the clock.
      original.beginTick(
        time,
        dt,
        hinges,
        linear.sublist(0, linear.length - 3),
      );
      void force(PinballPlunger p, double f) {
        p.speed += f / p.mass * dt;
        p.clampStop();
      }

      force(pusher, -6000);
      if (returnStage == 0) {
        // Retract the empty lateral drive before moving the occupied receiver.
        force(receiver, 6000);
        force(lifter, lifter.q > 79.5 ? 1000 : 2400);
        if (pusher.q == 0 && pusher.speed == 0) {
          returnStageDwell++;
          if (returnStageDwell >= 20) {
            returnStage = 1;
            returnStageDwell = 0;
          }
        } else {
          returnStageDwell = 0;
        }
      } else {
        force(receiver, receiver.q > .5 ? -1000.0 : -300.0);
        force(lifter, -2400);
        if (receiver.q < .01 &&
            receiver.speed.abs() < 5 &&
            lifter.q == 0 &&
            lifter.speed == 0) {
          returnStageDwell++;
          if (returnStageDwell >= 20) returnStage = 2;
        } else {
          returnStageDwell = 0;
        }
      }
      return;
    }
    if (deployRequests == 1) {
      receiver.speed += 6000 / receiver.mass * dt;
      receiver.clampStop();
    }
    if (transferRequests == 1) {
      pusher.speed += (pusher.q < 105 ? 6000.0 : 1600.0) / pusher.mass * dt;
      pusher.clampStop();
    }
  }
}

class LiftObserverR63 {
  final TimelineMechanismTableR62 table;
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
  LiftObserverR63(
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
  int preReceiverContacts = 0, prePusherContacts = 0;
  int? collectedTick, firstLiftContact, aboveRimTick, outputTick;
  int liftStable = 0;
  bool output = false;
  V? liftAnchor;
  double liftDrift = 0, maxCupGap = 0, liftMaxSpeed = 0, liftMaxSpin = 0;
  final liftParts = <String>{};
  ReturnControl get motor => table.control as ReturnControl;
  CoupledMeshRail get rail => table.rails[table.rails.length - 3];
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
      (e) => e.id.startsWith('rail:${table.rails.length - 3}:lift:'),
    ))
      firstLiftContact ??= table.tick;
    preReceiverContacts += table.lastFrame
        .where(
          (e) => e.id.startsWith('rail:${table.rails.length - 2}:receive:'),
        )
        .length;
    prePusherContacts += table.lastFrame
        .where(
          (e) =>
              e.id.startsWith('rail:${table.rails.length - 1}:receive:pusher'),
        )
        .length;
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
        .where((e) => e.id.startsWith('rail:${table.rails.length - 3}:lift:'))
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
    preReceiverContacts += events
        .where(
          (e) => e.id.startsWith('rail:${table.rails.length - 2}:receive:'),
        )
        .length;
    prePusherContacts += events
        .where(
          (e) =>
              e.id.startsWith('rail:${table.rails.length - 1}:receive:pusher'),
        )
        .length;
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

  CoupledMeshRail get receiver => table.rails[table.rails.length - 2];
  CoupledMeshRail get pusher => table.rails.last;
  int? deployedTick, firstPush, firstFloor, clearCup, arrivedTick;
  int deployStable = 0, receiveStable = 0;
  bool arrived = false, transferFailed = false;
  V? receiveAnchor;
  double receiveDrift = 0, receiveGap = 0, receiveSpeed = 0, receiveSpin = 0;
  final receiveParts = <String>{};
  void requestDeploy() {
    if (!output || outputTick != table.tick || escaped || transferFailed)
      throw StateError('not qualified lift output');
    motor.deploy();
  }

  void requestTransfer() {
    if (!output ||
        deployedTick == null ||
        receiver.drive.q < 73.99 ||
        motor.deployRequests != 1 ||
        arrived ||
        transferFailed)
      throw StateError('receiver not deployed');
    motor.transfer();
  }

  void receiveStep() {
    if (!output || arrived || escaped || transferFailed || table.failed)
      throw StateError('not in receiver phase');
    final oldScore = ledger.score;
    table.step(.001);
    if (!identical(ball, table.ball) ||
        table.failed ||
        ledger.score != oldScore ||
        !table.drained ||
        ledger.drained != 1 ||
        ledger.active != 0 ||
        table.lastFrame.any((e) => e.id == 'drain') ||
        (table.time - table.tick * .001).abs() > 1e-8)
      throw StateError('continuous post-drain invariant');
    final pp = ball.p, events = table.lastFrame;
    final prefix = 'rail:${table.rails.length - 2}:receive:floor:';
    if (events.any(
      (e) => e.id == 'rail:${table.rails.length - 1}:receive:pusher',
    ))
      firstPush ??= table.tick;
    final contacts = events.where((e) => e.id.startsWith(prefix)).toList();
    if (contacts.isNotEmpty) firstFloor ??= table.tick;
    if (pp.x > LiftCatcher.cx + catcher.cupHalf + 10) clearCup ??= table.tick;
    if (pp.x < 280 ||
        pp.x > 620 ||
        pp.y.abs() > 40 ||
        pp.z < -120 ||
        pp.z > -60) {
      transferFailed = true;
      return;
    }
    // Confirm the real receiver DOF has reached its stop and is still
    // separated from the lifted ball, before any lateral request can run.
    if (motor.transferRequests == 0) {
      if (receiver.drive.q > 73.999 &&
          receiver.drive.speed.abs() < .01 &&
          (pp.x - 450).abs() < 1 &&
          pp.y.abs() < 1 &&
          pp.z - 10 > catcher.rim) {
        deployStable++;
        if (deployStable >= 20) deployedTick ??= table.tick;
      } else {
        deployStable = 0;
      }
      return;
    }
    final local = pp - receiver.offset;
    final surfaces = receiver.shape.surfaces.where(
      (f) => f.partId.startsWith('receive:floor:'),
    );
    final gaps = surfaces
        .map((f) => (local - f.closest(local)).length - table.scene.radius)
        .toList();
    final gap = gaps.isEmpty ? double.infinity : gaps.reduce(m.min);
    final inSeat =
        firstPush != null &&
        firstFloor != null &&
        clearCup != null &&
        receiver.drive.q > 73.9 &&
        local.x > 498 &&
        local.x < 516 &&
        local.y.abs() < 4 &&
        contacts.isNotEmpty &&
        gap >= -1e-5 &&
        gap < .02 &&
        ball.v.length < 10 &&
        ball.omega.length < 1;
    if (inSeat) {
      if (receiveAnchor == null || (pp - receiveAnchor!).length > .25) {
        receiveStable = 0;
        receiveAnchor = pp;
        receiveParts.clear();
        receiveDrift = receiveGap = receiveSpeed = receiveSpin = 0;
      }
      receiveParts.addAll(contacts.map((e) => e.id));
      receiveStable++;
      receiveDrift = m.max(receiveDrift, (pp - receiveAnchor!).length);
      receiveGap = m.max(receiveGap, gap);
      receiveSpeed = m.max(receiveSpeed, ball.v.length);
      receiveSpin = m.max(receiveSpin, ball.omega.length);
      if (receiveStable >= 250 && receiveParts.length >= 2) {
        arrived = true;
        arrivedTick = table.tick;
      }
    } else {
      receiveStable = 0;
      receiveAnchor = null;
      receiveParts.clear();
      receiveDrift = receiveGap = receiveSpeed = receiveSpin = 0;
    }
  }

  int? returnStart, returnCompleteTick, firstReceiverMove, firstCupLower;
  bool returned = false, returnFailed = false;
  int returnStable = 0, returnContactTicks = 0;
  V? returnAnchor;
  double returnDrift = 0,
      returnGap = 0,
      returnSpeed = 0,
      returnSpin = 0,
      maxLocalXError = 0;
  final returnParts = <String>{};
  void requestReturn() {
    if (!arrived || table.tick != arrivedTick || transferFailed || escaped)
      throw StateError('no actual received ball');
    motor.requestReturn();
    returnStart = table.tick;
  }

  void returnStep() {
    if (!arrived || returned || returnFailed || table.failed)
      throw StateError('return terminal');
    final before = ledger.score;
    table.step(.001);
    if (!identical(ball, table.ball) ||
        !table.drained ||
        ledger.drained != 1 ||
        ledger.active != 0 ||
        ledger.score != before ||
        table.lastFrame.any((e) => e.id == 'drain') ||
        (table.time - table.tick * .001).abs() > 1e-8)
      throw StateError('return continuity');
    final p = ball.p, local = p - receiver.offset;
    final events = table.lastFrame
        .where(
          (e) =>
              e.id.startsWith('rail:${table.rails.length - 2}:receive:floor:'),
        )
        .toList();
    if (events.isNotEmpty) returnContactTicks++;
    if (receiver.drive.q < 73.9 && motor.returnRequests == 1)
      firstReceiverMove ??= table.tick;
    if (rail.drive.q < 79 && motor.returnRequests == 1)
      firstCupLower ??= table.tick;
    maxLocalXError = m.max(maxLocalXError, (local.x - 508.61).abs());
    if (local.x < 480 ||
        local.x > 526 ||
        local.y.abs() > 14 ||
        p.z < -110 ||
        p.z > -65) {
      returnFailed = true;
      return;
    }
    final gaps = receiver.shape.surfaces
        .where((f) => f.partId.startsWith('receive:floor:'))
        .map((f) => (local - f.closest(local)).length - 10)
        .toList();
    final gap = gaps.isEmpty ? double.infinity : gaps.reduce(m.min);
    final atRest =
        motor.returnStage == 2 &&
        receiver.drive.q < .01 &&
        receiver.drive.speed.abs() < 5 &&
        pusher.drive.q == 0 &&
        rail.drive.q == 0 &&
        local.x > 498 &&
        local.x < 516 &&
        local.y.abs() < 4 &&
        events.isNotEmpty &&
        gap >= -1e-5 &&
        gap < .02 &&
        ball.v.length < 10 &&
        ball.omega.length < 1;
    if (atRest) {
      if (returnAnchor == null || (p - returnAnchor!).length > .25) {
        returnStable = 0;
        returnAnchor = p;
        returnParts.clear();
        returnDrift = returnGap = returnSpeed = returnSpin = 0;
      }
      returnParts.addAll(events.map((e) => e.id));
      returnStable++;
      returnDrift = m.max(returnDrift, (p - returnAnchor!).length);
      returnGap = m.max(returnGap, gap);
      returnSpeed = m.max(returnSpeed, ball.v.length);
      returnSpin = m.max(returnSpin, ball.omega.length);
      if (returnStable >= 250 && returnParts.length >= 2) {
        returned = true;
        returnCompleteTick = table.tick;
      }
    } else {
      returnStable = 0;
      returnAnchor = null;
      returnParts.clear();
      returnDrift = returnGap = returnSpeed = returnSpin = 0;
    }
  }
}
