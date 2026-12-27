import 'dart:math' as m;

import 'spatial.dart';

/// Simplified real 3D capsule flipper on a vertical revolute joint.
/// kg, mm, rad, s. Torque is kg mm²/s²; values are synthetic lab parameters.
class Flipper {
  final V pivot;
  final double length,
      radius,
      inertia,
      restAngle,
      maxAngle,
      spring,
      damping,
      drive,
      rebound,
      friction;
  final double direction;
  double angle, omega;
  bool energized = false;
  Flipper({
    required this.pivot,
    required this.length,
    required this.radius,
    required this.inertia,
    required this.restAngle,
    required this.maxAngle,
    required this.spring,
    required this.damping,
    required this.drive,
    this.rebound = .5,
    this.friction = 0,
    this.direction = 1,
  }) : angle = restAngle,
       omega = 0 {
    if (!pivot.finite ||
        ![
          length,
          radius,
          inertia,
          restAngle,
          maxAngle,
          spring,
          damping,
          drive,
          rebound,
          friction,
          direction,
        ].every((v) => v.isFinite) ||
        length <= 0 ||
        radius <= 0 ||
        inertia <= 0 ||
        maxAngle <= restAngle ||
        spring < 0 ||
        damping < 0 ||
        drive < 0 ||
        rebound < 0 ||
        rebound > 1 ||
        friction < 0 ||
        friction > 2 ||
        direction.abs() != 1)
      throw FormatException('hinge parameters');
  }
  V tipAt(double q) =>
      pivot + V(m.cos(direction * q), m.sin(direction * q), 0) * length;
  V closest(V p, double q) {
    final axis = tipAt(q) - pivot;
    final t = ((p - pivot).dot(axis) / (length * length)).clamp(0.0, 1.0);
    return pivot + axis * t;
  }

  double limitedAngle(double t) =>
      (angle + omega * t).clamp(restAngle, maxAngle);
  void accelerate(double dt) {
    final torque =
        (energized ? drive : 0) -
        spring * (angle - restAngle) -
        damping * omega;
    omega += torque / inertia * dt;
    if ((angle <= restAngle && omega < 0) || (angle >= maxAngle && omega > 0))
      omega = 0;
  }

  double get untilStop {
    if (omega > 0) return (maxAngle - angle) / omega;
    if (omega < 0) return (restAngle - angle) / omega;
    return double.infinity;
  }

  void advance(double dt) {
    angle = limitedAngle(dt);
    if (omega > 0 && angle >= maxAngle || omega < 0 && angle <= restAngle)
      omega = 0;
  }

  V velocityAt(V point) =>
      const V(0, 0, 1).cross(point - pivot) * (direction * omega);
}

class HingeHit {
  final double seconds;
  final V normal, point;
  final Flipper flipper;
  HingeHit(this.seconds, this.normal, this.point, this.flipper);
}

/// Conservative advancement covers rotation during the interval, including the
/// tip and both vertical sides of the capsule. Bound on surface speed L|ω|.
/// Grazing/convergence exhaustion is explicitly rejected instead of tunnelling.
HingeHit? sweepHinge(Ball ball, double ballRadius, Flipper f, double dt) {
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
    final advance = m.max(m.max(0.0, gap / bound), interval * .9);
    if (advance > dt - t) return null;
    if (advance <= 1e-14) throw StateError('unresolved tangency');
    t += advance;
  }
  throw StateError('hinge CCD convergence budget');
}

/// Normal impulse with finite hinge inertia and equal/opposite angular impulse.
/// The pivot reaction constrains translations; no artificial velocity boost.
double resolveHinge(Ball ball, double ballRadius, HingeHit hit) {
  final f = hit.flipper, n = hit.normal;
  if (f.friction > 0) return resolveFrictionHinge(ball, ballRadius, hit).dot(n);
  final arm = hit.point - f.pivot;
  final lever = arm.cross(n).z * f.direction;
  final vn = (ball.contactVelocity(n, ballRadius) - f.velocityAt(hit.point))
      .dot(n);
  if (vn >= 0) return 0;
  // If the reaction would drive the joint farther into a hard stop, the
  // stop must absorb that moment rather than allowing an impossible movement.
  final reactionDirection = -lever;
  final locked =
      (f.angle <= f.restAngle && reactionDirection < 0) ||
      (f.angle >= f.maxAngle && reactionDirection > 0);
  final inv = 1 / ball.mass + (locked ? 0 : lever * lever / f.inertia);
  final j = -(1 + f.rebound) * vn / inv;
  ball.v = ball.v + n * (j / ball.mass);
  if (!locked) f.omega -= j * lever / f.inertia;
  return j;
}

