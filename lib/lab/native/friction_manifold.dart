import 'r197d_profile.dart';
import 'dart:math' as m;

import 'generalized_manifold.dart';
import 'impact_restitution.dart';

/// A virtual pinball contact's normal and two orthogonal tangent Jacobians.
/// Caller supplies the known sphere/hinge/contact geometry; mass entries may
/// be rotational inertias. Stops have no tangent directions.
class FrictionConstraint {
  final List<double> normal, t1, t2;
  final double mu, restitution;
  final bool stop;
  /// Internal island slices only: caller has checked original full row and
  /// ownership violations; fresh lists are not mutated after construction.
  FrictionConstraint.internalSlice(this.normal,this.t1,this.t2,this.mu,this.restitution,{this.stop=false});
  FrictionConstraint(
    List<double> n,
    List<double> a,
    List<double> b,
    this.mu,
    this.restitution, {
    this.stop = false,
  }) : normal = List.unmodifiable(n),
       t1 = List.unmodifiable(a),
       t2 = List.unmodifiable(b) {
    if (n.isEmpty ||
        a.length != n.length ||
        b.length != n.length ||
        [...n, ...a, ...b, mu, restitution].any((x) => !x.isFinite) ||
        mu < 0 ||
        mu > 2 ||
        restitution < 0 ||
        restitution > 1 ||
        n.every((x) => x == 0) ||
        stop && (mu != 0 || restitution != 0))
      throw ArgumentError('bad friction constraint');
  }
}

class FrictionResult {
  final List<double> velocity;
  final List<(double, double, double)> impulses;
  final int iterations;
  FrictionResult(this.velocity, this.impulses, this.iterations);
}

double _dot(List<double> a, List<double> b) {
  var r = 0.0;
  for (int i = 0; i < a.length; i++) r += a[i] * b[i];
  return r;
}

