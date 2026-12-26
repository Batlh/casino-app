import 'dart:math' as m;

import 'spatial.dart';
import 'plunger.dart';
import 'mechanic_control.dart';
import 'generalized_manifold.dart';
import 'impact_restitution.dart';

/// Translating rigid mesh, all triangles share one finite-mass rail DOF.
/// Geometry is local at q=0. Control uses existing spring/coil API, but the
/// spherical plunger head is never used as collision geometry.
class MeshRail {
  final Scene shape;
  final PinballPlunger drive;
  MeshRail(this.shape, this.drive) {
    if (shape.surfaces.any((t) => t.velocity.length != 0 || t.friction != 0))
      throw ArgumentError(
        'rail faces must have zero prescribed motion/friction',
      );
  }
  V get offset => drive.center;
}

/// Synthetic faceted annular ring (sloped strike surface). Closed seam uses
/// shared exact vertices; no center disk, no phantom filled hole.
List<Triangle> annularRing(
  String id,
  double inner,
  double outer,
  double zInner,
  double zOuter,
  int segments,
  double rebound,
) {
  if (id.isEmpty ||
      segments < 8 ||
      segments > 128 ||
      ![inner, outer, zInner, zOuter].every((v) => v.isFinite) ||
      inner <= 0 ||
      outer <= inner ||
      zOuter <= zInner)
    throw ArgumentError('invalid annular ring');
  List<V> ring(double r, double z) => [
    for (int i = 0; i < segments; i++)
      V(
        r * m.cos(i * 2 * m.pi / segments),
        r * m.sin(i * 2 * m.pi / segments),
        z,
      ),
  ];
  final a = ring(inner, zInner), b = ring(outer, zOuter);
  return [
    for (int i = 0; i < segments; i++) ...[
      Triangle(
        '$id-${2 * i}',
        a[i],
        b[i],
        b[(i + 1) % segments],
        rebound,
        partId: id,
      ),
      Triangle(
        '$id-${2 * i + 1}',
        a[i],
        b[(i + 1) % segments],
        a[(i + 1) % segments],
        rebound,
        partId: id,
      ),
    ],
  ];
}

/// Thin stationary cylindrical skirt switch, open top and bottom.
/// Contact is actual collision with the side/edge, never a distance trigger.
List<Triangle> skirt(
  String id,
  double r,
  double z0,
  double z1,
  int n,
  double rebound,
) {
  if (id.isEmpty ||
      n < 8 ||
      n > 128 ||
      ![r, z0, z1].every((x) => x.isFinite) ||
      r <= 0 ||
      z1 <= z0)
    throw ArgumentError('invalid skirt');
  final a = [
    for (int i = 0; i < n; i++)
      V(r * m.cos(i * 2 * m.pi / n), r * m.sin(i * 2 * m.pi / n), z0),
  ];
  final b = [for (final p in a) V(p.x, p.y, z1)];
  return [
    for (int i = 0; i < n; i++) ...[
      Triangle(
        '$id-${2 * i}',
        a[i],
        a[(i + 1) % n],
        b[(i + 1) % n],
        rebound,
        partId: id,
      ),
      Triangle(
        '$id-${2 * i + 1}',
        a[i],
        b[(i + 1) % n],
        b[i],
        rebound,
        partId: id,
      ),
    ],
  ];
}

/// Triangle belt envelope (three vertical faces), not a capsule or line.
/// Synthetic rigid translating rubber approximation; no elastic deformation.
List<Triangle> triangularBelt(
  String id,
  List<V> corners,
  double height,
  double rebound,
) {
  if (id.isEmpty ||
      corners.length != 3 ||
      !height.isFinite ||
      height <= 0 ||
      corners.any((p) => !p.finite || p.z != corners.first.z) ||
      (corners[1] - corners[0]).cross(corners[2] - corners[0]).length < 1e-8)
    throw ArgumentError('invalid triangular belt');
  final b = [for (final p in corners) p + V(0, 0, height)];
  return [
    for (int i = 0; i < 3; i++) ...[
      Triangle(
        '$id-${2 * i}',
        corners[i],
        corners[(i + 1) % 3],
        b[(i + 1) % 3],
        rebound,
        partId: id,
      ),
      Triangle(
        '$id-${2 * i + 1}',
        corners[i],
        b[(i + 1) % 3],
        b[i],
        rebound,
        partId: id,
      ),
    ],
  ];
}

class _Contact {
  final int rail; // -1 = static
  final Triangle face;
  final V n;
  _Contact(this.rail, this.face, this.n);
}