/// Normal restitution with minimum post-contact kinetic energy subject to a
/// 3D Coulomb impulse cone. The normal equality is maintained when friction
/// couples tangential translation, sphere spin, and hinge angular velocity.
/// At zero restitution this reduces to sticking when the cone permits it.
/// For rebound this is a bounded energy-minimizing impulse model, not a
/// claim to a general exact dynamic Coulomb solver.
V resolveFrictionHinge(Ball ball, double radius, HingeHit hit) {
  final f = hit.flipper, n = hit.normal;
  final axis = V(0, 0, f.direction);
  final arm = hit.point - f.pivot;
  final sphereArm = n * (-radius);
  final relative = ball.contactVelocity(n, radius) - f.velocityAt(hit.point);
  final vn = relative.dot(n);
  if (vn >= 0) return const V(0, 0, 0);
  final tau = axis.cross(arm);
  final seed = n.z.abs() < .8 ? const V(0, 0, 1) : const V(1, 0, 0);
  final a = seed.cross(n).unit, b = n.cross(a);
  V solve(bool locked) {
    final i = locked ? 0.0 : 1 / f.inertia;
    V k(V j) =>
        j * (1 / ball.mass) +
        sphereArm.cross(j).cross(sphereArm) * (1 / ball.inertia(radius)) +
        tau * (tau.dot(j) * i);
    final kn = n.dot(k(n)), c1 = a.dot(k(n)), c2 = b.dot(k(n));
    final aa = a.dot(k(a)) - c1 * c1 / kn,
        ab = a.dot(k(b)) - c1 * c2 / kn,
        bb = b.dot(k(b)) - c2 * c2 / kn;
    final g1 = relative.dot(a) - c1 * vn / kn,
        g2 = relative.dot(b) - c2 * vn / kn;
    final normal0 = -(1 + f.rebound) * vn / kn;
    final det = aa * bb - ab * ab;
    if (det <= 0 || !det.isFinite)
      throw StateError('nonpositive effective mass');
    V impulse(double x, double y) =>
        n * (normal0 - (c1 * x + c2 * y) / kn) + a * x + b * y;
    bool feasible(double x, double y) {
      final jn = normal0 - (c1 * x + c2 * y) / kn;
      return jn >= 0 && m.sqrt(x * x + y * y) <= f.friction * jn + 1e-9;
    }

    final x = (-bb * g1 + ab * g2) / det, y = (ab * g1 - aa * g2) / det;
    if (feasible(x, y)) return impulse(x, y);
    // The constrained feasible region is convex. Minimize over nonnegative
    // radial magnitudes analytically, then refine the angle deterministically.
    (double, double, double) radial(double theta) {
      final u = m.cos(theta), v = m.sin(theta);
      final g = g1 * u + g2 * v, kq = aa * u * u + 2 * ab * u * v + bb * v * v;
      final denom = 1 + f.friction * (c1 * u + c2 * v) / kn;
      final upper = denom > 0 ? f.friction * normal0 / denom : double.infinity;
      final r = m.max(0.0, m.min(-g / kq, upper));
      return (g * r + .5 * kq * r * r, r * u, r * v);
    }

    const bins = 128;
    final step = 2 * m.pi / bins;
    double bestTheta = 0;
    var best = radial(0);
    for (int q = 1; q < bins; q++) {
      final theta = q * step;
      final r = radial(theta);
      if (r.$1 < best.$1) {
        best = r;
        bestTheta = theta;
      }
    }
    var lo = bestTheta - step, hi = bestTheta + step;
    for (int q = 0; q < 45; q++) {
      final x = lo + (hi - lo) / 3, y = hi - (hi - lo) / 3;
      if (radial(x).$1 < radial(y).$1) {
        hi = y;
      } else {
        lo = x;
      }
    }
    final refined = radial((hi + lo) / 2);
    if (refined.$1 < best.$1) best = refined;
    if (!feasible(best.$2, best.$3))
      throw StateError('friction cone violation');
    return impulse(best.$2, best.$3);
  }

  var j = solve(false);
  var newOmega = f.omega - tau.dot(j) / f.inertia;
  // If the joint is already stopped and a free impulse drives farther
  // through the limit, the constraint absorbs angular impulse.
  final locked =
      (f.angle <= f.restAngle && newOmega < 0) ||
      (f.angle >= f.maxAngle && newOmega > 0);
  if (locked) {
    if (f.omega.abs() > 1e-9)
      throw StateError(
        'moving joint at stop: simultaneous stop/contact not solved',
      );
    j = solve(true);
    newOmega = 0;
  }
  ball.v = ball.v + j * (1 / ball.mass);
  ball.omega = ball.omega + sphereArm.cross(j) * (1 / ball.inertia(radius));
  f.omega = newOmega;
  return j;
}

