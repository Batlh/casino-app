import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';
import 'geometry_gate.dart';
import 'sweep_gate.dart';
import 'timeline_mechanisms.dart';

class GateFinding {
  final String subject, code, witness;
  final double? measured, required;
  GateFinding(
    this.subject,
    this.code,
    this.witness, {
    this.measured,
    this.required,
  });
  Map<String, Object?> toJson() => {
    'subject': subject,
    'code': code,
    'witness': witness,
    if (measured != null) 'measuredMm': measured,
    if (required != null) 'requiredMm': required,
  };
  @override
  String toString() => toJson().toString();
}

class GeometryReport {
  final List<GateFinding> findings;
  final int certifiedSegments, certifiedFlippers, certifiedBridges;
  GeometryReport(
    List<GateFinding> f,
    this.certifiedSegments,
    this.certifiedFlippers,
    this.certifiedBridges,
  ) : findings = List.unmodifiable(f);
  bool get accepted => findings.isEmpty;
  Map<String, Object?> toJson() => {
    'schema': 1,
    'acceptedGeometry': accepted,
    'dynamicReachability': 'not-assessed',
    'certifiedSegments': certifiedSegments,
    'certifiedFlippers': certifiedFlippers,
    'certifiedBridges': certifiedBridges,
    'findings': findings.map((f) => f.toJson()).toList(),
  };
}

class RouteContract {
  final String id;
  final List<V> centers;
  final List<Set<String>> supportParts;
  final double maxGrade, maxTurn;
  final bool ramp;
  RouteContract(
    this.id,
    List<V> centers,
    List<Set<String>> parts, {
    this.maxGrade = 45,
    this.maxTurn = 45,
    this.ramp = false,
  }) : centers = List.unmodifiable(centers),
       supportParts = List.unmodifiable(parts.map(Set<String>.unmodifiable)) {
    if (id.isEmpty ||
        centers.length < 2 ||
        centers.length > 1000 ||
        parts.length != centers.length - 1 ||
        parts.any((p) => p.isEmpty) ||
        centers.any((p) => !p.finite) ||
        !maxGrade.isFinite ||
        maxGrade <= 0 ||
        maxGrade >= 90 ||
        !maxTurn.isFinite ||
        maxTurn <= 0 ||
        maxTurn > 180 ||
        ramp && centers.length < 4)
      throw ArgumentError('route');
  }
}

class BridgeContract {
  final String id, lower, upper;
  final int lowerWaypoint, upperWaypoint;
  BridgeContract(
    this.id,
    this.lower,
    this.lowerWaypoint,
    this.upper,
    this.upperWaypoint,
  ) {
    if (id.isEmpty ||
        lower.isEmpty ||
        upper.isEmpty ||
        lower == upper ||
        lowerWaypoint < 0 ||
        upperWaypoint < 0)
      throw ArgumentError('bridge');
  }
}

class FlipperContract {
  final String id;
  final Flipper flipper;
  FlipperContract(this.id, this.flipper) {
    if (id.isEmpty) throw ArgumentError('flipper ID');
  }
}

double _ps(V p, V a, V b) {
  final d = b - a, k = d.dot(d);
  return k == 0
      ? (p - a).length
      : (p - a - d * ((p - a).dot(d) / k).clamp(0.0, 1.0)).length;
}

/// Boundary and stationary interior minima of two finite segments.
double segmentDistance(V a, V b, V c, V d) {
  final u = b - a, v = d - c, w = c - a, cross = u.cross(v);
  var best = [
    _ps(a, c, d),
    _ps(b, c, d),
    _ps(c, a, b),
    _ps(d, a, b),
  ].reduce(m.min);
  final det = cross.dot(cross);
  if (det > 0) {
    final s = w.cross(v).dot(cross) / det, t = w.cross(u).dot(cross) / det;
    if (s >= 0 && s <= 1 && t >= 0 && t <= 1)
      best = m.min(best, (a + u * s - c - v * t).length);
  }
  return best;
}

