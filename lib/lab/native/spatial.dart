import 'dart:math' as m;
import 'dart:convert';

/// SI-like millimetres, seconds, mm/s. Z is vertical, gravity globally vertical.
class V {
  final double x, y, z;
  const V(this.x, this.y, this.z);
  V operator +(V b) => V(x + b.x, y + b.y, z + b.z);
  V operator -(V b) => V(x - b.x, y - b.y, z - b.z);
  V operator *(double k) => V(x * k, y * k, z * k);
  double dot(V b) => x * b.x + y * b.y + z * b.z;
  V cross(V b) => V(y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x);
  double get length => m.sqrt(dot(this));
  V get unit => this * (1 / length);
  bool get finite => x.isFinite && y.isFinite && z.isFinite;
  List<double> get list => [x, y, z];
  static V read(dynamic v) {
    if (v is! List || v.length != 3 || v.any((a) => a is! num))
      throw FormatException('vector');
    final r = V(
      (v[0] as num).toDouble(),
      (v[1] as num).toDouble(),
      (v[2] as num).toDouble(),
    );
    if (!r.finite) throw FormatException('nonfinite');
    return r;
  }
}

class Triangle {
  final String id;
  final String partId;
  final V a, b, c;
  final double rebound, friction;
  final V velocity;
  Triangle(
    this.id,
    this.a,
    this.b,
    this.c,
    this.rebound, {
    this.friction = 0,
    this.velocity = const V(0, 0, 0),
    String? partId,
  }) : partId = partId ?? id {
    if (id.isEmpty ||
        this.partId.isEmpty ||
        !a.finite ||
        !b.finite ||
        !c.finite ||
        (b - a).cross(c - a).length < 1e-8 ||
        !rebound.isFinite ||
        rebound < 0 ||
        rebound > 1 ||
        !friction.isFinite ||
        friction < 0 ||
        friction > 2 ||
        !velocity.finite)
      throw FormatException('bad triangle $id');
  }
  V get normal => (b - a).cross(c - a).unit;
  // Ericson-style Voronoi region closest point, including boundaries.
  V closest(V p) {
    final ab = b - a, ac = c - a, ap = p - a;
    final d1 = ab.dot(ap), d2 = ac.dot(ap);
    if (d1 <= 0 && d2 <= 0) return a;
    final bp = p - b, d3 = ab.dot(bp), d4 = ac.dot(bp);
    if (d3 >= 0 && d4 <= d3) return b;
    final vc = d1 * d4 - d3 * d2;
    if (vc <= 0 && d1 >= 0 && d3 <= 0) return a + ab * (d1 / (d1 - d3));
    final cp = p - c, d5 = ab.dot(cp), d6 = ac.dot(cp);
    if (d6 >= 0 && d5 <= d6) return c;
    final vb = d5 * d2 - d1 * d6;
    if (vb <= 0 && d2 >= 0 && d6 <= 0) return a + ac * (d2 / (d2 - d6));
    final va = d3 * d6 - d5 * d4;
    if (va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0)
      return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)));
    final inv = 1 / (va + vb + vc);
    return a + ab * (vb * inv) + ac * (vc * inv);
  }
}

class Hit {
  final double t;
  final V normal;
  final Triangle surface;
  Hit(this.t, this.normal, this.surface);
}

class _FeatureAvailability {
  final List<bool> vertices, edges;
  _FeatureAvailability(this.vertices,this.edges);
}
class Scene {
  // Profile counters only, written after full replay by separate wrapper.
  static int featureCalls=0, featureCacheHits=0, featureCacheMisses=0,
      featureVertexMatches=0, featureEdgeMatches=0, featureInteriorMatches=0,
      featurePreparedTriangles=0;
  final _featureAvailability=<Triangle,_FeatureAvailability>{};
  final double radius;
  final List<Triangle> surfaces;
  final Set<String> _internalEdges = {};
  final Set<String> _internalVertices = {};
  static String pointKey(V p) =>
      [p.x, p.y, p.z].map((v) => v == 0 ? '0' : v.toString()).join(',');
  static String edgeKey(V a, V b) {
    final keys = [pointKey(a), pointKey(b)]..sort();
    return keys.join('|');
  }