/// One ball, static/linear mesh and any number of independently driven hinges.
/// Forces are integrated per fixed tick; contact events propagate the actual
/// ball and joint states. Hard stop boundaries split the time interval.
class HingeSimulation {
  final Scene scene;
  final Ball ball;
  final List<Flipper> flippers;
  final V gravity;
  double time = 0;
  int hingeContacts = 0, meshContacts = 0;
  HingeSimulation(
    this.scene,
    this.ball,
    List<Flipper> joints, {
    this.gravity = const V(0, 0, -9810),
  }) : flippers = List.unmodifiable(joints) {
    if (!ball.p.finite || !ball.v.finite || !gravity.finite)
      throw FormatException('invalid initial state');
    for (final tri in scene.surfaces) {
      if ((ball.p - tri.closest(ball.p)).length < scene.radius - 1e-7)
        throw FormatException('mesh spawn overlap');
    }
    for (final f in flippers) {
      if ((ball.p - f.closest(ball.p, f.angle)).length <
          scene.radius + f.radius - 1e-7)
        throw FormatException('hinge spawn overlap');
    }
  }
  void step(double dt) {
    if (!dt.isFinite || dt <= 0 || dt > .002)
      throw ArgumentError('fixed step <=2 ms');
    ball.v = ball.v + gravity * dt;
    for (final f in flippers) f.accelerate(dt);
    double remaining = dt;
    for (int i = 0; i < 32; i++) {
      if (remaining < 1e-12) {
        time += remaining;
        return;
      }
      double horizon = remaining;
      for (final f in flippers) {
        horizon = m.min(horizon, f.untilStop);
      }
      if (horizon <= 1e-12) {
        for (final f in flippers) {
          if (f.untilStop <= 1e-12) f.advance(f.untilStop);
        }
        continue;
      }
      final delta = ball.v * horizon;
      Hit? mesh;
      HingeHit? joint;
      double when = horizon;
      for (final t in scene.surfaces) {
        final h = scene.sweep(
          ball.p - t.velocity * time,
          delta - t.velocity * horizon,
          t,
        );
        if (h != null && h.t * horizon <= when) {
          mesh = h;
          joint = null;
          when = h.t * horizon;
        }
      }
      for (final f in flippers) {
        final h = sweepHinge(ball, scene.radius, f, when);
        if (h != null && h.seconds <= when) {
          joint = h;
          mesh = null;
          when = h.seconds;
        }
      }
      ball.p = ball.p + ball.v * when;
      for (final f in flippers) f.advance(when);
      time += when;
      remaining -= when;
      if (joint != null) {
        resolveHinge(ball, scene.radius, joint);
        ball.p = ball.p + joint.normal * 2e-6;
        hingeContacts++;
      } else if (mesh != null) {
        applyContact(ball, scene.radius, mesh.normal, mesh.surface);
        ball.p = ball.p + mesh.normal * 2e-7;
        meshContacts++;
      }
    }
    throw StateError('combined contact budget exhausted');
  }
}
