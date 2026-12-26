import 'dart:math' as m;

import 'generalized_manifold.dart';

/// Velocity-space contact constraint J·v >= 0 with passive restitution.
/// Generalized velocities include translational and rotary coordinates; masses
/// include inertia of each coordinate. No friction or prescribed moving walls.
double _dot(List<double> a, List<double> b) {
  var r = 0.0;
  for (int i = 0; i < a.length; i++) r += a[i] * b[i];
  return r;
}

List<double>? _solve(List<List<double>> a, List<double> b) {
  final n = b.length;
  final c = List.generate(n, (i) => [...a[i], b[i]]);
  for (int i = 0; i < n; i++) {
    int pivot = i;
    for (int j = i + 1; j < n; j++) {
      if (c[j][i].abs() > c[pivot][i].abs()) pivot = j;
    }
    if (c[pivot][i].abs() < 1e-11) return null;
    final tmp = c[i];
    c[i] = c[pivot];
    c[pivot] = tmp;
    final v = c[i][i];
    for (int k = i; k <= n; k++) c[i][k] /= v;
    for (int j = 0; j < n; j++) {
      if (j == i) continue;
      final f = c[j][i];
      for (int k = i; k <= n; k++) c[j][k] -= f * c[i][k];
    }
  }
  return [for (int i = 0; i < n; i++) c[i][n]];
}

/// For each passive contact select the requested restitution relative to its
/// own approach velocity. Zero restitution supports remain zero targets.
/// The feasible minimum-mass change is projected from compression; if full
/// targets are inconsistent or energetically impossible, one common scale
/// is reduced conservatively. This is a bounded laboratory impact law, not
/// an assertion of a universal multi-contact restitution formulation.
List<double> resolveImpactTargets(
  List<double> incoming,
  List<double> masses,
  List<NormalConstraint> constraints,
) {
  final compression = resolveGeneralizedNormals(incoming, masses, [
    for (final c in constraints)
      NormalConstraint(c.jacobian, 0, mechanicalStop: c.mechanicalStop),
  ]);
  final d = incoming.length, roots = masses.map(m.sqrt).toList();
  final w = [for (int i = 0; i < d; i++) incoming[i] * roots[i]],
      base = [for (int i = 0; i < d; i++) compression[i] * roots[i]];
  final limit = _dot(w, w), tol = 1e-9 * m.max(1.0, m.sqrt(limit));
  final rows = <List<double>>[], targets = <double>[];
  for (final c in constraints) {
    final n = [for (int i = 0; i < d; i++) c.jacobian[i] / roots[i]];
    final l = m.sqrt(_dot(n, n));
    final row = n.map((x) => x / l).toList();
    rows.add(row);
    targets.add(c.mechanicalStop ? 0 : m.max(0, -_dot(row, w)) * c.restitution);
  }
  List<double>? candidate(double scale) {
    final bounds = targets.map((x) => x * scale).toList();
    List<double>? best;
    double bestCost = double.infinity;
    for (int mask = 0; mask < (1 << rows.length); mask++) {
      if (const bool.fromEnvironment('ABBRUCH') && bestCost == 0) break;
      final ids = [
        for (int j = 0; j < rows.length; j++)
          if ((mask & (1 << j)) != 0) j,
      ];
      if (ids.length > d) continue;
      final n = ids.length;
      final lag = n == 0
          ? <double>[]
          : _solve(
              List.generate(
                n,
                (i) =>
                    List.generate(n, (j) => _dot(rows[ids[i]], rows[ids[j]])),
              ),
              [for (final j in ids) bounds[j] - _dot(rows[j], base)],
            );
      if (lag == null || lag.any((x) => !x.isFinite || x < -tol)) continue;
      final out = [...base];
      for (int j = 0; j < n; j++) {
        for (int k = 0; k < d; k++) out[k] += lag[j] * rows[ids[j]][k];
      }
      if (List.generate(
        rows.length,
        (i) => _dot(rows[i], out) - bounds[i],
      ).any((x) => x < -tol))
        continue;
      if (ids.any((i) => (_dot(rows[i], out) - bounds[i]).abs() > tol * 4))
        continue;
      final delta = [for (int i = 0; i < d; i++) out[i] - base[i]],
          cost = _dot(delta, delta);
      if (cost < bestCost) {
        bestCost = cost;
        best = out;
      }
    }
    if (best == null ||
        _dot(best, best) > limit + tol * m.max(1, m.sqrt(limit)) * 8)
      return null;
    return best;
  }

  var out = candidate(1);
  if (out == null) {
    var lo = 0.0, hi = 1.0;
    out = base;
    for (int i = 0; i < 24; i++) {
      final mid = (hi + lo) * .5, c = candidate(mid);
      if (c == null) {
        hi = mid;
      } else {
        lo = mid;
        out = c;
      }
    }
  }
  if (rows.any((r) => _dot(r, out!) < -tol * 8) ||
      _dot(out!, out) > limit + tol * m.max(1, m.sqrt(limit)) * 8)
    throw StateError('nonpassive impact target result');
  return [for (int i = 0; i < d; i++) out[i] / roots[i]];
}
