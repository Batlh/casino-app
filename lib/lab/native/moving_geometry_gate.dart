import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';
import 'plunger.dart';
import 'table_geometry_gate.dart';
import 'timeline_mechanisms.dart';

/// A surface-distance certificate for each pair, over the entire independent
/// coordinate intervals. The lower bound is the minimum among certified
/// leaves, not an assertion about the actual minimum or ball dynamics.
class SweepCertificate {
  final String first, second;
  final double lowerBound, required;
  SweepCertificate(this.first, this.second, this.lowerBound, this.required);
  Map<String, Object> toJson() => {
    'first': first,
    'second': second,
    'primitiveDistanceLowerBoundMm': lowerBound,
    'requiredMm': required,
  };
}

class MovingGeometryReport {
  final GeometryReport stationary;
  final List<GateFinding> movingFindings;
  final List<SweepCertificate> certificates;
  final int nodes;
  MovingGeometryReport(
    this.stationary,
    List<GateFinding> findings,
    List<SweepCertificate> certificates,
    this.nodes,
  ) : movingFindings = List.unmodifiable(findings),
      certificates = List.unmodifiable(certificates);
  bool get accepted => stationary.accepted && movingFindings.isEmpty;
  Map<String, Object?> toJson() => {
    'schema': 2,
    'acceptedGeometry': accepted,
    'dynamicReachability': 'not-assessed',
    'solidVolumeContainment': 'not-assessed-surface-model-only',
    'intendedBallMechanismContacts': 'not-certified',
    'stationary': stationary.toJson(),
    'sweepCertificates': certificates.map((c) => c.toJson()).toList(),
    'nodes': nodes,
    'findings': movingFindings.map((f) => f.toJson()).toList(),
  };
}

/// An actual point, finite segment, or triangular collision surface. Motion
/// is parameterized by a single bounded translation or vertical rotation;
/// a fixed primitive has rate zero. Radius is the sphere/capsule inflation.
class _Primitive {
  final String id;
  final double lo, hi, rate, radius;
  final List<V> Function(double) at;
  _Primitive(this.id, this.lo, this.hi, this.rate, this.radius, this.at);
}

Triangle _tri(List<V> p) => Triangle('distance', p[0], p[1], p[2], 0);
double _pointSegment(V p, V a, V b) {
  final u = b - a;
  final k = u.dot(u);
  return k == 0
      ? (p - a).length
      : (p - a - u * ((p - a).dot(u) / k).clamp(0.0, 1.0)).length;
}

List<(V, V)> _edges(List<V> p) => [(p[0], p[1]), (p[1], p[2]), (p[2], p[0])];

/// Exact finite convex primitive candidates, up to numerical error.
/// Triangle/triangle includes edges of both triangles against opposite face.
double primitiveDistance(List<V> a, List<V> b) {
  if (a.length > b.length) return primitiveDistance(b, a);
  if (a.length == 1 && b.length == 1) return (a.first - b.first).length;
  if (a.length == 1 && b.length == 2) return _pointSegment(a.first, b[0], b[1]);
  if (a.length == 1 && b.length == 3)
    return (a.first - _tri(b).closest(a.first)).length;
  if (a.length == 2 && b.length == 2)
    return segmentDistance(a[0], a[1], b[0], b[1]);
  if (a.length == 2 && b.length == 3)
    return segmentTriangleDistance(a[0], a[1], _tri(b));
  if (a.length == 3 && b.length == 3) {
    final ta = _tri(a), tb = _tri(b);
    return [
      for (final (x, y) in _edges(a)) segmentTriangleDistance(x, y, tb),
      for (final (x, y) in _edges(b)) segmentTriangleDistance(x, y, ta),
    ].reduce(m.min);
  }
  throw ArgumentError('unsupported primitive');
}

const _eps = 1e-6;
bool _bounded(V p) =>
    p.finite && [p.x, p.y, p.z].every((x) => x.abs() <= 100000);
bool _linearOK(PinballPlunger p) =>
    p.min.isFinite &&
    p.max.isFinite &&
    p.min >= -100000 &&
    p.max <= 100000 &&
    p.q.isFinite &&
    p.q >= p.min &&
    p.q <= p.max &&
    p.radius <= 1000 &&
    _bounded(p.origin) &&
    _bounded(p.origin + p.axis * p.min) &&
    _bounded(p.origin + p.axis * p.max);
