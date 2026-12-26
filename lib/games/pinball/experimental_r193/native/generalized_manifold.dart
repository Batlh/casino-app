import 'dart:math' as m;

/// Velocity-space contact constraint J·v >= 0 with passive restitution.
/// Generalized velocities include translational and rotary coordinates; masses
/// include inertia of each coordinate. No friction or prescribed moving walls.
class NormalConstraint {
  final List<double> jacobian;
  final double restitution;
  final bool mechanicalStop;
  NormalConstraint(
    List<double> j,
    this.restitution, {
    this.mechanicalStop = false,
  }) : jacobian = List.unmodifiable(j) {
    if (j.isEmpty ||
        j.any((v) => !v.isFinite) ||
        j.every((v) => v == 0) ||
        !restitution.isFinite ||
        restitution < 0 ||
        restitution > 1)
      throw ArgumentError('invalid constraint');
  }
}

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

/// Mass-weighted projection onto unilateral contact cone. Active-set
/// enumeration is deliberately bounded to 10 constraints for the experiment.
/// An unsolved/ill-conditioned set fails explicitly, never triggers fallback
/// to arbitrary sequential impacts. Restitution along the total compression
/// impulse is clamped by the full cone (including hard stops).
List<double> resolveGeneralizedNormals(
  List<double> incoming,
  List<double> masses,
  List<NormalConstraint> constraints,
) {
  if (incoming.isEmpty ||
      incoming.length != masses.length ||
      incoming.length > 16 ||
      incoming.any((v) => !v.isFinite) ||
      masses.any((v) => !v.isFinite || v <= 0) ||
      constraints.length > 10 ||
      constraints.any((c) => c.jacobian.length != incoming.length))
    throw ArgumentError('invalid system or budget exceeded');
  final d = incoming.length;
  final roots = masses.map(m.sqrt).toList();
  final w = [for (int i = 0; i < d; i++) incoming[i] * roots[i]];
  if (w.any((v) => !v.isFinite)) throw StateError('overflow');
  final normals = <List<double>>[];
  final coefficients = <double>[];
  for (final c in constraints) {
    final raw = [for (int i = 0; i < d; i++) c.jacobian[i] / roots[i]];
    final len = m.sqrt(_dot(raw, raw));
    if (!len.isFinite || len <= 0)
      throw StateError('invalid mass normalized constraint');
    normals.add(raw.map((v) => v / len).toList());
    coefficients.add(c.mechanicalStop ? 0 : c.restitution);
  }
  final energy0 = _dot(w, w);
  final tol = 1e-9 * m.max(1.0, m.sqrt(energy0));
  List<double>? best;
  double bestCost = double.infinity;
  for (int mask = 0; mask < (1 << normals.length); mask++) {
    // Kosten sind >= 0 und es zählt nur echt kleiner: nach 0 kann nichts mehr gewinnen
    if (const bool.fromEnvironment('ABBRUCH') && bestCost == 0) break;
    final ids = [
      for (int j = 0; j < normals.length; j++)
        if ((mask & (1 << j)) != 0) j,
    ];
    if (ids.length > d) continue;
    final n = ids.length;
    final lambda = n == 0
        ? <double>[]
        : _solve(
            List.generate(
              n,
              (i) => List.generate(
                n,
                (j) => _dot(normals[ids[i]], normals[ids[j]]),
              ),
            ),
            [for (final j in ids) -_dot(normals[j], w)],
          );
    if (lambda == null || lambda.any((v) => !v.isFinite || v < -tol)) continue;
    final out = [...w];
    for (int j = 0; j < n; j++) {
      for (int k = 0; k < d; k++) out[k] += lambda[j] * normals[ids[j]][k];
    }
    if (normals.any((x) => _dot(x, out) < -tol)) continue;
    if (ids.any((i) => _dot(normals[i], out).abs() > tol * 4)) continue;
    final shift = [for (int k = 0; k < d; k++) out[k] - w[k]];
    final cost = _dot(shift, shift);
    if (cost < bestCost) {
      bestCost = cost;
      best = out;
    }
  }
  if (best == null) throw StateError('unsolved generalized manifold');
  final impulse = [for (int i = 0; i < d; i++) best[i] - w[i]];
  double e = 1;
  for (int j = 0; j < normals.length; j++) {
    if (_dot(normals[j], w) < -tol) e = m.min(e, coefficients[j]);
    final x = _dot(normals[j], impulse);
    if (x < -tol) e = m.min(e, m.max(0, _dot(normals[j], best) / (-x)));
  }
  final out = [for (int i = 0; i < d; i++) best[i] + e * impulse[i]];
  if (normals.any((x) => _dot(x, out) < -tol * 8) ||
      _dot(out, out) > energy0 + tol * m.max(1, m.sqrt(energy0)) * 16)
    throw StateError('nonpassive generalized result');
  return [for (int i = 0; i < d; i++) out[i] / roots[i]];
}
