import 'r197d_profile.dart';
import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';
import 'plunger.dart';
import 'mechanic_control.dart';
import 'friction_manifold.dart';
import 'generalized_manifold.dart';
import 'impact_restitution.dart';

import 'unified_mechanisms.dart';
import 'hinge_ccd_candidate_r38.dart';
import 'rule_events.dart';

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
class TimelineMechanismTable {
  final Scene scene;
  final Ball ball;
  final MechanicControl control;
  final V gravity;
  final List<CoupledMeshRail> rails;
  final List<Flipper> hinges;
  final List<PinballPlunger> plungers;
  late final List<PinballPlunger> linear;
  final List<String> contacts = [];
  int mixedContacts = 0, frictionImpacts = 0, maxContacts = 0;
  int railMixedContacts = 0, railHingeContacts = 0, railFrictionImpacts = 0;
  double time = 0, maxImpactEnergyGain = 0;
  bool failed = false;
  bool drained = false;
  int tick = 0;
  final DrainGate? drain;
  List<PhysicsEvent> _pending = [];
  List<PhysicsEvent> _lastFrame = const [];
  List<PhysicsEvent> get lastFrame => _lastFrame;
  TimelineMechanismTable(
    this.scene,
    this.ball,
    this.control, {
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
  void step(double dt) {
    if (failed || drained) throw StateError('table stopped');
    if (!dt.isFinite || dt <= 0 || dt > .002)
      throw ArgumentError('tick <= 2ms');
    try {
      _pending = [];
      tick++;
      _step(dt);
      _lastFrame = List.unmodifiable(_pending);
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

      for (final (_, s, o, v) in _meshes()) {
        for (final f in s.surfaces) {
          final h = sweepTimelineMesh(s, ball.p - o, (ball.v - v) * horizon, f);
          if (h != null) consider(h.t * horizon);
        }
      }
      for (final h in hinges) {
        consider(sweepCandidateHinge(ball, scene.radius, h, horizon)?.seconds);
      }
      for (final p in plungers) {
        final sep = ball.p - p.center;
        if (sep.length > 0 &&
            (sep.length - scene.radius - p.radius).abs() < 1e-7 &&
            (ball.v - p.velocity).dot(sep.unit) >= -1e-8)
          continue;
        consider(plungerToi(ball, scene.radius, p, horizon));
      }
      final crossing = drain?.crossing(ball.p, ball.v, travel);
      if (crossing != null) {
        // The drain wins a same-time contact tie; stop actual motion exactly
        // at the crossing, then require a genuinely new ball/table instance.
        ball.p = ball.p + ball.v * crossing;
        for (final h in hinges) h.advance(crossing);
        for (final p in linear) p.advance(crossing);
        time += crossing;
        drained = true;
        _pending.add(
          PhysicsEvent('drain', tick, _pending.length, time, ball.p),
        );
        return;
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
        final tangent = V(0, 0, h.direction).cross(point - h.pivot);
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
      final out = friction
          ? solveR40(pre, mass, constraints).velocity
          : resolveImpactTargets(pre, mass, [
              for (final c in constraints)
                NormalConstraint(
                  c.normal,
                  c.restitution,
                  mechanicalStop: c.stop,
                ),
            ]);
      double kinetic(List<double> v) => List.generate(
        dim,
        (i) => .5 * mass[i] * v[i] * v[i],
      ).reduce((a, b) => a + b);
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

/// R21 independently validates the actual nearest feature before accepting a swept root.
Hit? sweepTimelineMesh(Scene scene, V p, V delta, Triangle tri) {
  final offset = p - tri.closest(p);
  final dist = offset.length;
  if (dist < scene.radius - 1e-5) throw StateError('overlap ${tri.id}');
  if (delta.length == 0) return null;
  if (dist > scene.radius + delta.length + 1e-3) return null;
  Hit? best;
  void candidate(double t, V normal) {
    if (t >= -1e-10 && t <= 1 && normal.finite && delta.dot(normal) < -1e-9) {
      final q = m.max(0.0, t);
      final center = p + delta * q, actual = center - tri.closest(center);
      // A finite-cylinder/vertex root is a valid hit only in its own
      // Voronoi region. Otherwise another feature of this SAME triangle
      // is closer; computing its actual normal prevents a phantom
      // zero-time edge contact while rolling on the adjacent face.
      if (actual.length == 0 || (actual.length - scene.radius).abs() > 1e-6)
        return;
      final n = actual.unit;
      if ((n - normal).length > 1e-7 || delta.dot(n) >= -1e-9) return;
      if (best == null || q < best!.t) best = Hit(q, n, tri);
    }
  }

  final n = tri.normal;
  if (dist <= scene.radius + 1e-7 && dist > 0) {
    final nearest = tri.closest(p);
    if (scene.activeFeature(tri, nearest))
      candidate(0, offset.unit);
    else if (offset.cross(n).length < 1e-7)
      candidate(0, n * (offset.dot(n) >= 0 ? 1 : -1));
  }
  final pn = (p - tri.a).dot(n), dn = delta.dot(n);
  if (dn.abs() > 1e-12) {
    for (final sign in [-1.0, 1.0]) {
      final t = (sign * scene.radius - pn) / dn;
      if (t < 0 || t > 1) continue;
      final center = p + delta * t;
      final foot = center - n * (sign * scene.radius);
      if ((foot - tri.closest(foot)).length < 1e-7) candidate(t, n * sign);
    }
  }
  List<double> roots(V q, V d) {
    final a = d.dot(d),
        b = 2 * q.dot(d),
        c = q.dot(q) - scene.radius * scene.radius;
    if (a < 1e-20) return [];
    final disc = b * b - 4 * a * c;
    if (disc < 0) return [];
    final root = m.sqrt(disc);
    return [(-b - root) / (2 * a), (-b + root) / (2 * a)];
  }

  for (final vertex in [tri.a, tri.b, tri.c]) {
    if (!scene.activeFeature(tri, vertex)) continue;
    for (final t in roots(p - vertex, delta)) {
      if (t < 0 || t > 1) continue;
      candidate(t, (p + delta * t - vertex).unit);
    }
  }
  for (final pair in [(tri.a, tri.b), (tri.b, tri.c), (tri.c, tri.a)]) {
    final origin = pair.$1;
    if (!scene.activeFeature(tri, (origin + pair.$2) * .5)) continue;
    final e = pair.$2 - origin;
    final length = e.length;
    final u = e.unit;
    final q = p - origin;
    final d = delta - u * delta.dot(u);
    final perp = q - u * q.dot(u);
    for (final t in roots(perp, d)) {
      if (t < 0 || t > 1) continue;
      final center = p + delta * t;
      final along = (center - origin).dot(u);
      if (along < 0 || along > length) continue;
      candidate(t, (center - origin - u * along).unit);
    }
  }
  return best;
}

FrictionResult solveR40(List<double> pre,List<double> mass,List<FrictionConstraint> cs){
  R197D.enter('solveR40',rows:cs.length);
  try{return _profileR40(pre,mass,cs);}finally{R197D.leave('solveR40');}
}
FrictionResult _profileR40(
  List<double> pre,
  List<double> mass,
  List<FrictionConstraint> cs,
) {
  try {
    return solveFrictionManifold(pre, mass, cs);
  } on StateError catch (e) {
    if (e.message != 'friction manifold convergence budget') rethrow;
    final r = solveFrictionManifold(pre, mass, cs, blockPair: true);
    return r;
  }
}