/// One ball, static scene and several finite-mass translating mesh mechanisms,
/// shared event clock and passive generalized contact law. No sphere proxy,
/// no direct ball impulse from the controller, no position correction.
class ShapedMechanismTable {
  final Scene scene;
  final Ball ball;
  final List<MeshRail> rails;
  final MechanicControl control;
  final V gravity;
  late final List<PinballPlunger> drives;
  double time = 0;
  bool failed = false;
  final List<String> contacts = [];
  ShapedMechanismTable(
    this.scene,
    this.ball,
    List<MeshRail> rails,
    this.control, {
    this.gravity = const V(0, 0, -9810),
  }) : rails = List.unmodifiable(rails) {
    if (!gravity.finite ||
        !ball.p.finite ||
        !ball.v.finite ||
        scene.surfaces.any((f) => f.friction != 0 || f.velocity.length != 0) ||
        rails.any((r) => r.shape.radius != scene.radius) ||
        rails.map((r) => r.drive).toSet().length != rails.length)
      throw ArgumentError('unsupported shaped table');
    drives = List.unmodifiable(rails.map((r) => r.drive));
    for (final (i, s, o) in models) {
      for (final f in s.surfaces) {
        if ((ball.p - o - f.closest(ball.p - o)).length < scene.radius - 1e-7)
          throw ArgumentError('overlapping spawn: $i ${f.id}');
      }
    }
  }
  Iterable<(int, Scene, V)> get models sync* {
    yield (-1, scene, const V(0, 0, 0));
    for (int i = 0; i < rails.length; i++)
      yield (i, rails[i].shape, rails[i].offset);
  }

  V velocity(int i) => i < 0 ? const V(0, 0, 0) : drives[i].velocity;
  void step(double dt) {
    if (failed) throw StateError('restart failed shaped table');
    if (!dt.isFinite || dt <= 0 || dt > .002) throw ArgumentError('tick <=2ms');
    try {
      _step(dt);
    } catch (_) {
      failed = true;
      rethrow;
    }
  }

  void _step(double dt) {
    control.beginTick(time, dt, [], drives);
    ball.v = ball.v + gravity * dt;
    for (final p in drives) p.accelerate(dt);
    var remaining = dt;
    for (int event = 0; event < 64; event++) {
      if (remaining < 1e-12) {
        time += remaining;
        return;
      }
      var horizon = remaining;
      for (final p in drives) horizon = m.min(horizon, p.untilStop);
      if (horizon <= 0) throw StateError('rail stop unresolved');
      var travel = horizon;
      bool hit = false;
      for (final (i, s, o) in models) {
        for (final f in s.surfaces) {
          final h = s.sweep(ball.p - o, (ball.v - velocity(i)) * horizon, f);
          if (h != null && h.t * horizon <= travel) {
            travel = h.t * horizon;
            hit = true;
          }
        }
      }
      ball.p = ball.p + ball.v * travel;
      for (final p in drives) p.advance(travel);
      time += travel;
      remaining -= travel;
      if (!hit) continue;
      final hits = <_Contact>[];
      final observed = <String>{};
      for (final (i, s, o) in models) {
        final local = ball.p - o;
        for (final f in s.surfaces) {
          final foot = f.closest(local), delta = local - foot;
          if (delta.length == 0 || (delta.length - scene.radius).abs() > 1e-6)
            continue;
          if (!s.activeFeature(f, foot) && delta.cross(f.normal).length > 1e-6)
            continue;
          final n = delta.unit;
          if ((ball.v - velocity(i)).dot(n) < -1e-7)
            observed.add(i < 0 ? 'mesh:${f.partId}' : 'rail:$i:${f.partId}');
          final old = hits.indexWhere(
            (h) => h.rail == i && (h.n - n).length < 1e-8,
          );
          if (old < 0)
            hits.add(_Contact(i, f, n));
          else if (f.rebound < hits[old].face.rebound)
            hits[old] = _Contact(i, f, n);
        }
      }
      if (observed.isEmpty) {
        if (travel <= 1e-12) throw StateError('unresolved zero-time contact');
        continue; // at exact stop the relative motion can cease
      }
      final cs = <NormalConstraint>[];
      for (final h in hits) {
        final jac = [...h.n.list, ...List.filled(drives.length, 0.0)];
        if (h.rail >= 0) jac[3 + h.rail] = -h.n.dot(drives[h.rail].axis);
        cs.add(NormalConstraint(jac, h.face.rebound));
      }
      for (int i = 0; i < drives.length; i++) {
        final p = drives[i];
        if (p.q <= p.min || p.q >= p.max) {
          final j = List.filled(3 + drives.length, 0.0);
          j[3 + i] = p.q <= p.min ? 1 : -1;
          cs.add(NormalConstraint(j, 0, mechanicalStop: true));
        }
      }
      if (cs.length > 10) throw StateError('shaped contact manifold budget');
      final out = resolveImpactTargets(
        [...ball.v.list, ...drives.map((p) => p.speed)],
        [ball.mass, ball.mass, ball.mass, ...drives.map((p) => p.mass)],
        cs,
      );
      ball.v = V(out[0], out[1], out[2]);
      for (int i = 0; i < drives.length; i++) {
        drives[i].speed = out[3 + i];
        drives[i].clampStop();
      }
      final ordered = observed.toList()..sort();
      for (final id in ordered) {
        contacts.add(id);
        control.observe(id, time);
      }
    }
    throw StateError('shaped table event budget exhausted');
  }
}
