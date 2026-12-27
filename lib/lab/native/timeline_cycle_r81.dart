import 'r197d_profile.dart';
import 'dart:math' as m;

import 'friction_receiver_r62.dart';
import 'friction_persistent_r73.dart';

import 'spatial.dart';
import 'r196_bounds.dart';
import 'hinge.dart';
import 'rollover_r81.dart';
import 'plunger.dart';
import 'mechanic_control.dart';
import 'friction_manifold.dart';
import 'generalized_manifold.dart';
import 'impact_restitution.dart';

import 'unified_mechanisms.dart';
import 'hinge_ccd_candidate_r38.dart';
import 'rule_events.dart';
import 'timeline_mechanisms.dart' show sweepTimelineMesh, solveR40;

class _Contact {
  final String id;
  final V normal;
  final double mu, rebound;
  final int? dof;
  final V? velocityJac;
  _Contact(
    this.id,
    this.normal,
    this.mu,
    this.rebound, {
    this.dof,
    this.velocityJac,
  });
}

/// R20: one ball, fixed mesh, arbitrarily shaped rails, sphere-head plungers
/// and finite-inertia hinge capsules on one event clock; R16 Coulomb law
/// sees all simultaneously touching bodies and mechanical stops.
class TimelineMechanismTableR81Rollover {
  final Scene scene;
  final _r196Bounds=<Scene,List<R196Bounds>>{};
  final Ball ball;
  final MechanicControl control;
  final V gravity;
  final List<CoupledMeshRail> rails;
  final List<Flipper> hinges;
  final List<PinballPlunger> plungers;
  late final List<PinballPlunger> linear;
  final List<String> contacts = [];
  int precisionFrames=0;
  double maxPersistentInward=0;
  int mixedContacts = 0, frictionImpacts = 0, maxContacts = 0;
  final receiverRetries = <int>[];
  final receiverRetryIterations = <int>[];
  int prunedIndependentStops = 0, prunedEvents = 0, maxRawConstraints = 0;
  int railMixedContacts = 0, railHingeContacts = 0, railFrictionImpacts = 0;
  double time = 0, maxImpactEnergyGain = 0;
  bool failed = false;
  bool drained = false;
  final _drainHistory=<PhysicsEvent>[];
  List<PhysicsEvent> get drainHistory=>List.unmodifiable(_drainHistory);
  // Only command metadata/committed observation, never ball or device state.
  final V originalSeat;
  int seatStreak=0, armedReturns=0;
  final _seatLipWitnesses=<String,int>{};
  Map<String,int> get seatLipWitnesses=>Map.unmodifiable(_seatLipWitnesses);
  final _requestWitnesses=<Map<String,int>>[];
  List<Map<String,int>> get requestWitnesses=>List.unmodifiable(_requestWitnesses.map((r)=>Map<String,int>.unmodifiable(r)));
  int? _requestEpoch, _requestTick;
  final _requests=<List<int>>[];
  final _physicalReserves=<PhysicsEvent>[];
  List<List<int>> get requests => List.unmodifiable(_requests.map((r)=>List<int>.unmodifiable(r)));
  List<PhysicsEvent> get physicalReserves=>List.unmodifiable(_physicalReserves);
  void requestNextServe(){
    if(failed||!drained||seatStreak<250||!_seatLipWitnesses.containsKey('mesh:shooter:seat-lip:-1.0')||!_seatLipWitnesses.containsKey('mesh:shooter:seat-lip:1.0')||_requestEpoch!=null||_drainHistory.length!=armedReturns+1||plungers.length!=1||plungers.single.q!=0||plungers.single.speed!=0)throw StateError('no qualified return-seat request');
    _requestEpoch=_drainHistory.length;_requestTick=tick;_requests.add([_requestEpoch!,tick]);_requestWitnesses.add(Map.of(_seatLipWitnesses));
  }
  void armNextDrain(){
    final contacts=lastFrame.where((e)=>e.id=='plunger:0').toList();
    if(failed||!drained||_requestEpoch!=_drainHistory.length||_drainHistory.length!=armedReturns+1||_requestTick==null||tick<=_requestTick!||contacts.isEmpty||lastFrame.any((e)=>e.id=='drain'))throw StateError('no genuine requested next serve contact');
    _physicalReserves.add(contacts.first);armedReturns++;_requestEpoch=null;_requestTick=null;
    drained=false;seatStreak=0;_seatLipWitnesses.clear();_drainP=null;_drainV=null;_drainW=null;_drainTime=null;_drainTick=null;
  }
  // Only the immutable first drain snapshot; not a second ball or clock.
  V? _drainP, _drainV, _drainW;
  double? _drainTime;
  int? _drainTick;
  V? get drainP => _drainP;
  V? get drainV => _drainV;
  V? get drainW => _drainW;
  double? get drainTime => _drainTime;
  int? get drainTick => _drainTick;
  int tick = 0;
  final DrainGate? drain;
  List<PhysicsEvent> _pending = [];
  List<PhysicsEvent> _lastFrame = const [];
  List<PhysicsEvent> get lastFrame => _lastFrame;
  TimelineMechanismTableR81Rollover(
    this.scene,
    this.ball,
    this.control, {
    required this.originalSeat,
    List<CoupledMeshRail> rails = const [],
    List<Flipper> hinges = const [],
    List<PinballPlunger> plungers = const [],
    this.gravity = const V(0, 0, -9810),
    this.drain,
  }) : rails = List.unmodifiable(rails),
       hinges = List.unmodifiable(hinges),
       plungers = List.unmodifiable(plungers) {
    linear = List.unmodifiable([...plungers, ...rails.map((r) => r.drive)]);
    if (!ball.p.finite ||
        !ball.v.finite ||
        !gravity.finite ||
        6 + hinges.length + linear.length > 16 ||
        linear.toSet().length != linear.length ||
        hinges.toSet().length != hinges.length ||
        rails.any((r) => r.shape.radius != scene.radius) ||
        scene.surfaces.any((f) => f.velocity.length != 0)) {
      throw ArgumentError('invalid unified table');
    }
    HingeSimulation(scene, ball, this.hinges, gravity: gravity);
    for (final p in this.plungers) {
      PlungerSimulation(ball, scene.radius, p, gravity: gravity);
    }
    for (final r in this.rails) {
      final local = ball.p - r.offset;
      if (r.shape.surfaces.any(
        (f) => (local - f.closest(local)).length < scene.radius - 1e-7,
      )) {
        throw ArgumentError('initial mesh rail overlap');
      }
    }
  }
  int _hingeIndex(int i) => 6 + i;
  int _linearIndex(int i) => 6 + hinges.length + i;
  void step(double dt){
    R197D.enter('native_tick');
    try{_profileStep(dt);}finally{
      R197D.prunedEvents=prunedEvents;
      R197D.prunedIndependentStops=prunedIndependentStops;
      R197D.maxRawConstraints=maxRawConstraints;
      R197D.leave('native_tick');
    }
  }
  void _profileStep(double dt) {
    if (failed) throw StateError('table stopped');
    if (!dt.isFinite || dt <= 0 || dt > .002)
      throw ArgumentError('tick <= 2ms');
    try {
      _pending = [];
      tick++;
      _step(dt);
      _lastFrame = List.unmodifiable(_pending);
      for(final event in _lastFrame) {if(event.id=='drain') _drainHistory.add(event);}
      final ids=_lastFrame.map((e)=>e.id).toSet();
      if(drained && (ball.p-originalSeat).length<.02 && ball.v.length<10 && plungers.length==1 && plungers.single.q==0 && plungers.single.speed==0 && ids.contains('mesh:aperture:lane:rear') && ids.any((id)=>id.startsWith('mesh:shooter:seat-lip:'))){seatStreak++;for(final id in ids.where((id)=>id.startsWith('mesh:shooter:seat-lip:'))){_seatLipWitnesses.putIfAbsent(id,()=>tick);}}else{seatStreak=0;_seatLipWitnesses.clear();}
    } catch (_) {
      failed = true;
      _pending = [];
      _lastFrame = const [];
      rethrow;
    }
  }

