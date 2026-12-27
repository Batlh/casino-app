import 'friction_manifold.dart';
import 'r197d_profile.dart';
import 'generalized_manifold.dart';
import 'impact_restitution.dart';
import 'timeline_mechanisms.dart' show solveR40;

class P3bPrecision {
 static const enabled=bool.fromEnvironment('P3B_STRICT',defaultValue:true);
 static int attempts=0,failures=0,tick=0;
 static final trace=<Map<String,Object?>>[];
}
class P4bFallback {
 static final trace=<Map<String,Object?>>[];
 static Map<String,Object?>? failure;
 static int tick=0,attempts=0;
 static double time=0;
 static double residual(FrictionConstraint c,List<double> v){double d=0;for(var i=0;i<v.length;i++)d+=c.normal[i]*v[i];return d;}
 static FrictionResult solve(List<double> ip,List<double> im,List<FrictionConstraint> cs,List<int> indices,List<Object?> Function() keys){
  Map<String,Object?> capture()=>{'tick':tick,'time':time,'indices':indices,'contacts':keys(),'pre':ip,'mass':im,'rows':[for(final c in cs){'normal':c.normal,'t1':c.t1,'t2':c.t2,'mu':c.mu,'restitution':c.restitution,'stop':c.stop}],'restBefore':[for(final c in cs)residual(c,ip)]};
  try{return solveR40(ip,im,cs);}
  on StateError catch(e){
   final d=capture();d['originalError']=e.message;
   if(!['friction manifold convergence budget','pair fallback requires exactly two physical contacts','no near parallel pair'].contains(e.message)){failure=d;rethrow;}
   
   FrictionResult result;
   var stage=1;
   try{result=solveFrictionManifold(ip,im,cs,restThreshold:-1e-6);}
   on StateError catch(e1){
    d['stage1Error']=e1.message;
    if(e1.message!='friction manifold convergence budget'){failure=d;rethrow;}
    stage=2;
    try{result=solveFrictionManifold(ip,im,cs,restThreshold:-1e-6,blockPair:true,pairCosine:.9);}
    on StateError catch(e2){d['stage2Error']=e2.message;failure=d;rethrow;}
   }
   d.addAll({'stage':stage,'iterations':result.iterations,'out':result.velocity,'impulses':[for(final x in result.impulses)[x.$1,x.$2,x.$3]],'restAfter':[for(final c in cs)residual(c,result.velocity)]});
   attempts++;trace.add(d);if(trace.length>16)trace.removeAt(0);
   return result;
  }
 }
}
class ContactIsland {
 final List<int> indices,rowIndices;
 ContactIsland(List<int> i,List<int> r):indices=List.unmodifiable(i),rowIndices=List.unmodifiable(r);
 Map<String,Object> json()=>{'indices':indices,'rows':rowIndices};
}
class IslandResult {
 final List<double> velocity;
 final List<ContactIsland> islands;
 IslandResult(List<double> v,List<ContactIsland> i):velocity=List.unmodifiable(v),islands=List.unmodifiable(i);
}
/// Conservative *body* connectivity (all 6 coordinates of each real sphere,
/// each actuator scalar). A row joins every owner touched by any nonzero Jn,
/// Jt1 or Jt2 even when mu=0; no small coefficient pruning. Diagonal inertias.
/// Separate islands have disjoint support; local passive restitution scale
/// applies per island, not a global energy redistribution across disjoint bodies.
/// Not an exact global monolithic restitution proof in conflicting energy cases.
IslandResult solveContactIslands(List<double> pre,List<double> mass,List<int> owners,List<FrictionConstraint> rows,{Set<int> strictRows=const {},List<Object?> Function()? rowKeys}){
 R197D.enter("islands");
 final n=pre.length;
 if(n==0||n!=mass.length||n!=owners.length||pre.any((v)=>!v.isFinite)||mass.any((v)=>!v.isFinite||v<=0)||
    owners.any((v)=>v<0)||rows.any((r)=>r.normal.length!=n))throw ArgumentError('invalid island dimension');
 final parent={for(final o in owners)o:o};
 int root(int o){while(parent[o]!=o){o=parent[o]!;}return o;}
 void union(int a,int b){final x=root(a),y=root(b);if(x!=y)parent[x<y?y:x]=x<y?x:y;}
 final support=<List<int>>[];
 for(final row in rows){
   final ids=<int>{};
   for(var i=0;i<n;i++)if(row.normal[i]!=0||row.t1[i]!=0||row.t2[i]!=0)ids.add(owners[i]);
   if(ids.isEmpty)throw StateError('empty row support');
   final sorted=ids.toList()..sort();for(final x in sorted.skip(1))union(sorted.first,x);support.add(sorted);
 }
 final byRoot=<int,List<int>>{};
 for(var i=0;i<rows.length;i++){
   final r=root(support[i].first);
   if(support[i].any((o)=>root(o)!=r))throw StateError('crossed constraint roots');
   byRoot.putIfAbsent(r,()=>[]).add(i);
 }
 final islands=<ContactIsland>[],coveredRows=<int>{},coveredDofs=<int>{};
 for(final r in byRoot.keys.toList()..sort()){
   final idx=[for(var i=0;i<n;i++)if(root(owners[i])==r)i],ri=byRoot[r]!;
   if(idx.length>16||ri.length>10)throw StateError('connected island budget dim<=16 rows<=10');
   for(final i in idx)if(!coveredDofs.add(i))throw StateError('duplicate island dof');
   final member=List<bool>.filled(n,false);for(final i in idx)member[i]=true;
   for(final j in ri){
     if(!coveredRows.add(j))throw StateError('duplicate constraint row');
     for(var i=0;i<n;i++){
       final q=rows[j];
       if(!member[i]&&(q.normal[i]!=0||q.t1[i]!=0||q.t2[i]!=0))throw StateError('cross-island Jacobian');
     }
   }
   islands.add(ContactIsland(idx,ri));
 }
 if(coveredRows.length!=rows.length)throw StateError('missing constraint');
 // All budgets/partition coverage preflight before solving anything.
 R197D.leave("islands");
 final out=[...pre];
 for(final g in islands){
   R197D.enter("islands");
   final ip=[for(final i in g.indices)pre[i]],im=[for(final i in g.indices)mass[i]];
   List<double> slice(List<double> v)=>[for(final i in g.indices)v[i]];
   final cs=[for(final j in g.rowIndices)FrictionConstraint.internalSlice(slice(rows[j].normal),slice(rows[j].t1),slice(rows[j].t2),rows[j].mu,rows[j].restitution,stop:rows[j].stop)];
   R197D.leave("islands");
   var solved=cs.any((c)=>c.mu>0)?P4bFallback.solve(ip,im,cs,g.indices,()=>rowKeys==null?[...g.rowIndices]:[for(final j in g.rowIndices)rowKeys()[j]]).velocity:resolveImpactTargets(ip,im,[for(final c in cs)NormalConstraint(c.normal,c.restitution,mechanicalStop:c.stop)]);
   double residual(FrictionConstraint c,List<double> v){double d=0;for(var i=0;i<v.length;i++)d+=c.normal[i]*v[i];return d;}
   // Existing shared world's strict physical postcondition stays unchanged.
   // Only retry a friction island whose original result would fail it.
   if(cs.any((c)=>c.mu>0)&&cs.any((c)=>residual(c,solved)<-1e-6)){
     solved=solveFrictionManifold(ip,im,cs,convergenceCeiling:1e-7).velocity;
   }
   if(P3bPrecision.enabled&&g.rowIndices.any(strictRows.contains)){
     P3bPrecision.attempts++;bool ok=true;
     try{solved=solveFrictionManifold(ip,im,cs,convergenceCeiling:1e-10).velocity;}
     on StateError{P3bPrecision.failures++;ok=false;}
     P3bPrecision.trace.add({'tick':P3bPrecision.tick,'indices':g.indices,'rows':g.rowIndices,'strictRows':g.rowIndices.where(strictRows.contains).toList(),'ok':ok});if(P3bPrecision.trace.length>16)P3bPrecision.trace.removeAt(0);
   }
   if(solved.length!=g.indices.length||solved.any((v)=>!v.isFinite))throw StateError('invalid island solution');
   for(var i=0;i<g.indices.length;i++)out[g.indices[i]]=solved[i];
 }
 for(var i=0;i<n;i++)if(!coveredDofs.contains(i)&&out[i]!=pre[i])throw StateError('untouched coordinate changed');
 return IslandResult(out,islands);
}