  String faceEdge(Triangle t, V a, V b) => '${t.id}:${edgeKey(a, b)}';
  String faceVertex(Triangle t, V p) => '${t.id}:${pointKey(p)}';
  List<(V, V, V)> edges(Triangle t) => [
    (t.a, t.b, t.c),
    (t.b, t.c, t.a),
    (t.c, t.a, t.b),
  ];
  void _buildAdjacency() {
    final byEdge = <String, List<(Triangle, V, V, V)>>{};
    final byVertex = <String, List<(Triangle, V)>>{};
    for (final t in surfaces) {
      for (final p in [t.a, t.b, t.c]) {
        byVertex.putIfAbsent(pointKey(p), () => []).add((t, p));
      }
      for (final e in edges(t)) {
        byEdge.putIfAbsent(edgeKey(e.$1, e.$2), () => []).add((
          t,
          e.$1,
          e.$2,
          e.$3,
        ));
      }
    }
    for (final pair in byEdge.values) {
      if (pair.length != 2) continue; // nonmanifold remains collidable
      final x = pair[0], y = pair[1];
      final a = x.$2, b = x.$3;
      final edge = b - a, axis = edge.unit;
      final n = x.$1.normal;
      if (n.cross(y.$1.normal).length > 1e-10 || (y.$4 - a).dot(n).abs() > 1e-7)
        continue;
      // Shared edge must have opposite interior half-planes (no overlapping face).
      final side = axis.cross(n);
      if ((x.$4 - a).dot(side) * (y.$4 - a).dot(side) >= 0) continue;
      if ((x.$1.velocity - y.$1.velocity).length > 0) continue;
      _internalEdges.add(faceEdge(x.$1, a, b));
      _internalEdges.add(faceEdge(y.$1, a, b));
    }
    // An interior vertex is inactive iff every incident edge is inactive.
    // Outer boundary, material seam, genuine lip and nonmanifold nodes stay.
    for (final fan in byVertex.values) {
      if (fan.every(
        (v) => edges(v.$1)
            .where(
              (e) =>
                  pointKey(e.$1) == pointKey(v.$2) ||
                  pointKey(e.$2) == pointKey(v.$2),
            )
            .every((e) => _internalEdges.contains(faceEdge(v.$1, e.$1, e.$2))),
      )) {
        for (final v in fan) _internalVertices.add(faceVertex(v.$1, v.$2));
      }
    }
  }

  bool activeFeature(Triangle tri, V p) {
    featureCalls++;
    final cache=_featureAvailability[tri];
    if(cache==null) {featureCacheMisses++;} else {featureCacheHits++;}
    final vertices=[tri.a,tri.b,tri.c];
    for(var i=0;i<vertices.length;i++){
      final vertex=vertices[i];
      if ((p - vertex).length < 1e-7){
        featureVertexMatches++;
        return cache==null?!_internalVertices.contains(faceVertex(tri,vertex)):cache.vertices[i];
      }
    }
    final es=edges(tri);
    for(var i=0;i<es.length;i++){
      final e=es[i];
      final v = e.$2 - e.$1;
      final t = (p - e.$1).dot(v) / v.dot(v);
      if (t >= 0 && t <= 1 && (p - (e.$1 + v * t)).length < 1e-7){
        featureEdgeMatches++;
        return cache==null?!_internalEdges.contains(faceEdge(tri,e.$1,e.$2)):cache.edges[i];
      }
    }
    featureInteriorMatches++;
    return true;
  }