_Primitive _fixedTriangle(Triangle t) =>
    _Primitive('static:${t.id}', 0, 0, 0, 0, (_) => [t.a, t.b, t.c]);
_Primitive _route(String id, V a, V b, double r) =>
    _Primitive(id, 0, 0, 0, r, (_) => [a, b]);
_Primitive _head(String id, PinballPlunger p) => _Primitive(
  id,
  p.min,
  p.max,
  p.axis.length,
  p.radius,
  (q) => [p.origin + p.axis * q],
);
_Primitive _rail(String id, Triangle t, PinballPlunger p) =>
    _Primitive(id, p.min, p.max, p.axis.length, 0, (q) {
      final o = p.origin + p.axis * q;
      return [t.a + o, t.b + o, t.c + o];
    });
_Primitive _hinge(String id, Flipper h) => _Primitive(
  id,
  h.restAngle,
  h.maxAngle,
  h.length,
  h.radius,
  (q) => [h.pivot, h.tipAt(q)],
);

/// Full-independent-motion surface clearance. Intentional gameplay contact,
/// moving support, interlocks, unmodeled solids and kinematic reachability
/// receive no credit. A moving object crossing an allegedly always-open
/// route fails even if it usually remains at rest.
MovingGeometryReport validateMovingTimelineGeometry(
  TimelineMechanismTable table,
  List<RouteContract> routes, {
  List<BridgeContract> bridges = const [],
  double margin = 1,
  int nodeBudget = 200000,
  int pairBudget = 50000,
  int maxDepth = 40,
}) {
  if (!margin.isFinite ||
      margin < 0 ||
      nodeBudget < 1 ||
      nodeBudget > 1000000 ||
      pairBudget < 1 ||
      pairBudget > 100000 ||
      maxDepth < 1 ||
      maxDepth > 60)
    throw ArgumentError('sweep gate bounds');
  final findings = <GateFinding>[], certs = <SweepCertificate>[];
  int nodes = 0, pairs = 0;
  // Bound the stationary prerequisite before expensive geometric evaluation.
  if (table.scene.surfaces.length > 1000 ||
      table.hinges.any(
        (h) =>
            !h.restAngle.isFinite ||
            !h.maxAngle.isFinite ||
            h.restAngle.abs() > 100 ||
            h.maxAngle.abs() > 100 ||
            h.maxAngle - h.restAngle > 2 * m.pi,
      )) {
    final unsupported = GeometryReport(
      [
        GateFinding(
          'scene',
          'outside-sweep-domain',
          'static faces or hinge angles',
        ),
      ],
      0,
      0,
      0,
    );
    return MovingGeometryReport(unsupported, findings, certs, nodes);
  }
  final stationary = validateGeneratedTable(
    table.scene,
    routes,
    margin: margin,
    bridges: bridges,
    flippers: [
      for (int i = 0; i < table.hinges.length; i++)
        FlipperContract('hinge:$i', table.hinges[i]),
    ],
  );
  MovingGeometryReport report() =>
      MovingGeometryReport(stationary, findings, certs, nodes);
  // A rejected base is never rescued by a subset of moving certificates.
  if (!stationary.accepted) return report();

  final moves = <List<_Primitive>>[],
      fixed = [for (final t in table.scene.surfaces) _fixedTriangle(t)],
      paths = [
        for (final route in routes)
          for (int i = 0; i < route.centers.length - 1; i++)
            _route(
              'route:${route.id}/segment:$i',
              route.centers[i],
              route.centers[i + 1],
              table.scene.radius,
            ),
      ],
      hinges = <List<_Primitive>>[];
  void unsupported(String id, String witness) =>
      findings.add(GateFinding(id, 'outside-sweep-domain', witness));
  for (int i = 0; i < table.plungers.length; i++) {
    final p = table.plungers[i], id = 'plunger:$i';
    if (!_linearOK(p))
      unsupported(id, 'travel bounds');
    else
      moves.add([_head(id, p)]);
  }
  for (int i = 0; i < table.rails.length; i++) {
    final r = table.rails[i], p = r.drive, id = 'rail:$i';
    // The spherical actuator head is not collision geometry for a mesh rail.
    if (!_linearOK(p) ||
        r.shape.surfaces.length > 1000 ||
        r.shape.surfaces.any(
          (t) =>
              t.velocity.length != 0 ||
              ![t.a, t.b, t.c].every(
                (v) =>
                    _bounded(v) &&
                    _bounded(v + p.origin + p.axis * p.min) &&
                    _bounded(v + p.origin + p.axis * p.max),
              ),
        )) {
      unsupported(id, 'triangle/translation bounds');
    } else
      moves.add([for (final t in r.shape.surfaces) _rail('$id/${t.id}', t, p)]);
  }
  for (int i = 0; i < table.hinges.length; i++) {
    final h = table.hinges[i], id = 'hinge:$i';
    if (!_bounded(h.pivot) ||
        !h.angle.isFinite ||
        h.angle < h.restAngle ||
        h.angle > h.maxAngle ||
        h.restAngle.abs() > 100 ||
        h.maxAngle.abs() > 100 ||
        h.maxAngle - h.restAngle > 2 * m.pi ||
        h.length > 100000 ||
        h.radius > 1000)
      unsupported(id, 'angle bounds');
    else
      hinges.add([_hinge(id, h)]);
  }
  if (findings.isNotEmpty) return report();

  bool exhausted = false;
  void pair(_Primitive a, _Primitive b) {
    if (exhausted) return;
    final required = a.radius + b.radius + margin;
    if (++pairs > pairBudget || nodes >= nodeBudget) {
      findings.add(
        GateFinding(a.id, 'sweep-budget-exhausted', b.id, required: required),
      );
      exhausted = true;
      return;
    }
    double? witness;
    double minimum = double.infinity;
    String reason = 'sweep-not-certified';
    bool visit(double al, double ah, double bl, double bh, int depth) {
      if (++nodes > nodeBudget) {
        reason = 'sweep-budget-exhausted';
        return false;
      }
      if (depth > maxDepth) {
        reason = 'sweep-depth-exhausted';
        return false;
      }
      final am = (al + ah) * .5, bm = (bl + bh) * .5;
      final da = a.rate * (ah - al) * .5, db = b.rate * (bh - bl) * .5;
      final d = primitiveDistance(a.at(am), b.at(bm));
      if (!d.isFinite) {
        reason = 'nonfinite-sweep-distance';
        return false;
      }
      final lower = d - da - db - _eps;
      if (lower > required) {
        minimum = m.min(minimum, lower);
        return true;
      }
      // Exact midpoint witness is insufficient to clear the interval, but
      // it can disprove strict clearance. Numerical tangency fails closed.
      if (d <= required + _eps) {
        witness = d;
        reason = 'sweep-clearance-witness';
        return false;
      }
      if (da == 0 && db == 0) return false;
      if (da >= db) {
        if (am == al || am == ah) return false;
        return visit(al, am, bl, bh, depth + 1) &&
            visit(am, ah, bl, bh, depth + 1);
      }
      if (bm == bl || bm == bh) return false;
      return visit(al, ah, bl, bm, depth + 1) &&
          visit(al, ah, bm, bh, depth + 1);
    }

    bool ok = false;
    try {
      ok = visit(a.lo, a.hi, b.lo, b.hi, 0);
    } on ArgumentError {
      reason = 'invalid-sweep-distance';
    } on FormatException {
      reason = 'invalid-sweep-distance';
    }
    if (ok)
      certs.add(SweepCertificate(a.id, b.id, minimum, required));
    else {
      findings.add(
        GateFinding(a.id, reason, b.id, measured: witness, required: required),
      );
      if (nodes >= nodeBudget) exhausted = true;
    }
  }

  void sets(List<_Primitive> a, List<_Primitive> b) {
    for (final x in a) {
      for (final y in b) {
        pair(x, y);
        if (exhausted) return;
      }
    }
  }

  // Static scene and hinge/hinge checked by R22. Include path/hinge too:
  // a declared always-open route cannot silently intersect a hinge stroke.
  for (final h in hinges) {
    sets(paths, h);
  }
  for (int i = 0; i < moves.length; i++) {
    sets(moves[i], fixed);
    sets(moves[i], paths);
    for (final h in hinges) sets(moves[i], h);
    for (int j = i + 1; j < moves.length; j++) sets(moves[i], moves[j]);
    if (exhausted) break;
  }
  return report();
}
