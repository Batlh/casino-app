import 'r197d_profile.dart';
import 'dart:math' as m;
import 'dart:typed_data';

import 'generalized_manifold.dart';

/// Velocity-space contact constraint JÂ·v >= 0 with passive restitution.
/// Generalized velocities include translational and rotary coordinates; masses
/// include inertia of each coordinate. No friction or prescribed moving walls.
final _maskIndices=List<List<int>>.generate(1024,(mask)=>List<int>.unmodifiable([for(var j=0;j<10;j++)if((mask&(1<<j))!=0)j]),growable:false);
double _dot(List<double> a, List<double> b) {
  var r = 0.0;
  for (int i = 0; i < a.length; i++) r += a[i] * b[i];
  return r;
}

List<double>? _solve(List<List<double>> a, List<double> b,{List<Float64List>? workspace}) {
  final n = b.length;
  final List<List<double>> c;
  if(workspace==null){c=List.generate(n,(i)=>[...a[i],b[i]]);}
  else{c=workspace.take(n).toList();for(var i=0;i<n;i++){for(var j=0;j<n;j++)c[i][j]=a[i][j];c[i][n]=b[i];}}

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

List<double>? _solveGram(List<int> ids,Float64List gram,Float64List rhs,int count,List<Float64List> workspace,{List<double>? bounds}){
  final n=ids.length;
  final c=workspace.take(n).toList();
  for(var i=0;i<n;i++){
   for(var j=0;j<n;j++)c[i][j]=gram[ids[i]*count+ids[j]];
   c[i][n]=bounds==null?-rhs[ids[i]]:bounds[ids[i]]-rhs[ids[i]];
  }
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
List<double> resolveImpactTargets(List<double> incoming,List<double> masses,List<NormalConstraint> constraints,{bool s1=true,bool s2=true}){
  R197D.enter('impact_targets',rows:constraints.length);
  try{return _profileImpactTargets(incoming,masses,constraints,s1:s1,s2:s2);}
  finally{R197D.leave('impact_targets');}
}
List<double> _profileImpactTargets(
  List<double> incoming,
  List<double> masses,
  List<NormalConstraint> constraints,{required bool s1,required bool s2}
) {
  final compression = resolveGeneralizedNormals(incoming, masses, [
    for (final c in constraints)
      NormalConstraint(c.jacobian, 0, mechanicalStop: c.mechanicalStop),
  ],s1:s1,s2:s2);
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
    final count=rows.length;
  final workspace=s2?List.generate(count,(_)=>Float64List(count+1)):null;
    final gram=Float64List(s2?count*count:0),rhs=Float64List(s2?count:0);
    if(s2)for(var i=0;i<count;i++){
     rhs[i]=_dot(rows[i],base);
     for(var j=i;j<count;j++){final x=_dot(rows[i],rows[j]);gram[i*count+j]=x;gram[j*count+i]=x;}
    }
    double g(int i,int j)=>s2?gram[i*count+j]:_dot(rows[i],rows[j]);
    double q(int i)=>s2?rhs[i]:_dot(rows[i],base);
  List<double>? candidateImpl(double scale) {
    final bounds = targets.map((x) => x * scale).toList();
    List<double>? best;
    double bestCost = double.infinity;

    final reusable=Float64List(d);
    for (int mask = 0; mask < (1 << rows.length); mask++) {
    R197D.impactMasks++;
      final ids = _maskIndices[mask];
      if (ids.length > d) continue;
      final n = ids.length;
      final lag = n == 0
          ? <double>[]
          : s2?_solveGram(ids,gram,rhs,count,workspace!,bounds:bounds):_solve(
              List.generate(
                n,
                (i) =>
                    List.generate(n, (j) => g(ids[i], ids[j])),
              ),
              [for (final j in ids) bounds[j] - q(j)],workspace:workspace,
            );
      if (lag == null || lag.any((x) => !x.isFinite || x < -tol)) continue;
      final out=reusable;out.setAll(0,base);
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
        best = out.toList();
      if(s1&&bestCost==0)break;
      }
    }
    if (best == null ||
        _dot(best, best) > limit + tol * m.max(1, m.sqrt(limit)) * 8)
      return null;
    return best;
  }

  List<double>? candidate(double scale){
    R197D.enter('impact_candidate',rows:rows.length);
    try{return candidateImpl(scale);}finally{R197D.leave('impact_candidate');}
  }
  var out = candidate(1);
  if (out == null) {
    R197D.impactBinarySearches++;
    R197D.impactBinaryIterations+=24;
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
