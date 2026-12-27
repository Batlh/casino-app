import 'dart:math' as m;

import 'spatial.dart';

/// Virtual pinball plunger: spherical head constrained to a single rail.
/// Synthetic kg/mm/s lab parameters only. No prescribed ball velocity.
class PinballPlunger {
  final V origin, axis;
  final double mass,
      radius,
      min,
      max,
      equilibrium,
      spring,
      damping,
      restitution;
  double q, speed;
  PinballPlunger({
    required this.origin,
    required this.axis,
    required this.mass,
    required this.radius,
    required this.min,
    required this.max,
    required this.equilibrium,
    required this.spring,
    required this.damping,
    required this.restitution,
    required this.q,
    this.speed = 0,
  }) {
    if (!origin.finite ||
        !axis.finite ||
        (axis.length - 1).abs() > 1e-9 ||
        ![
          mass,
          radius,
          min,
          max,
          equilibrium,
          spring,
          damping,
          restitution,
          q,
          speed,
        ].every((v) => v.isFinite) ||
        mass <= 0 ||
        radius <= 0 ||
        min >= max ||
        q < min ||
        q > max ||
        equilibrium < min ||
        equilibrium > max ||
        spring < 0 ||
        damping < 0 ||
        restitution < 0 ||
        restitution > 1)
      throw ArgumentError('invalid plunger');
    clampStop();
  }
  V get center => origin + axis * q;
  V get velocity => axis * speed;
  double get energy =>
      .5 * mass * speed * speed +
      .5 * spring * (q - equilibrium) * (q - equilibrium);
  void clampStop() {
    if (q <= min && speed < 0 || q >= max && speed > 0) speed = 0;
  }

  void accelerate(double dt) {
    speed += (-spring * (q - equilibrium) - damping * speed) / mass * dt;
    clampStop();
    if (!speed.isFinite) throw StateError('invalid plunger velocity');
  }

  double get untilStop => speed > 0
      ? (max - q) / speed
      : speed < 0
      ? (min - q) / speed
      : double.infinity;
  void advance(double dt) {
    if (speed != 0 && dt >= untilStop) {
      q = speed > 0 ? max : min;
      speed = 0;
    } else {
      q = (q + speed * dt).clamp(min, max);
      clampStop();
    }
  }
}

/// Analytic sphere/sphere entering time for one constant-velocity interval.
/// Contact at a stop is resolved with the passive rail constraint.
double? plungerToi(Ball ball, double ballRadius, PinballPlunger p, double dt) {
  if (!ballRadius.isFinite ||
      ballRadius <= 0 ||
      !dt.isFinite ||
      dt < 0 ||
      !ball.p.finite ||
      !ball.v.finite)
    throw ArgumentError('invalid query');
  final d = ball.p - p.center,
      v = ball.v - p.velocity,
      r = ballRadius + p.radius;
  final c = d.dot(d) - r * r, b = d.dot(v), a = v.dot(v);
  if (![a, b, c].every((x) => x.isFinite)) throw StateError('overflow');
  if (c < -1e-6) throw StateError('plunger overlap');
  if (b >= 0 || a <= 0) return null;
  if (c <= 1e-8) return 0;
  final disc = b * b - a * c;
  if (!disc.isFinite) throw StateError('overflow');
  if (disc <= 0) return null; // tangent is not an entering impact
  final t = c / (-b + m.sqrt(disc));
  return t <= dt ? t : null;
}

double resolvePlunger(Ball ball, PinballPlunger p, V n) {
  if (!n.finite || (n.length - 1).abs() > 1e-8)
    throw ArgumentError('nonunit normal');
  final vn = (ball.v - p.velocity).dot(n);
  if (vn >= 0) return 0;
  final projection = n.dot(p.axis);
  var j =
      -(1 + p.restitution) *
      vn /
      (1 / ball.mass + projection * projection / p.mass);
  var newSpeed = p.speed - j * projection / p.mass;
  if (p.q <= p.min && newSpeed < 0 || p.q >= p.max && newSpeed > 0) {
    if (p.speed.abs() > 1e-8)
      throw StateError('simultaneous moving stop not supported');
    j = -(1 + p.restitution) * vn * ball.mass;
    newSpeed = 0;
  }
  ball.v = ball.v + n * (j / ball.mass);
  p.speed = newSpeed;
  if (!ball.v.finite || !p.speed.isFinite) throw StateError('invalid impulse');
  return j;
}

/// Isolated one-ball/plunger spring simulation, no other mesh forces yet.
/// Semi-implicit force kick, event-driven linear segments, explicit stops.
/// No artificial relocation. No simultaneous multi-contact or friction.
class PlungerSimulation {
  final Ball ball;
  final double ballRadius;
  final PinballPlunger plunger;
  final V gravity;
  double time = 0;
  int contacts = 0;
  PlungerSimulation(
    this.ball,
    this.ballRadius,
    this.plunger, {
    this.gravity = const V(0, 0, 0),
  }) {
    if (!ballRadius.isFinite ||
        ballRadius <= 0 ||
        !ball.p.finite ||
        !ball.v.finite ||
        !gravity.finite ||
        (ball.p - plunger.center).length < ballRadius + plunger.radius - 1e-8)
      throw ArgumentError('invalid spawn');
  }
  void step(double dt) {
    if (!dt.isFinite || dt <= 0 || dt > .002)
      throw ArgumentError('fixed tick <= 2 ms');
    plunger.accelerate(dt);
    ball.v = ball.v + gravity * dt;
    var remaining = dt;
    for (int i = 0; i < 16; i++) {
      if (remaining < 1e-12) {
        time += remaining;
        return;
      }
      final stop = plunger.untilStop;
      final horizon = m.min(remaining, stop);
      if (horizon <= 0) throw StateError('unresolved stop');
      final hit = plungerToi(ball, ballRadius, plunger, horizon);
      final travel = hit ?? horizon;
      ball.p = ball.p + ball.v * travel;
      plunger.advance(travel);
      time += travel;
      remaining -= travel;
      if (hit != null) {
        final n = (ball.p - plunger.center).unit;
        if (resolvePlunger(ball, plunger, n) > 0) {
          contacts++;
        } else if (travel == 0)
          throw StateError('unresolved contact');
      }
    }
    throw StateError('plunger event budget');
  }
}
