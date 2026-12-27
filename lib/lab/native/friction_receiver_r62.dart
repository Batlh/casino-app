import 'r197d_profile.dart';
import 'dart:math' as m;

import 'friction_manifold.dart';
import 'generalized_manifold.dart';
import 'impact_restitution.dart';

/// Restricts the new retry to the observed physical configuration, with
/// two symmetric receiving V faces on a single deployed, stopped rail.
/// The 2x2 normal solve is algebraically exact for this positive-definite
/// block; the original normal targets, Coulomb disks, 500 iteration bound,
/// tolerance, passivity and tangential solver are unchanged.
bool receiverPairEligible(
  List<double> pre,
  List<double> mass,
  List<FrictionConstraint> all,
  int dof,
) {
  if (pre.length != mass.length ||
      dof < 6 ||
      dof >= pre.length ||
      pre[dof] != 0 ||
      all.any((c) => c.normal.length != pre.length) ||
      all.length > 10)
    return false;
  final cs = all.where((c) => !c.stop).toList();
  if (cs.length != 2 || cs.any((c) => c.mu != .25 || c.restitution != 0))
    return false;
  final a = cs[0].normal, b = cs[1].normal;
  if (a[2] <= 0 ||
      b[2] <= 0 ||
      a[1] * b[1] >= 0 ||
      (a[0] - b[0]).abs() > 1e-9 ||
      (a[1] + b[1]).abs() > 1e-9 ||
      (a[2] - b[2]).abs() > 1e-9 ||
      a[dof] == 0 ||
      b[dof] == 0 ||
      (a[dof] - b[dof]).abs() > 1e-9)
    return false;
  for (final c in cs) {
    for (var i = 6; i < pre.length; i++) {
      if (i != dof && (c.normal[i] != 0 || c.t1[i] != 0 || c.t2[i] != 0))
        return false;
    }
  }
  final stops = all.where((c) => c.stop && c.normal[dof] != 0).toList();
  if (stops.length != 1 ||
      stops.single.normal[dof] != -1 ||
      stops.single.normal.where((v) => v != 0).length != 1)
    return false;
  double prod(List<double> x, List<double> y) {
    var r = 0.0;
    for (var i = 0; i < x.length; i++) r += x[i] * y[i] / mass[i];
    return r;
  }

  final corr = prod(a, b) / m.sqrt(prod(a, a) * prod(b, b));
  return corr > .9 && corr <= .9999;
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
FrictionResult solveReceiverFrictionR62(List<double> incoming,List<double> masses,List<FrictionConstraint> contacts,{required int receiverDof,bool blockPair=true}){
  final key='friction_receiver';
  R197D.enter(key,rows:contacts.length);
  try{return _profilesolveReceiverFrictionR62(incoming,masses,contacts,receiverDof:receiverDof,blockPair:blockPair);}
  finally{R197D.leave(key);}
}
FrictionResult _profilesolveReceiverFrictionR62(
  List<double> incoming,
  List<double> masses,
  List<FrictionConstraint> contacts, {
  required int receiverDof,
  bool blockPair = true,
}) {
  const maxIterations = 500;
  if (!blockPair ||
      !receiverPairEligible(incoming, masses, contacts, receiverDof))
    throw StateError('not a stopped symmetric receiving V pair');
  if (incoming.isEmpty ||
      incoming.length != masses.length ||
      incoming.length > 16 ||
      contacts.isEmpty ||
      contacts.length > 10 ||
      maxIterations < 1 ||
      maxIterations > 2000 ||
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
      final aa = [
            ...a.normal,
            ...a.t1,
            ...a.t2,
            a.mu,
            a.restitution,
            a.stop ? 1.0 : 0.0,
          ],
          bb = [
            ...b.normal,
            ...b.t1,
            ...b.t2,
            b.mu,
            b.restitution,
            b.stop ? 1.0 : 0.0,
          ];
      for (int k = 0; k < aa.length; k++) {
        final c = aa[k].compareTo(bb[k]);
        if (c != 0) return c;
      }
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
    if (_dot(cs[i].normal, incoming) >= -1e-8 || cs[i].stop) desired[i] = 0;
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
      tol = 1e-8 * scale;
  // Candidate: only the geometrically near-parallel pair of surface normals;
  // the ordinary solver remains unchanged unless explicitly retried.
  (int, int)? pair;
  if (blockPair) {
    if (cs.where((c) => !c.stop).length != 2)
      throw StateError('pair fallback requires exactly two physical contacts');
    for (var i = 0; i < cs.length; i++) {
      for (var j = i + 1; j < cs.length; j++) {
        final a = product(cs[i].normal, cs[i].normal),
            b = product(cs[j].normal, cs[j].normal),
            c = product(cs[i].normal, cs[j].normal);
        if (!cs[i].stop && !cs[j].stop && c / m.sqrt(a * b) > .9) {
          if (pair != null) throw StateError('ambiguous near parallel pair');
          pair = (i, j);
        }
      }
    }
    if (pair == null) throw StateError('no near parallel pair');
  }
  for (int iteration = 1; iteration <= maxIterations; iteration++) {
    R197D.receiverIterations++;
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
