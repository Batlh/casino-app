import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';

// Experimental standalone sweep candidate; not wired into the existing engine.
HingeHit? sweepCandidateHinge(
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
    // The infinite-axis distance is also a lower bound when approaching.
    // If D(0)>0, Taylor's conservative quadratic remains positive up to
    // its first positive root. Use the cancellation-safe form for d<=0.
    double approach = 0;
    if (g > 0) {
      if (maxSecond == 0) {
        approach = derivative >= 0 ? double.infinity : g / -derivative;
      } else {
        final disc = m.sqrt(derivative * derivative + 2 * maxSecond * g);
        approach = derivative >= 0
            ? (derivative + disc) / maxSecond
            : 2 * g / (disc - derivative);
      }
    }
    final advance = m.max(
      m.max(m.max(m.max(0.0, gap / bound), interval * .9), approach * .9),
      interior,
    );
    if (advance > dt - t) return null;
    if (advance <= 1e-14) throw StateError('unresolved tangency');
    t += advance;
  }
  throw StateError('hinge CCD convergence budget');
}

bool remoteHinge(Ball ball,double ballRadius,Flipper f,{double? horizon}){
 final l=(ball.p-f.pivot).length-f.length-ballRadius-f.radius;
 if(!l.isFinite||l<=1)return false;
 if(horizon==null)return true;
 final bound=ball.v.length+f.length*f.omega.abs(),limit=1.001*bound*horizon;
 return bound.isFinite&&horizon.isFinite&&limit.isFinite&&l>limit;
}