  Scene(this.radius, List<Triangle> items)
    : surfaces = List.unmodifiable(items) {
    if (!radius.isFinite ||
        radius <= 0 ||
        surfaces.isEmpty ||
        surfaces.map((t) => t.id).toSet().length != surfaces.length)
      throw FormatException('bad scene');
    _buildAdjacency();
    for(final tri in surfaces){
      _featureAvailability[tri]=_FeatureAvailability(
        [for(final p in [tri.a,tri.b,tri.c]) !_internalVertices.contains(faceVertex(tri,p))],
        [for(final e in edges(tri)) !_internalEdges.contains(faceEdge(tri,e.$1,e.$2))]);
      featurePreparedTriangles++;
    }
  }
  factory Scene.parse(String json) {
    final s = jsonDecode(json);
    if (s['schema'] != 1 ||
        s['units'] != 'mm-s' ||
        s['surfaces'] is! List ||
        s['ballRadius'] is! num)
      throw FormatException('schema');
    final scene = Scene((s['ballRadius'] as num).toDouble(), [
      for (final t in s['surfaces'])
        Triangle(
          t['id'] as String,
          V.read(t['a']),
          V.read(t['b']),
          V.read(t['c']),
          (t['rebound'] as num).toDouble(),
          partId: t['partId'] as String?,
          friction: (t['friction'] as num? ?? 0).toDouble(),
          velocity: t.containsKey('velocity')
              ? V.read(t['velocity'])
              : const V(0, 0, 0),
        ),
    ]);
    if (s['crossings'] is! List) throw FormatException('crossings required');
    for (final crossing in s['crossings']) {
      final center = V.read(crossing['center']);
      double deck(dynamic ids) {
        if (ids is! List || ids.isEmpty || ids.toSet().length != ids.length)
          throw FormatException('invalid deck ids');
        final faces = ids
            .map(
              (id) => scene.surfaces.singleWhere(
                (f) => f.id == id,
                orElse: () => throw FormatException('unknown deck $id'),
              ),
            )
            .toList();
        final z = faces.first.a.z;
        if (faces.any((f) => f.velocity.length != 0))
          throw FormatException('moving deck cannot certify crossing');
        for (final f in faces) {
          if ([f.a, f.b, f.c].any((p) => (p.z - z).abs() > 1e-7))
            throw FormatException('nonhorizontal deck');
        }
        final p = V(center.x, center.y, z);
        if (!faces.any((f) => (f.closest(p) - p).length < 1e-7))
          throw FormatException('crossing outside deck');
        return z;
      }

      requireStackClearance(
        deck(crossing['lower']),
        deck(crossing['upper']),
        scene.radius,
        (crossing['margin'] as num).toDouble(),
      );
    }
    return scene;
  }
  // Exact swept sphere against the face, finite edge cylinders and vertex spheres.
  // Choose earliest entering contact; tangent contacts do not inject energy.
  Hit? sweep(V p, V delta, Triangle tri) {
    final offset = p - tri.closest(p);
    final dist = offset.length;
    if (dist < radius - 1e-5) throw StateError('overlap ${tri.id}');
    if (delta.length == 0) return null;
    Hit? best;
    void candidate(double t, V normal) {
      if (t >= -1e-10 && t <= 1 && normal.finite && delta.dot(normal) < -1e-9) {
        final q = m.max(0.0, t);
        if (best == null || q < best!.t) best = Hit(q, normal, tri);
      }
    }

    final n = tri.normal;
    if (dist <= radius + 1e-7 && dist > 0) {
      final nearest = tri.closest(p);
      if (activeFeature(tri, nearest))
        candidate(0, offset.unit);
      else if (offset.cross(n).length < 1e-7)
        candidate(0, n * (offset.dot(n) >= 0 ? 1 : -1));
    }
    final pn = (p - tri.a).dot(n), dn = delta.dot(n);
    if (dn.abs() > 1e-12) {
      for (final sign in [-1.0, 1.0]) {
        final t = (sign * radius - pn) / dn;
        if (t < 0 || t > 1) continue;
        final center = p + delta * t;
        final foot = center - n * (sign * radius);
        if ((foot - tri.closest(foot)).length < 1e-7) candidate(t, n * sign);
      }
    }
    List<double> roots(V q, V d) {
      final a = d.dot(d), b = 2 * q.dot(d), c = q.dot(q) - radius * radius;
      if (a < 1e-20) return [];
      final disc = b * b - 4 * a * c;
      if (disc < 0) return [];
      final root = m.sqrt(disc);
      return [(-b - root) / (2 * a), (-b + root) / (2 * a)];
    }

    for (final vertex in [tri.a, tri.b, tri.c]) {
      if (_internalVertices.contains(faceVertex(tri, vertex))) continue;
      for (final t in roots(p - vertex, delta)) {
        if (t < 0 || t > 1) continue;
        candidate(t, (p + delta * t - vertex).unit);
      }
    }
    for (final pair in [(tri.a, tri.b), (tri.b, tri.c), (tri.c, tri.a)]) {
      final origin = pair.$1;
      if (_internalEdges.contains(faceEdge(tri, origin, pair.$2))) continue;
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
}

class Ball {
  V p, v, omega;
  final double mass;
  Ball(this.p, this.v, {this.omega = const V(0, 0, 0), this.mass = 0.080}) {
    if (!mass.isFinite || mass <= 0 || !omega.finite)
      throw FormatException('invalid ball');
  }
  double inertia(double radius) => 0.4 * mass * radius * radius;
  double energy(double radius) =>
      0.5 * mass * v.dot(v) + 0.5 * inertia(radius) * omega.dot(omega);
  V contactVelocity(V normal, double radius) =>
      v + omega.cross(normal * (-radius));
}

/// Impulse response for a solid sphere and an infinite-mass prescribed surface.
/// Normal points toward centre of sphere. Coulomb friction limited by actual
/// normal impulse; static/dynamic switch uses the impulse needed to stop slip.
void applyContact(Ball ball, double radius, V n, Triangle surface) {
  final arm = n * (-radius);
  final relative = ball.contactVelocity(n, radius) - surface.velocity;
  final vn = relative.dot(n);
  if (vn >= 0) return;
  final normalImpulse = -(1 + surface.rebound) * ball.mass * vn;
  final tangent = relative - n * vn;
  final speed = tangent.length;
  final inertia = ball.inertia(radius);
  final effectiveMass = 1 / (1 / ball.mass + radius * radius / inertia);
  final jT = m.min(speed * effectiveMass, surface.friction * normalImpulse);
  final impulse =
      n * normalImpulse +
      (speed > 1e-12 ? tangent * (-jT / speed) : const V(0, 0, 0));
  ball.v = ball.v + impulse * (1 / ball.mass);
  ball.omega = ball.omega + arm.cross(impulse) * (1 / inertia);
}

class Simulation {
  final Scene scene;
  final V gravity;
  final Ball ball;
  int contacts = 0;
  double time = 0;
  Simulation(this.scene, this.ball, {this.gravity = const V(0, 0, -9810)}) {
    if (!ball.p.finite || !ball.v.finite || !gravity.finite)
      throw FormatException('nonfinite state');
    for (final t in scene.surfaces) {
      if ((ball.p - t.closest(ball.p)).length < scene.radius - 1e-7)
        throw FormatException('initial overlap ${t.id}');
    }
  }
  void step(double dt) {
    if (!dt.isFinite || dt <= 0 || dt > 0.002)
      throw ArgumentError('fixed step <=2ms');
    ball.v = ball.v + gravity * dt;
    double remaining = dt;
    for (int k = 0; k < 12; k++) {
      if (remaining < 1e-12) {
        time += remaining;
        return;
      }
      final delta = ball.v * remaining;
      Hit? first;
      for (final tri in scene.surfaces) {
        // Exact relative sweep for constant linear translation.
        final hit = scene.sweep(
          ball.p - tri.velocity * time,
          delta - tri.velocity * remaining,
          tri,
        );
        if (hit != null && (first == null || hit.t < first.t)) first = hit;
      }
      if (first == null) {
        ball.p = ball.p + delta;
        time += remaining;
        return;
      }
      ball.p = ball.p + delta * first.t + first.normal * 2e-7;
      time += remaining * first.t;
      remaining *= 1 - first.t;
      applyContact(ball, scene.radius, first.normal, first.surface);
      contacts++;
    }
    throw StateError('contact budget exhausted');
  }
}

/// A deliberately restrictive gate for parallel horizontal stacked lane sections.
/// The lower deck top and upper deck underside are measured in the same mm space.
void requireStackClearance(
  double lowerTop,
  double upperUnderside,
  double ballRadius,
  double tolerance,
) {
  if (![
        lowerTop,
        upperUnderside,
        ballRadius,
        tolerance,
      ].every((v) => v.isFinite) ||
      ballRadius <= 0 ||
      tolerance < 0 ||
      upperUnderside - lowerTop < 2 * ballRadius + tolerance)
    throw FormatException('insufficient vertical clearance');
}