  Iterable<(int, Scene, V, V)> _meshes() sync* {
    yield (-1, scene, const V(0, 0, 0), const V(0, 0, 0));
    for (int i = 0; i < rails.length; i++) {
      final r = rails[i];
      yield (i, r.shape, r.offset, r.drive.velocity);
    }
  }

  void _step(double dt) {
    control.beginTick(time, dt, hinges, linear);
    ball.v = ball.v + gravity * dt;
    for (final h in hinges) h.accelerate(dt);
    for (final p in linear) p.accelerate(dt);
    var remaining = dt;
    for (int event = 0; event < 64; event++) {
      if (remaining < 1e-12) {
        time += remaining;
        return;
      }
      var horizon = remaining;
      for (final f in hinges) horizon = m.min(horizon, f.untilStop);
      for (final p in linear) horizon = m.min(horizon, p.untilStop);
      if (horizon <= 0) throw StateError('stop not resolved');
      var travel = horizon;
      var hit = false;
      void consider(double? t) {
        if (t != null && t <= travel) {
          travel = t;
          hit = true;
        }
      }

      R197D.enter('sweep_mesh');
      for (final (meshIndex, s, o, v) in _meshes()) {
        int retained=0;
        if(const bool.fromEnvironment('R196_BROADPHASE')){
          final p=ball.p-o, delta=(ball.v-v)*horizon;
          final bounds=_r196Bounds.putIfAbsent(s,()=>[for(final f in s.surfaces)R196Bounds(f)]);
          final segment=R196Segment(p,delta,s.radius);
          for(var i=0;i<s.surfaces.length;i++){
            if(!segment.retains(bounds[i]))continue;
            retained++;
            final h=sweepTimelineMesh(s,p,delta,s.surfaces[i]);
            if(h!=null)consider(h.t*horizon);
          }
        }else{
          for (final f in s.surfaces) {
            final h = sweepTimelineMesh(s, ball.p - o, (ball.v - v) * horizon, f);
            if (h != null) consider(h.t * horizon);
          }
          retained=s.surfaces.length;
        }
        if(meshIndex<0){R197D.staticTested+=s.surfaces.length;R197D.staticRetained+=retained;}
        else{R197D.railTested+=s.surfaces.length;R197D.railRetained+=retained;}
      }
      R197D.leave('sweep_mesh');
      R197D.enter('sweep_hinge_plunger');
      for (final h in hinges) {
        consider((h is DeckRollover?h.sweepInLocalFrame(ball,scene.radius,horizon):sweepCandidateHinge(ball, scene.radius, h, horizon))?.seconds);
      }
      for (final p in plungers) {
        final sep = ball.p - p.center;
        if (sep.length > 0 &&
            (sep.length - scene.radius - p.radius).abs() < 1e-7 &&
            (ball.v - p.velocity).dot(sep.unit) >= -1e-8)
          continue;
        consider(plungerToi(ball, scene.radius, p, horizon));
      }
      R197D.leave('sweep_hinge_plunger');
      final crossing = drained ? null : drain?.crossing(ball.p, ball.v, travel);
      if (crossing != null) {
        // Record the exact same first crossing as R56. Continue the remaining
        // interval with the same ball and bodies; do not re-apply gravity.
        ball.p = ball.p + ball.v * crossing;
        for (final h in hinges) h.advance(crossing);
        for (final p in linear) p.advance(crossing);
        time += crossing;
        drained = true;
        _drainP = ball.p;
        _drainV = ball.v;
        _drainW = ball.omega;
        _drainTime = time;
        _drainTick = tick;
        final drainEvent=PhysicsEvent('drain', tick, _pending.length, time, ball.p);
        _pending.add(drainEvent);

        remaining -= crossing;
        continue;
      }
      ball.p = ball.p + ball.v * travel;
      for (final h in hinges) h.advance(travel);
      for (final p in linear) p.advance(travel);
      time += travel;
      remaining -= travel;
      if (!hit) continue;
      final cs = <_Contact>[];
      final observed = <String>{};
      void add(_Contact c, V velocity) {
        if ((ball.contactVelocity(c.normal, scene.radius) - velocity).dot(
              c.normal,
            ) <
            -1e-7) {
          observed.add(c.id);
        }
        final i = cs.indexWhere(
          (q) =>
              q.dof == c.dof &&
              (q.normal - c.normal).length < 1e-8 &&
              ((q.velocityJac ?? const V(0, 0, 0)) -
                          (c.velocityJac ?? const V(0, 0, 0)))
                      .length <
                  1e-8,
        );
        if (i < 0)
          cs.add(c);
        // At coincident material seams choose conservative coefficients, not
        // duplicate normal forces. Numeric joint/rail geometry identifies DOF.
        else {
          final o = cs[i];
          // For coincident stationary mesh contacts, keep an
          // incoming representative rather than a non-incoming neighbor.
          // This is restricted to the existing coincidence tolerance.
          final useIncoming =
              o.dof == null &&
              c.dof == null &&
              ball.v.dot(o.normal) >= -1e-7 &&
              ball.v.dot(c.normal) < -1e-7;
          final rep = useIncoming ? c : o;
          cs[i] = _Contact(
            rep.id,
            rep.normal,
            m.min(o.mu, c.mu),
            m.min(o.rebound, c.rebound),
            dof: rep.dof,
            velocityJac: rep.velocityJac,
          );
        }
      }

      for (final (i, s, o, v) in _meshes()) {
        final local = ball.p - o;
        for (final f in s.surfaces) {
          final foot = f.closest(local), sep = local - foot;
          if (sep.length == 0 || (sep.length - scene.radius).abs() > 1e-6)
            continue;
          if (!s.activeFeature(f, foot) && sep.cross(f.normal).length > 1e-5)
            continue;
          add(
            _Contact(
              i < 0 ? 'mesh:${f.partId}' : 'rail:$i:${f.partId}',
              sep.unit,
              f.friction,
              f.rebound,
              dof: i < 0 ? null : _linearIndex(plungers.length + i),
              velocityJac: i < 0 ? null : rails[i].drive.axis,
            ),
            v,
          );
        }
      }
      for (int i = 0; i < hinges.length; i++) {
        final h = hinges[i],
            center = h.closest(ball.p, h.angle),
            sep = ball.p - center;
        if (sep.length == 0 ||
            (sep.length - scene.radius - h.radius).abs() > 1e-6)
          continue;
        final n = sep.unit, point = center + n * h.radius;
        final tangent = h is DeckRollover?h.tangentAt(point):V(0, 0, h.direction).cross(point - h.pivot);
        add(
          _Contact(
            'hinge:$i',
            n,
            h.friction,
            h.rebound,
            dof: _hingeIndex(i),
            velocityJac: tangent,
          ),
          h.velocityAt(point),
        );
      }
      for (int i = 0; i < plungers.length; i++) {
        final p = plungers[i], sep = ball.p - p.center;
        if (sep.length == 0 ||
            (sep.length - scene.radius - p.radius).abs() > 1e-6)
          continue;
        add(
          _Contact(
            'plunger:$i',
            sep.unit,
            0,
            p.restitution,
            dof: _linearIndex(i),
            velocityJac: p.axis,
          ),
          p.velocity,
        );
      }
      if (observed.isEmpty) {
        if (travel <= 1e-12) throw StateError('unresolved zero-time contact');
        continue;
      }
      final dim = 6 + hinges.length + linear.length;
      final mass = [
        ball.mass,
        ball.mass,
        ball.mass,
        ...List.filled(3, ball.inertia(scene.radius)),
        ...hinges.map((h) => h.inertia),
        ...linear.map((p) => p.mass),
      ];
      final pre = [
        ...ball.v.list,
        ...ball.omega.list,
        ...hinges.map((h) => h.omega),
        ...linear.map((p) => p.speed),
      ];
      final constraints = <FrictionConstraint>[];
      for (final c in cs) {
        List<double> jac(V d) {
          final spin = (c.normal * (-scene.radius)).cross(d);
          final j = [...d.list, ...spin.list, ...List.filled(dim - 6, 0.0)];
          if (c.dof != null) j[c.dof!] = -d.dot(c.velocityJac!);
          return j;
        }

        final seed = c.normal.z.abs() < .8
            ? const V(0, 0, 1)
            : const V(1, 0, 0);
        final a = seed.cross(c.normal).unit, b = c.normal.cross(a);
        constraints.add(
          FrictionConstraint(jac(c.normal), jac(a), jac(b), c.mu, c.rebound),
        );
      }
      void stop(int i, bool low) {
        final j = List.filled(dim, 0.0), z = List.filled(dim, 0.0);
        j[i] = low ? 1 : -1;
        constraints.add(FrictionConstraint(j, z, z, 0, 0, stop: true));
      }

      for (int i = 0; i < hinges.length; i++) {
        final h = hinges[i];
        if (h.angle <= h.restAngle)
          stop(_hingeIndex(i), true);
        else if (h.angle >= h.maxAngle)
          stop(_hingeIndex(i), false);
      }
      for (int i = 0; i < linear.length; i++) {
        final p = linear[i];
        if (p.q <= p.min)
          stop(_linearIndex(i), true);
        else if (p.q >= p.max)
          stop(_linearIndex(i), false);
      }
      maxRawConstraints = m.max(maxRawConstraints, constraints.length);
      final omitted = <FrictionConstraint>[];
      if (constraints.length > (const bool.fromEnvironment('ANSCHLAG') ? 1 : 10)) {
        final reducible = redundantAdmissibleStops(pre, constraints);
        for (final c in reducible) {
          constraints.remove(c);
          omitted.add(c);
        }
        if (omitted.isNotEmpty) {
          prunedEvents++;
          prunedIndependentStops += omitted.length;
        }
      }
      if (constraints.length > 10) throw StateError('contact budget');
      maxContacts = m.max(maxContacts, cs.length);
      if (cs.length > 1 && cs.any((c) => c.dof != null)) mixedContacts++;
      final hasRail = cs.any((c) => c.id.startsWith('rail:'));
      if (hasRail && cs.length > 1) railMixedContacts++;
      if (hasRail && cs.any((c) => c.id.startsWith('hinge:')))
        railHingeContacts++;
      if (hasRail && cs.any((c) => c.mu > 0)) railFrictionImpacts++;
      final friction = cs.any((c) => c.mu > 0);
      if (friction) frictionImpacts++;
      R197D.enter('solver_total',rows:constraints.length);
      List<double> out;
      if (friction) {
        try {
          final hasPlatform=cs.any((c)=>c.id.endsWith(':aperture:platform'));
          final hasRear=cs.any((c)=>c.id.endsWith(':compact:rear-gate'));
          if(hasPlatform&&hasRear&&cs.every((c)=>c.rebound==0)){
            final refined=solveFrictionPersistentR73(pre,mass,constraints);
            out=refined.velocity;precisionFrames++;
            for(final c in constraints){var vn=0.0;for(var i=0;i<dim;i++)vn+=c.normal[i]*out[i];maxPersistentInward=m.max(maxPersistentInward,m.max(0,-vn));}
          }else{out = solveR40(pre, mass, constraints).velocity;}
        } on StateError catch (e) {
          // Original R40 retry already rejected because these normals are not
          // near parallel. Restrict the new two-row block to the exact
          // observed receiving V contact topology, with a common deployed rail.
          final ids = cs.map((c) => c.id).toSet();
          final receiverDof = cs.length == 2 ? cs.first.dof : null;
          if (e.message != 'no near parallel pair' ||
              receiverDof == null ||
              cs.any((c) => c.dof != receiverDof) ||
              !ids.contains('rail:2:receive:floor:0:+') ||
              !ids.contains('rail:2:receive:floor:0:-') ||
              !receiverPairEligible(pre, mass, constraints, receiverDof))
            rethrow;
          final r = solveReceiverFrictionR62(
            pre,
            mass,
            constraints,
            receiverDof: receiverDof,
          );
          receiverRetries.add(tick);
          receiverRetryIterations.add(r.iterations);
          out = r.velocity;
        }
      } else {
        out = resolveImpactTargets(pre, mass, [
          for (final c in constraints)
            NormalConstraint(c.normal, c.restitution, mechanicalStop: c.stop),
        ]);
      }
      R197D.leave('solver_total');
      double kinetic(List<double> v) => List.generate(
        dim,
        (i) => .5 * mass[i] * v[i] * v[i],
      ).reduce((a, b) => a + b);
      for (final c in omitted) {
        final i = c.normal.indexWhere((v) => v != 0);
        if (i < 0 || out[i] != pre[i] || c.normal[i] * out[i] < 0)
          throw StateError('independent admissible stop changed');
      }
      final before = kinetic(pre), after = kinetic(out);
      maxImpactEnergyGain = m.max(
        maxImpactEnergyGain,
        (after - before) / m.max(1.0, before),
      );
      if (after > before + 1e-7 * m.max(1, before))
        throw StateError('impact energy gain');
      ball.v = V(out[0], out[1], out[2]);
      ball.omega = V(out[3], out[4], out[5]);
      for (int i = 0; i < hinges.length; i++) {
        final h = hinges[i];
        h.omega = out[_hingeIndex(i)];
        if (h.angle <= h.restAngle && h.omega < 0 ||
            h.angle >= h.maxAngle && h.omega > 0)
          h.omega = 0;
      }
      for (int i = 0; i < linear.length; i++) {
        linear[i].speed = out[_linearIndex(i)];
        linear[i].clampStop();
      }
      final ordered = observed.toList()..sort();
      for (final id in ordered) {
        contacts.add(id);
        control.observe(id, time);
        _pending.add(PhysicsEvent(id, tick, _pending.length, time, ball.p));
      }
    }
    throw StateError('unified table event budget');
  }
}