/// Deterministic, bounded iterative impulse solver for the *game* laboratory.
/// Target normals from passive R15 law. Accumulated tangent impulse is
/// projected to the actual Coulomb disk on every iteration. Convergence and
/// energy are checked before returning. Nonconvergent configurations reject.
/// Not a universal exact frictional-impact law; no moving prescribed surfaces.
FrictionResult solveFrictionManifold(List<double> incoming,List<double> masses,List<FrictionConstraint> contacts,{int maxIterations=500,bool blockPair=false,double? convergenceCeiling,double restThreshold=-1e-8,double pairCosine=.9999}){
  final key=(blockPair?'friction_ordinary_block':'friction_ordinary');
  R197D.enter(key,rows:contacts.length);
  try{return _profilesolveFrictionManifold(incoming,masses,contacts,maxIterations:maxIterations,blockPair:blockPair,convergenceCeiling:convergenceCeiling,restThreshold:restThreshold,pairCosine:pairCosine);}
  finally{R197D.leave(key);}
}
FrictionResult _profilesolveFrictionManifold(
  List<double> incoming,
  List<double> masses,
  List<FrictionConstraint> contacts, {
  int maxIterations = 500,
  bool blockPair = false,
  double? convergenceCeiling,
  double restThreshold=-1e-8,
  double pairCosine=.9999,
}) {
  if (incoming.isEmpty ||
      incoming.length != masses.length ||
      incoming.length > 16 ||
      contacts.isEmpty ||
      contacts.length > 10 ||
      maxIterations < 1 ||
      maxIterations > 2000 ||
      convergenceCeiling != null && (!convergenceCeiling.isFinite || convergenceCeiling <= 0) ||
      incoming.any((x) => !x.isFinite) ||
      masses.any((x) => !x.isFinite || x <= 0) ||
      contacts.any((c) => c.normal.length != incoming.length))
    throw ArgumentError('invalid manifold');
  final n = incoming.length;
  final inv = masses.map((v) => 1 / v).toList();
  double product(List<double> a, List<double> b) {
    var k = 0.0;
    for (int i = 0; i < n; i++) k += a[i] * b[i] * inv[i];
    return k;
  }

  // Sorting the actual constraint numeric geometry (not object IDs) makes
  // iteration ordering stable even if the scene's storage order changes.
  final order = List.generate(contacts.length, (i) => i)
    ..sort((i, j) {
      final a = contacts[i], b = contacts[j];
      int compare(List<double> x,List<double> y){for(var k=0;k<x.length;k++){final c=x[k].compareTo(y[k]);if(c!=0)return c;}return 0;}
      final n=compare(a.normal,b.normal);if(n!=0)return n;
      final t1=compare(a.t1,b.t1);if(t1!=0)return t1;
      final t2=compare(a.t2,b.t2);if(t2!=0)return t2;
      final mu=a.mu.compareTo(b.mu);if(mu!=0)return mu;
      final e=a.restitution.compareTo(b.restitution);if(e!=0)return e;
      final stop=(a.stop?1.0:0.0).compareTo(b.stop?1.0:0.0);if(stop!=0)return stop;
      return 0;
    });
  final cs = order.map((i) => contacts[i]).toList();
  final targets = resolveImpactTargets(incoming, masses, [
    for (final c in cs)
      NormalConstraint(c.normal, c.restitution, mechanicalStop: c.stop),
  ]);
  final desired = cs.map((c) => m.max(0.0, _dot(c.normal, targets))).toList();
  // Do not demand artificially positive separation at originally resting
  // contacts where normal solver only happened to create separating motion.
  for (int i = 0; i < cs.length; i++) {
    if (_dot(cs[i].normal, incoming) >= restThreshold || cs[i].stop) desired[i] = 0;
  }
  final v = [...incoming],
      ln = List.filled(cs.length, 0.0),
      la = List.filled(cs.length, 0.0),
      lb = List.filled(cs.length, 0.0);
  void apply(List<double> j, double impulse) {
    for (int k = 0; k < n; k++) v[k] += j[k] * impulse * inv[k];
  }

  double energy(List<double> x) {
    var e = 0.0;
    for (int k = 0; k < n; k++) e += .5 * masses[k] * x[k] * x[k];
    return e;
  }

  final initialEnergy = energy(incoming),
      scale = m.max(1.0, incoming.fold(0.0, (a, b) => m.max(a, b.abs()))),
      tol = convergenceCeiling == null ? 1e-8 * scale : m.min(1e-8 * scale, convergenceCeiling);
  // Candidate: only the geometrically near-parallel pair of surface normals;
  // the ordinary solver remains unchanged unless explicitly retried.
  (int, int)? pair;
  if (blockPair) {
    if (pairCosine==.9999 && cs.where((c) => !c.stop).length != 2)
      throw StateError('pair fallback requires exactly two physical contacts');
    for (var i = 0; i < cs.length; i++) {
      for (var j = i + 1; j < cs.length; j++) {
        final a = product(cs[i].normal, cs[i].normal),
            b = product(cs[j].normal, cs[j].normal),
            c = product(cs[i].normal, cs[j].normal);
        if (!cs[i].stop && !cs[j].stop && c / m.sqrt(a * b) > pairCosine) {
          if (pair != null) throw StateError('ambiguous near parallel pair');
          pair = (i, j);
        }
      }
    }
    if (pair == null) throw StateError('no near parallel pair');
  }
  for (int iteration = 1; iteration <= maxIterations; iteration++) {
    R197D.ordinaryIterations++;
    double maxChange = 0;
    if (pair != null) {
      final (i, j) = pair;
      final ni = cs[i].normal, nj = cs[j].normal;
      final a = product(ni, ni),
          b = product(nj, nj),
          c = product(ni, nj),
          det = a * b - c * c;
      final x = desired[i] - _dot(ni, v) + a * ln[i] + c * ln[j],
          y = desired[j] - _dot(nj, v) + c * ln[i] + b * ln[j];
      (double, double)? result;
      // Check inactive, either single-active, and both-active solutions.
      for (final (u, w) in [
        (0.0, 0.0),
        (m.max(0.0, x / a), 0.0),
        (0.0, m.max(0.0, y / b)),
        if (det > 1e-14 * a * b) ((b * x - c * y) / det, (a * y - c * x) / det),
      ]) {
        final r = a * u + c * w - x, q = c * u + b * w - y;
        if (u >= 0 &&
            w >= 0 &&
            r >= -1e-9 &&
            q >= -1e-9 &&
            (u <= 1e-10 || r.abs() < 1e-9) &&
            (w <= 1e-10 || q.abs() < 1e-9)) {
          result = (u, w);
          break;
        }
      }
      if (result == null) throw StateError('unsolved normal pair');
      final (u, w) = result;
      apply(ni, u - ln[i]);
      apply(nj, w - ln[j]);
      maxChange = m.max(maxChange, m.max((u - ln[i]).abs(), (w - ln[j]).abs()));
      ln[i] = u;
      ln[j] = w;
    }
    for (int i = 0; i < cs.length; i++) {
      final c = cs[i], kn = product(c.normal, c.normal);
      if (kn <= 0 || !kn.isFinite) throw StateError('invalid effective mass');
      if (pair == null || (i != pair.$1 && i != pair.$2)) {
        final newN = m.max(0.0, ln[i] + (desired[i] - _dot(c.normal, v)) / kn);
        apply(c.normal, newN - ln[i]);
        maxChange = m.max(maxChange, (newN - ln[i]).abs());
        ln[i] = newN;
      }
      if (c.mu == 0) continue;
      final aa = product(c.t1, c.t1),
          bb = product(c.t2, c.t2),
          ab = product(c.t1, c.t2),
          det = aa * bb - ab * ab;
      if (det <= 1e-14 * m.max(1.0, aa * bb))
        throw StateError('degenerate tangent mass');
      final slipA = _dot(c.t1, v), slipB = _dot(c.t2, v);
      var a = la[i] + (-bb * slipA + ab * slipB) / det,
          b = lb[i] + (-aa * slipB + ab * slipA) / det;
      final cap = c.mu * ln[i], length = m.sqrt(a * a + b * b);
      if (length > cap) {
        a *= cap / length;
        b *= cap / length;
      }
      apply(c.t1, a - la[i]);
      apply(c.t2, b - lb[i]);
      maxChange = m.max(maxChange, m.max((a - la[i]).abs(), (b - lb[i]).abs()));
      la[i] = a;
      lb[i] = b;
    }
    bool valid = true;
    for (int i = 0; i < cs.length; i++) {
      final c = cs[i], residual = _dot(c.normal, v) - desired[i];
      if (residual < -tol ||
          (ln[i] > tol && residual.abs() > tol * 4) ||
          m.sqrt(la[i] * la[i] + lb[i] * lb[i]) > c.mu * ln[i] + tol ||
          la[i] * _dot(c.t1, v) + lb[i] * _dot(c.t2, v) >
              tol * m.max(1.0, ln[i]))
        valid = false;
    }
    if (valid && maxChange < tol) {
      if (v.any((x) => !x.isFinite) ||
          energy(v) > initialEnergy + 1e-7 * m.max(1.0, initialEnergy))
        throw StateError('nonpassive friction result');
      final original = List<(double, double, double)>.filled(cs.length, (
        0,
        0,
        0,
      ));
      for (int i = 0; i < cs.length; i++)
        original[order[i]] = (ln[i], la[i], lb[i]);
      return FrictionResult(
        List.unmodifiable(v),
        List.unmodifiable(original),
        iteration,
      );
    }
  }
  throw StateError('friction manifold convergence budget');
}
