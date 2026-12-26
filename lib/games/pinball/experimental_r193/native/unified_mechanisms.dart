import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';
import 'plunger.dart';
import 'mechanic_control.dart';
import 'friction_manifold.dart';
import 'generalized_manifold.dart';
import 'impact_restitution.dart';

/// A single translational degree of freedom moves every local triangle.
class CoupledMeshRail {
  final Scene shape;
  final PinballPlunger drive;
  CoupledMeshRail(this.shape, this.drive) {
    if (shape.surfaces.any((f) => f.velocity.length != 0)) {
      throw ArgumentError('mesh velocity must be derived from rail');
    }
  }
  V get offset => drive.center;
}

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
class UnifiedMechanismTable {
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
  UnifiedMechanismTable(
    this.scene,
    this.ball,
    this.control, {
    List<CoupledMeshRail> rails = const [],
    List<Flipper> hinges = const [],
    List<PinballPlunger> plungers = const [],
    this.gravity = const V(0, 0, -9810),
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
    if (failed) throw StateError('restart failed table');
    if (!dt.isFinite || dt <= 0 || dt > .002)
      throw ArgumentError('tick <= 2ms');
    try {
      _step(dt);
    } catch (_) {
      failed = true;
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
          final h = s.sweep(ball.p - o, (ball.v - v) * horizon, f);
          if (h != null) consider(h.t * horizon);
        }
      }
      for (final h in hinges) {
        consider(sweepUnifiedHinge(ball, scene.radius, h, horizon)?.seconds);
      }
      for (final p in plungers) {
        final sep = ball.p - p.center;
        if (sep.length > 0 &&
            (sep.length - scene.radius - p.radius).abs() < 1e-7 &&
            (ball.v - p.velocity).dot(sep.unit) >= -1e-8)
          continue;
        consider(plungerToi(ball, scene.radius, p, horizon));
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
          cs[i] = _Contact(
            o.id,
            o.normal,
            m.min(o.mu, c.mu),
            m.min(o.rebound, c.rebound),
            dof: o.dof,
            velocityJac: o.velocityJac,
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
          ? solveFrictionManifold(pre, mass, constraints).velocity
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
      }
    }
    throw StateError('unified table event budget');
  }
}

/// R20 extends the original conservative CCD with a local line-separation proof.
HingeHit? sweepUnifiedHinge(
  Ball ball,
  double ballRadius,
  Flipper f,
  double dt,
) {
  final combined = ballRadius + f.radius;
  final bound = ball.v.length + f.length * f.omega.abs();
  if (bound == 0) return null;
  double t = 0;
  for (int i = 0; i < 2048; i++) {
    final p = ball.p + ball.v * t;
    final center = f.closest(p, f.limitedAngle(t));
    final offset = p - center;
    final distance = offset.length;
    final gap = distance - combined;
    if (gap < -1e-4) throw StateError('hinge overlap');
    if (distance == 0) throw StateError('undefined normal');
    final n = offset.unit;
    final point = center + n * f.radius;
    final contactVelocity = f.velocityAt(point);
    if (gap <= 1e-7 && (ball.v - contactVelocity).dot(n) < -1e-6)
      return HingeHit(t, n, point, f);
    // A separating plane through the closest point's capsule contact.
    // Pivot is stationary; tip rotates at bounded second derivative.
    // A quadratic lower bound for each endpoint's projected separation
    // proves a safe interval even when Euclidean gap is tiny after contact.
    final tip = f.tipAt(f.limitedAngle(t));
    final accel = f.length * f.omega * f.omega;
    double proven(V endpoint, V velocity, double acceleration) {
      final g = (p - endpoint).dot(n) - combined;
      final d = (ball.v - velocity).dot(n);
      if (g < 0) return 0;
      if (acceleration < 1e-15) return d >= 0 ? double.infinity : g / (-d);
      final disc = d * d + 2 * acceleration * g;
      return d >= 0
          ? (d + m.sqrt(disc)) / acceleration
          : (g == 0 ? 0 : 2 * g / (m.sqrt(disc) - d));
    }

    final interval = m.min(
      proven(f.pivot, const V(0, 0, 0), 0),
      proven(tip, f.velocityAt(tip), accel),
    );
    // When a rotating capsule separates at an interior contact, endpoint
    // tangent planes can be pessimistic: the distant pivot may approach the
    // old plane although the ball moves away from the actual infinite line.
    // D = signed horizontal line distance squared + vertical distance squared.
    // D bounds finite-segment distance from below. Bound |D''| on this horizon,
    // then certify a forward interval by Taylor's lower bound.
    final q = f.limitedAngle(t),
        theta = f.direction * q,
        w = f.direction * f.omega;
    final u = V(m.cos(theta), m.sin(theta), 0);
    final r = p - f.pivot, vh = V(ball.v.x, ball.v.y, 0);
    final ch = u.cross(r).z;
    final dch = (const V(0, 0, 1).cross(u) * w).cross(r).z + u.cross(vh).z;
    final g = ch * ch + r.z * r.z - combined * combined;
    final derivative = 2 * (ch * dch + r.z * ball.v.z);
    final limit = V(r.x, r.y, 0).length + vh.length * (dt - t);
    final aw = w.abs(), v = vh.length;
    final maxSecond =
        2 *
        ((aw * limit + v) * (aw * limit + v) +
            limit * (w * w * limit + 2 * aw * v) +
            ball.v.z * ball.v.z);
    double interior = 0;
    if (g >= -1e-8 && derivative > 0) {
      // A <= 1e-8 mm² negative residual at the initial plane is already
      // within the established contact tolerance; no position correction.
      interior = maxSecond == 0
          ? double.infinity
          : 1.8 * derivative / maxSecond;
    }
    final advance = m.max(
      m.max(m.max(0.0, gap / bound), interval * .9),
      interior,
    );
    if (advance > dt - t) return null;
    if (advance <= 1e-14) throw StateError('unresolved tangency');
    t += advance;
  }
  throw StateError('hinge CCD convergence budget');
}