/// Closest candidates: face intersection, endpoint/face, segment/edge.
double segmentTriangleDistance(V a, V b, Triangle t) {
  final delta = b - a, n = t.normal, den = delta.dot(n);
  if (den != 0) {
    final q = (t.a - a).dot(n) / den;
    if (q >= 0 && q <= 1) {
      final p = a + delta * q;
      if ((p - t.closest(p)).length < 1e-8) return 0;
    }
  }
  return [
    (a - t.closest(a)).length,
    (b - t.closest(b)).length,
    segmentDistance(a, b, t.a, t.b),
    segmentDistance(a, b, t.b, t.c),
    segmentDistance(a, b, t.c, t.a),
  ].reduce(m.min);
}

/// Static geometric certificate only. Dynamic reachability is never inferred.
GeometryReport validateGeneratedTable(
  Scene scene,
  List<RouteContract> routes, {
  List<FlipperContract> flippers = const [],
  List<BridgeContract> bridges = const [],
  double margin = 1,
  double supportTol = .25,
  int supportBudget = 200000,
  double minSupportUp = .2,
}) {
  if (!margin.isFinite ||
      margin < 0 ||
      !supportTol.isFinite ||
      supportTol <= 0 ||
      supportTol > scene.radius ||
      supportBudget < 1 ||
      supportBudget > 1000000 ||
      !minSupportUp.isFinite ||
      minSupportUp <= 0 ||
      minSupportUp > 1 ||
      routes.isEmpty ||
      routes.length > 100 ||
      flippers.length > 32 ||
      bridges.length > 100)
    throw ArgumentError('gate');
  final findings = <GateFinding>[],
      road = <String, RouteContract>{},
      cert = <String, bool>{};
  int segments = 0, swings = 0, crossings = 0, nodes = 0;
  final r = scene.radius;
  final moving = scene.surfaces.where((t) => t.velocity.length != 0).toList();
  if (moving.isNotEmpty)
    return GeometryReport(
      [GateFinding('scene', 'moving-surface-not-certified', moving.first.id)],
      0,
      0,
      0,
    );
  bool bounded(V p) =>
      p.finite && [p.x, p.y, p.z].every((x) => x.abs() <= 100000);
  if (r > 1000 ||
      scene.surfaces.any((t) => ![t.a, t.b, t.c].every(bounded)) ||
      routes.any((q) => q.centers.any((p) => !bounded(p))) ||
      flippers.any(
        (q) =>
            !bounded(q.flipper.pivot) ||
            q.flipper.length > 100000 ||
            q.flipper.radius > 1000,
      ))
    return GeometryReport(
      [GateFinding('scene', 'outside-numeric-domain', 'finite mm scale')],
      0,
      0,
      0,
    );
  const eps = 1e-7;
  double degrees(double a) => a * 180 / m.pi;
  bool supportCover(V a, V b, List<Triangle> faces, int depth) {
    if (++nodes > supportBudget || depth > 24) return false;
    final mid = (a + b) * .5, half = (b - a).length * .5;
    // One witness point must lie underneath every center in the interval;
    // distance to this fixed witness is bounded by the triangle inequality.
    for (final t in faces) {
      final q = t.closest(mid);
      if (t.normal.z.abs() >= minSupportUp &&
          q.z < m.min(a.z, b.z) - eps &&
          (mid - q).length + half <= r + supportTol - eps)
        return true;
    }
    if (!faces.any((t) {
      final q = t.closest(mid);
      return t.normal.z.abs() >= minSupportUp &&
          q.z < mid.z - eps &&
          (mid - q).length <= r + supportTol - eps;
    }))
      return false;
    return supportCover(a, mid, faces, depth + 1) &&
        supportCover(mid, b, faces, depth + 1);
  }

  for (final route in routes) {
    if (road.containsKey(route.id)) {
      findings.add(GateFinding(route.id, 'duplicate-route', 'ID'));
      cert[route.id] = false;
      continue;
    }
    road[route.id] = route;
    bool valid = true;
    final allContactParts = route.supportParts.expand((p) => p).toSet();
    for (int i = 0; i < route.centers.length - 1; i++) {
      final a = route.centers[i],
          b = route.centers[i + 1],
          delta = b - a,
          subject = '${route.id}/segment:$i';
      bool ok = true;
      if (delta.length <= 1e-8) {
        findings.add(GateFinding(subject, 'zero-length', 'waypoints'));
        valid = false;
        continue;
      }
      if (degrees(m.atan2(delta.z.abs(), V(delta.x, delta.y, 0).length)) >
          route.maxGrade + 1e-9) {
        findings.add(GateFinding(subject, 'grade-limit', 'route degrees'));
        ok = false;
      }
      if (i > 0) {
        final prev = a - route.centers[i - 1];
        if (prev.length > 1e-8 &&
            degrees(m.acos((prev.unit.dot(delta.unit)).clamp(-1.0, 1.0))) >
                route.maxTurn + 1e-9) {
          findings.add(
            GateFinding(subject, 'turn-limit', 'waypoint tangent degrees'),
          );
          ok = false;
        }
      }
      final parts = route.supportParts[i],
          faces = scene.surfaces
              .where((t) => parts.contains(t.partId))
              .toList();
      final actual = faces.map((t) => t.partId).toSet();
      if (!actual.containsAll(parts)) {
        findings.add(
          GateFinding(
            subject,
            'unknown-support-part',
            parts.difference(actual).join(','),
          ),
        );
        ok = false;
      }
      for (final t in scene.surfaces) {
        void piece(V p, V q, bool intended) {
          final need = r + (intended ? 0 : margin),
              dist = segmentTriangleDistance(p, q, t);
          if (!dist.isFinite ||
              dist < (intended ? need - eps : need + eps) ||
              (!intended &&
                  !certifyStraightClearance(
                    p,
                    q,
                    [t],
                    r,
                    margin: margin,
                    maxNodes: 8192,
                  ))) {
            findings.add(
              GateFinding(
                subject,
                intended
                    ? 'support-penetration'
                    : 'ball-clearance-not-certified',
                t.id,
                measured: dist.isFinite ? dist : null,
                required: need,
              ),
            );
            ok = false;
          }
        }

        final n = t.normal;
        if (!allContactParts.contains(t.partId) || n.z.abs() < minSupportUp) {
          piece(a, b, false);
          continue;
        }
        // Only the plane's actual UPWARD side earns support tangency.
        final up = n.z < 0 ? n * (-1) : n,
            d0 = (a - t.a).dot(up),
            d1 = (b - t.a).dot(up);
        if (d0 >= 0 && d1 >= 0)
          piece(a, b, true);
        else if (d0 <= 0 && d1 <= 0)
          piece(a, b, false);
        else {
          final cut = a + (b - a) * (d0 / (d0 - d1));
          piece(a, cut, d0 > 0);
          piece(cut, b, d1 > 0);
        }
      }
      if (!supportCover(a, b, faces, 0)) {
        findings.add(
          GateFinding(subject, 'support-gap-or-budget', parts.join(',')),
        );
        ok = false;
      }
      if (ok)
        segments++;
      else
        valid = false;
    }
    if (route.ramp) {
      final first = route.supportParts.first,
          last = route.supportParts.last,
          middle = route.supportParts.sublist(1, route.supportParts.length - 1);
      if (first.intersection(last).isNotEmpty ||
          !middle.any((x) => x.difference(first.union(last)).isNotEmpty)) {
        findings.add(
          GateFinding(
            route.id,
            'ramp-transition-parts',
            'entry/slope/exit distinct',
          ),
        );
        valid = false;
      }
    }
    cert[route.id] = valid;
  }
  final seenFlippers = <String>{};
  for (final f in flippers) {
    if (!seenFlippers.add(f.id)) {
      findings.add(GateFinding(f.id, 'duplicate-flipper', 'ID'));
      continue;
    }
    bool ok = true;
    for (final t in scene.surfaces) {
      if (!certifyFlipperSweep(f.flipper, [t], margin: margin)) {
        findings.add(
          GateFinding(
            f.id,
            'flipper-sweep-not-certified',
            t.id,
            required: f.flipper.radius + margin,
          ),
        );
        ok = false;
      }
    }
    if (ok) swings++;
  }
  // Independent joint swept volumes: conservative radii inflated by both
  // angular interval half widths, recursively split the larger uncertainty.
  for (int i = 0; i < flippers.length; i++) {
    for (int j = i + 1; j < flippers.length; j++) {
      final a = flippers[i],
          b = flippers[j],
          fa = a.flipper,
          fb = b.flipper,
          need = fa.radius + fb.radius + margin;
      int pairNodes = 0;
      double? witness;
      bool pair(double alo, double ahi, double blo, double bhi, int depth) {
        if (++pairNodes > 20000 || depth > 28) return false;
        final am = (alo + ahi) * .5,
            bm = (blo + bhi) * .5,
            da = fa.length * (ahi - alo) * .5,
            db = fb.length * (bhi - blo) * .5;
        final d = segmentDistance(
          fa.pivot,
          fa.tipAt(am),
          fb.pivot,
          fb.tipAt(bm),
        );
        if (!d.isFinite) return false;
        if (d - da - db >= need + eps) return true;
        if (d < need + eps) {
          witness = d;
          return false;
        }
        if (da >= db)
          return pair(alo, am, blo, bhi, depth + 1) &&
              pair(am, ahi, blo, bhi, depth + 1);
        return pair(alo, ahi, blo, bm, depth + 1) &&
            pair(alo, ahi, bm, bhi, depth + 1);
      }

      if (!pair(fa.restAngle, fa.maxAngle, fb.restAngle, fb.maxAngle, 0))
        findings.add(
          GateFinding(
            a.id,
            'flipper-pair-sweep-not-certified',
            b.id,
            measured: witness,
            required: need,
          ),
        );
    }
  }
  final seenBridges = <String>{};
  for (final b in bridges) {
    final lo = road[b.lower], hi = road[b.upper];
    if (!seenBridges.add(b.id) ||
        lo == null ||
        hi == null ||
        b.lowerWaypoint >= lo.centers.length ||
        b.upperWaypoint >= hi.centers.length) {
      findings.add(
        GateFinding(b.id, 'invalid-bridge-reference', 'route/waypoint ID'),
      );
      continue;
    }
    final a = lo.centers[b.lowerWaypoint],
        c = hi.centers[b.upperWaypoint],
        sep = c.z - a.z;
    if (V(a.x - c.x, a.y - c.y, 0).length > eps ||
        sep < 2 * r + margin + eps ||
        cert[b.lower] != true ||
        cert[b.upper] != true) {
      findings.add(
        GateFinding(
          b.id,
          'bridge-separation-or-route-not-certified',
          '${b.lower} -> ${b.upper}',
          measured: sep,
          required: 2 * r + margin,
        ),
      );
      continue;
    }
    crossings++;
  }
  return GeometryReport(findings, segments, swings, crossings);
}

/// Actual R21 static geometry + real hinges. Moving parts explicitly fail closed.
GeometryReport validateTimelineGeometry(
  TimelineMechanismTable table,
  List<RouteContract> routes, {
  List<BridgeContract> bridges = const [],
  double margin = 1,
}) {
  final report = validateGeneratedTable(
    table.scene,
    routes,
    bridges: bridges,
    margin: margin,
    flippers: [
      for (int i = 0; i < table.hinges.length; i++)
        FlipperContract('hinge:$i', table.hinges[i]),
    ],
  );
  return GeometryReport(
    [
      ...report.findings,
      for (int i = 0; i < table.rails.length; i++)
        GateFinding(
          'rail:$i',
          'moving-mechanism-not-certified',
          'rail travel volume',
        ),
      for (int i = 0; i < table.plungers.length; i++)
        GateFinding(
          'plunger:$i',
          'moving-mechanism-not-certified',
          'plunger travel volume',
        ),
    ],
    report.certifiedSegments,
    report.certifiedFlippers,
    report.certifiedBridges,
  );
}
