import 'r197d_profile.dart';
import 'dart:math' as m;
import 'dart:typed_data';

/// Velocity-space contact constraint JÂ·v >= 0 with passive restitution.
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

/// Mass-weighted projection onto unilateral contact cone. Active-set
/// enumeration is deliberately bounded to 10 constraints for the experiment.
/// An unsolved/ill-conditioned set fails explicitly, never triggers fallback
/// to arbitrary sequential impacts. Restitution along the total compression
/// impulse is clamped by the full cone (including hard stops).
List<double> resolveGeneralizedNormals(List<double> incoming,List<double> masses,List<NormalConstraint> constraints,{bool s1=true,bool s2=true}){
  R197D.enter('generalized_normals',rows:constraints.length);
  try{return _profileGeneralizedNormals(incoming,masses,constraints,s1:s1,s2:s2);}
  finally{R197D.leave('generalized_normals');}
}
List<double> _profileGeneralizedNormals(
  List<double> incoming,
  List<double> masses,
  List<NormalConstraint> constraints,{required bool s1,required bool s2}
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
  final count=normals.length;
  final workspace=s2?List.generate(count,(_)=>Float64List(count+1)):null;
  final gram=Float64List(s2?count*count:0),rhs=Float64List(s2?count:0);
  if(s2)for(var i=0;i<count;i++){
   rhs[i]=_dot(normals[i],w);
   for(var j=i;j<count;j++){final x=_dot(normals[i],normals[j]);gram[i*count+j]=x;gram[j*count+i]=x;}
  }
  double g(int i,int j)=>s2?gram[i*count+j]:_dot(normals[i],normals[j]);
  double q(int i)=>s2?rhs[i]:_dot(normals[i],w);

  final reusable=Float64List(d);
  for (int mask = 0; mask < (1 << normals.length); mask++) {
    R197D.normalMasks++;
    final ids = _maskIndices[mask];
    if (ids.length > d) continue;
    final n = ids.length;
    final lambda = n == 0
        ? <double>[]
        : s2?_solveGram(ids,gram,rhs,count,workspace!):_solve(
            List.generate(
              n,
              (i) => List.generate(
                n,
                (j) => g(ids[i], ids[j]),
              ),
            ),
            [for (final j in ids) -q(j)],workspace:workspace,
          );
    if (lambda == null || lambda.any((v) => !v.isFinite || v < -tol)) continue;
    final out=reusable;out.setAll(0,w);
    for (int j = 0; j < n; j++) {
      for (int k = 0; k < d; k++) out[k] += lambda[j] * normals[ids[j]][k];
    }
    if (normals.any((x) => _dot(x, out) < -tol)) continue;
    if (ids.any((i) => _dot(normals[i], out).abs() > tol * 4)) continue;
    final shift = [for (int k = 0; k < d; k++) out[k] - w[k]];
    final cost = _dot(shift, shift);
    if (cost < bestCost) {
      bestCost = cost;
      best = out.toList();
      if(s1&&bestCost==0)break;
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