/// A diagonal mass metric and zero Jacobian components in ALL actual contact
/// rows make an already admissible scalar stop independent of the contact
/// cone. It contributes zero impulse and permits no coupled DOF to move.
/// Only used when the original 10-row budget would otherwise be exceeded.
List<FrictionConstraint> redundantAdmissibleStops(
  List<double> pre,
  List<FrictionConstraint> constraints,
) {
  final physical = constraints.where((c) => !c.stop).toList();
  final out = <FrictionConstraint>[];
  for (final c in constraints.where((c) => c.stop)) {
    final ix = [
      for (var i = 0; i < c.normal.length; i++)
        if (c.normal[i] != 0) i,
    ];
    if (ix.length != 1) continue;
    final i = ix.single;
    if (i < 6 ||
        c.normal[i].abs() != 1 ||
        !pre[i].isFinite ||
        pre[i] != 0 ||
        c.t1.any((v) => v != 0) ||
        c.t2.any((v) => v != 0))
      continue;
    if (physical.any((p) => p.normal[i] != 0 || p.t1[i] != 0 || p.t2[i] != 0))
      continue;
    // A duplicate/opposing stop sharing this scalar is not removed unless
    // every such row also admits this exact velocity.
    if (constraints
        .where((s) => s.stop && s.normal[i] != 0)
        .any((s) => s.normal[i] * pre[i] < 0))
      continue;
    out.add(c);
  }
  return out;
}
