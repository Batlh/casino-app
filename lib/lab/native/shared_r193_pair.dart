import 'dart:math' as m;
import 'spatial.dart';
import 'pair_kernel.dart';
import 'r196_bounds.dart';
import 'hinge.dart';
import 'rollover_r81.dart';
import 'plunger.dart';
import 'mechanic_control.dart';
import 'unified_mechanisms.dart';
import 'hinge_ccd_candidate_r38.dart';
import 'timeline_mechanisms.dart' show sweepTimelineMesh,solveR40;
import 'timeline_cycle_r81.dart' show redundantAdmissibleStops;
import 'friction_manifold.dart';
import 'generalized_manifold.dart';
import 'impact_restitution.dart';
import 'rule_events.dart';
import 'contact_islands.dart';
import 'r197d_profile.dart';

typedef ContactKey=(String,String,String);
int _keyCompare(ContactKey a,ContactKey b){
 final x=a.$1.compareTo(b.$1);if(x!=0)return x;
 final y=a.$2.compareTo(b.$2);return y!=0?y:a.$3.compareTo(b.$3);
}
class SharedEvent {
 final int tick;final double time;
 final List<ContactKey> contacts,entering;
 final Map<ContactKey,String> sensors;
 final int rawRows,solvedRows,omittedStops;
 final List<ContactIsland> islands;
 const SharedEvent(this.tick,this.time,this.contacts,this.entering,this.sensors,this.rawRows,this.solvedRows,this.omittedStops,this.islands);
 Map<String,Object> json()=>{'tick':tick,'time':time,'contacts':[for(final c in contacts)[c.$1,c.$2,c.$3]],
  'entering':[for(final c in entering)[c.$1,c.$2,c.$3]],'sensors':[for(final x in sensors.entries)[x.key.$1,x.key.$2,x.key.$3,x.value]],'rawRows':rawRows,'solvedRows':solvedRows,'omittedStops':omittedStops,'islands':[for(final i in islands)i.json()]};
}
/// Event eligibility, initially armed for the two original physical bodies.
class DrainArming {
 final _disarmed=<String>{};
 bool isArmed(String id)=>!_disarmed.contains(id);
 void arm(String id,bool outside){
  if(!outside)throw StateError('arm before outside');
  _disarmed.remove(id);
 }
 bool record(String id)=>_disarmed.add(id);
}
class BodyDrain {
 final String id;final int tick;final double time;
 final V position,velocity,spin;
 const BodyDrain(this.id,this.tick,this.time,this.position,this.velocity,this.spin);
 Map<String,Object> json()=>{'id':id,'tick':tick,'time':time,'micros':(time*1000000).round(),'p':position.list,'v':velocity.list,'w':spin.list};
}
class _MeshSlot {
 final int index;
 final Scene scene;
 final CoupledMeshRail? rail;
 final List<R196Bounds> bounds;
 final List<R196FaceGuard> guards;
 final List<ContactKey> keys;
 final List<String> sensors,diagnostics;
 final R196Neighborhood near=R196Neighborhood();
 _MeshSlot(this.index,this.scene,this.rail,PairBody body):
 bounds=[for(final f in scene.surfaces)R196Bounds(f)],
 guards=[for(final f in scene.surfaces)R196FaceGuard(f,R196Bounds(f))],
 keys=[for(final f in scene.surfaces)(body.id,'',index<0?'mesh:${f.id}':'rail:$index:${f.id}')],
 sensors=[for(final f in scene.surfaces)index<0?'mesh:${f.partId}':'rail:$index:${f.partId}'],
 diagnostics=[for(final f in scene.surfaces)' ${body.id}||${index<0?'mesh:${f.id}':'rail:$index:${f.id}'}'.substring(1)];
 V get offset=>rail?.offset??const V(0,0,0);
 V get velocity=>rail?.drive.velocity??const V(0,0,0);
}
class _C {
 final ContactKey key;
 final String? sensor;
 final FrictionConstraint row;
 final double gap;
 _C(this.key,this.sensor,this.row,this.gap);
}
/// Independent two-ball R81-style laboratory with actual finite-inertia
/// hinge/plunger/rail and actual triangle meshes. No rules/drain/re-serve.
/// Both Ball instances share one event horizon and one generalized solve.
/// Deliberately bounded by the existing <=16 DOF / <=10 constraint solver.
/// Only canonical single-coordinate +/-1 mechanical stops are considered.
bool omitCanonicalStop(List<double> pre,List<FrictionConstraint> physical,int i){
 return i>=6&&pre[i]==0&&!physical.any((p)=>p.normal[i]!=0||p.t1[i]!=0||p.t2[i]!=0);
}
class SharedR193Pair {
 final Scene scene;
 final PairBody low,high;
 final MechanicControl control;
 final V gravity;
 final List<Flipper> hinges;
 final List<PinballPlunger> plungers;
 final List<CoupledMeshRail> rails;
 final double pairMu,pairRebound;
 final bool broadphase;
 final DrainGate? drain;
 final _drainLists=<String,List<BodyDrain>>{};
 // Compatibility projection only: the original initial ownership witness remains unchanged.
 Map<String,BodyDrain> get drains=>Map.unmodifiable({for(final e in _drainLists.entries)e.key:e.value.first});
 Map<String,List<BodyDrain>> get drainLists=>Map.unmodifiable({for(final e in _drainLists.entries)e.key:List<BodyDrain>.unmodifiable(e.value)});
 Map<String,int> get drainCounts=>Map.unmodifiable({for(final e in _drainLists.entries)e.key:e.value.length});
 final rearm=DrainArming();
 void armAfterOutside(String id,bool outside){
  if(!bodies.any((b)=>b.id==id))throw StateError('unknown drain body');
  rearm.arm(id,outside);
 }

 late final List<PinballPlunger> linear;
 late final List<List<_MeshSlot>> slots;
 int tick=0;
 double time=0;
 bool failed=false;
 Map<String,Object?>? constraintFault;
 double maxImpactEnergyGain=0;
 final contactMin=<String,double>{};
 Map<String,Object?>? overlapDiagnostic;
 void seenGap(ContactKey k,double gap){
  if(gap<=1e-6)seenDiagnostic([k.$1,k.$2,k.$3].join('|'),gap);
 }
 void seenDiagnostic(String key,double gap){final v=contactMin[key];if(v==null||gap<v)contactMin[key]=gap;
 }

 List<SharedEvent> lastEvents=const [];
 List<PairBody> get bodies=>[low,high];
 int get dim=>12+hinges.length+linear.length;
 SharedR193Pair._(this.scene,this.low,this.high,this.control,this.gravity,this.hinges,this.plungers,this.rails,this.pairMu,this.pairRebound,this.broadphase,this.drain){
   linear=List.unmodifiable([...plungers,...rails.map((r)=>r.drive)]);
   slots=[for(final b in [low,high])[_MeshSlot(-1,scene,null,b),for(var i=0;i<rails.length;i++)_MeshSlot(i,rails[i].shape,rails[i],b)]];
   if(dim>32||linear.toSet().length!=linear.length||hinges.toSet().length!=hinges.length)throw ArgumentError('laboratory global DOF ceiling / unique actuators');
   if(!gravity.finite||pairMu<0||pairMu>2||!pairMu.isFinite||pairRebound<0||pairRebound>1||!pairRebound.isFinite||
      low.radius!=scene.radius||high.radius!=scene.radius||
      scene.surfaces.any((f)=>f.velocity.length!=0)||rails.any((r)=>r.shape.radius!=scene.radius))throw ArgumentError('shared scene parameters');
   pairSweep(low,high,0); // validate distinct IDs/body, numerical domain and initial overlap
   for(final b in bodies){
     HingeSimulation(scene,b.ball,hinges,gravity:gravity);
     for(final p in plungers)PlungerSimulation(b.ball,b.radius,p,gravity:gravity);
     for(final r in rails)if(r.shape.surfaces.any((f)=>(b.ball.p-r.offset-f.closest(b.ball.p-r.offset)).length<b.radius-1e-7))throw ArgumentError('initial rail overlap');
   }
 }
 factory SharedR193Pair(Scene scene,PairBody a,PairBody b,{MechanicControl? control,V gravity=const V(0,0,-9810),
  List<Flipper> hinges=const [],List<PinballPlunger> plungers=const [],List<CoupledMeshRail> rails=const [],
  double pairMu=0,double pairRebound=1,bool broadphase=true,DrainGate? drain}){
  final (l,h)=a.id.compareTo(b.id)<0?(a,b):(b,a);
  return SharedR193Pair._(scene,l,h,control??MechanicControl([]),gravity,List.unmodifiable(hinges),List.unmodifiable(plungers),List.unmodifiable(rails),pairMu,pairRebound,broadphase,drain);
 }
 late final List<int> owners=List.unmodifiable([...List.filled(6,0),...List.filled(6,1),for(var i=12;i<dim;i++)i]);
 int _hingeDof(int i)=>12+i;
 int _linearDof(int i)=>12+hinges.length+i;
 Iterable<(int,Scene,V,V)> _meshes()sync*{
   yield(-1,scene,const V(0,0,0),const V(0,0,0));
   for(var i=0;i<rails.length;i++)yield(i,rails[i].shape,rails[i].offset,rails[i].drive.velocity);
 }
 String _meshId(int i,Triangle f)=>i<0?'mesh:${f.id}':'rail:$i:${f.id}';
 String _meshSensor(int i,Triangle f)=>i<0?'mesh:${f.partId}':'rail:$i:${f.partId}';
 ContactKey get _pairKey=>(low.id,high.id,'pair');
 double _dot(List<double>a,List<double>b){double x=0;for(var i=0;i<a.length;i++)x+=a[i]*b[i];return x;}
 List<double> get velocities=>[for(final b in bodies)...[...b.ball.v.list,...b.ball.omega.list],...hinges.map((h)=>h.omega),...linear.map((p)=>p.speed)];
 List<double> get masses=>[for(final b in bodies)...[...List.filled(3,b.ball.mass),...List.filled(3,b.ball.inertia(b.radius))],...hinges.map((h)=>h.inertia),...linear.map((p)=>p.mass)];
 double get kinetic{final v=velocities,m=masses;double e=0;for(var i=0;i<v.length;i++)e+=.5*m[i]*v[i]*v[i];return e;}
 void _put(List<double> j,int offset,V v){j[offset]=v.x;j[offset+1]=v.y;j[offset+2]=v.z;}
 (V,V) _tangents(V n){final seed=n.z.abs()<.8?const V(0,0,1):const V(1,0,0);final t=seed.cross(n).unit;return(t,n.cross(t));}
 _C _surface(int bi,String id,String sensor,V n,double mu,double e,{required double gap,int? dof,V? velocityJac}){
   final b=bodies[bi];final arm=n*(-b.radius);
   List<double> jac(V d){
     final j=List<double>.filled(dim,0);_put(j,bi*6,d);_put(j,bi*6+3,arm.cross(d));
     if(dof!=null)j[dof]=-d.dot(velocityJac!);
     return j;
   }
   final (t,u)=_tangents(n);
   return _C((b.id,'',id),sensor,FrictionConstraint(jac(n),jac(t),jac(u),mu,e),gap);
 }
 _C _pair(V n,double gap){
   final a=low.radius,b=high.radius;
   List<double> jac(V d){
     final j=List<double>.filled(dim,0);
     _put(j,0,d*(-1));_put(j,3,(n*a).cross(d)*(-1));
     _put(j,6,d);_put(j,9,(n*(-b)).cross(d));
     return j;
   }
   final (t,u)=_tangents(n);
   return _C(_pairKey,null,FrictionConstraint(jac(n),jac(t),jac(u),pairMu,pairRebound),gap);
 }
 List<_C> _contacts({bool build=true}){
   R197D.enter('contacts');
   try{return _contactsImpl(build);}finally{R197D.leave('contacts');}
 }
 List<_C> _contactsImpl(bool build){
   final cs=<_C>[];
   final p=high.ball.p-low.ball.p,g=p.length-low.radius-high.radius;
   if(g<=1e-6)seenGap(_pairKey,g);
   if(g< -pairGapTolerance)throw StateError('pair overlap');
   if(build&&g<=pairGapTolerance)cs.add(_pair(p.unit,g));
   for(var bi=0;bi<2;bi++){
     final b=bodies[bi];
     for(final slot in slots[bi]){
       final i=slot.index,s=slot.scene,local=b.ball.p-slot.offset,bs=slot.bounds;
       final point=R196Segment(local,const V(0,0,0),s.radius);
       for(final fi in slot.near.query(local,s.radius,point,bs)){
         if(!point.retains(bs[fi]))continue;
         if(slot.guards[fi].excludes(local,s.radius+.01,point))continue;
         final f=s.surfaces[fi];
         final foot=f.closest(local),sep=local-foot,gap=sep.length-b.radius;
         if(gap<=1e-6)seenDiagnostic(slot.diagnostics[fi],gap);
         if(gap< -1e-6){overlapDiagnostic={'tick':tick,'time':time,'id':b.id,'face':_meshId(i,f),'gap':gap,'p':b.ball.p.list,'v':b.ball.v.list,'linear':[for(final p in linear){'q':p.q,'speed':p.speed}],'hinges':[for(final h in hinges){'angle':h.angle,'speed':h.omega}]};throw StateError('mesh overlap');}
         if(!build||gap.abs()>1e-6||sep.length==0)continue;
         if(!s.activeFeature(f,foot)&&sep.cross(f.normal).length>1e-5)continue;
         cs.add(_surface(bi,slot.keys[fi].$3,slot.sensors[fi],sep.unit,f.friction,f.rebound,gap:gap,
           dof:i<0?null:_linearDof(plungers.length+i),velocityJac:i<0?null:rails[i].drive.axis));
       }
     }
     for(var i=0;i<hinges.length;i++){
       final h=hinges[i];if(remoteHinge(b.ball,b.radius,h))continue;
       final center=h.closest(b.ball.p,h.angle),sep=b.ball.p-center,gap=sep.length-b.radius-h.radius;
       if(gap<=1e-6)seenGap((b.id,'','hinge:$i'),gap);
       if(gap< -1e-6)throw StateError('hinge overlap');
       if(!build||gap.abs()>1e-6||sep.length==0)continue;
       final n=sep.unit,point=center+n*h.radius;
       final tangent=h is DeckRollover?h.tangentAt(point):V(0,0,h.direction).cross(point-h.pivot);
       cs.add(_surface(bi,'hinge:$i','hinge:$i',n,h.friction,h.rebound,gap:gap,dof:_hingeDof(i),velocityJac:tangent));
     }
     for(var i=0;i<plungers.length;i++){
       final p=plungers[i],sep=b.ball.p-p.center,gap=sep.length-b.radius-p.radius;
       if(gap<=1e-6)seenGap((b.id,'','plunger:$i'),gap);
       if(gap< -1e-6)throw StateError('plunger overlap');
       if(!build||gap.abs()>1e-6||sep.length==0)continue;
       cs.add(_surface(bi,'plunger:$i','plunger:$i',sep.unit,0,p.restitution,gap:gap,dof:_linearDof(i),velocityJac:p.axis));
     }
   }
   if(build)cs.sort((a,b)=>_keyCompare(a.key,b.key));
   // No mesh-contact removal or truncation. Coincident duplicate rows are
   // retained and the original budget rejects over-limit configurations.
   return cs;
 }
 void _advance(double travel){
   for(final b in bodies)b.ball.p=b.ball.p+b.ball.v*travel;
   for(final h in hinges)h.advance(travel);
   for(final p in linear)p.advance(travel);
   time+=travel;
 }
 void step(){
   if(failed)throw StateError('shared table failed');
   try{_step();}catch(_){failed=true;lastEvents=const [];rethrow;}
 }
 void _step(){
   tick++;
   final events=<SharedEvent>[];
   control.beginTick(time,pairTick,hinges,linear);
   for(final b in bodies)b.ball.v=b.ball.v+gravity*pairTick;
   for(final h in hinges)h.accelerate(pairTick);
   for(final p in linear)p.accelerate(pairTick);
   var remaining=pairTick;
   for(var e=0;e<64;e++){
     if(remaining<1e-12){time+=remaining;lastEvents=List.unmodifiable(events);return;}
     var horizon=remaining;
     for(final h in hinges)horizon=m.min(horizon,h.untilStop);
     for(final p in linear)horizon=m.min(horizon,p.untilStop);
     if(horizon<=0)throw StateError('unresolved stop');
     double travel=horizon;
     final earliest=<ContactKey>[];
     void consider(double? t,ContactKey k){
       if(t==null)return;
       if(!t.isFinite||t<0||t>horizon+1e-12)throw StateError('invalid TOI');
       if(t<travel-1e-12){travel=t;earliest.clear();earliest.add(k);}
       else if((t-travel).abs()<=1e-12){travel=m.min(travel,t);earliest.add(k);}
     }
     consider(pairSweep(low,high,horizon)?.seconds,_pairKey);
     for(var bi=0;bi<2;bi++){
       final b=bodies[bi];
       R197D.enter("toi_mesh");
       for(final slot in slots[bi]){
         final s=slot.scene,p=b.ball.p-slot.offset,delta=(b.ball.v-slot.velocity)*horizon;
         final bs=broadphase?slot.bounds:null;
         final segment=R196Segment(p,delta,s.radius);
         final radius=s.radius+delta.length+.01;
         for(final j in bs==null?Iterable<int>.generate(s.surfaces.length):slot.near.query(p,s.radius,segment,bs)){
           if(bs!=null&&!segment.retains(bs[j]))continue;
           if(bs!=null&&slot.guards[j].excludes(p,radius,segment))continue;
           final f=s.surfaces[j],h=sweepTimelineMesh(s,p,delta,f);
           if(h!=null)consider(h.t*horizon,slot.keys[j]);
         }
       }
       R197D.leave("toi_mesh");R197D.enter("toi_hinge");
       for(var i=0;i<hinges.length;i++){
         final h=hinges[i];if(remoteHinge(b.ball,b.radius,h,horizon:horizon))continue;
         final hit=h is DeckRollover?h.sweepInLocalFrame(b.ball,b.radius,horizon):sweepCandidateHinge(b.ball,b.radius,h,horizon);
         if(hit!=null)consider(hit.seconds,(b.id,'','hinge:$i'));
       }
       R197D.leave('toi_hinge');
       for(var i=0;i<plungers.length;i++){
         final p=plungers[i],sep=b.ball.p-p.center;
         if(sep.length>0&&(sep.length-b.radius-p.radius).abs()<1e-7&&(b.ball.v-p.velocity).dot(sep.unit)>=-1e-8)continue;
         final hit=plungerToi(b.ball,b.radius,p,horizon);if(hit!=null)consider(hit,(b.id,'','plunger:$i'));
       }
     }
     // A real drain crossing is an event on this same horizon. Stable IDs
     // record each first crossing only, retain physical body and all DOFs.
     final crossings=<String,double>{};
     for(final b in bodies){
       if(!rearm.isArmed(b.id))continue;
       final crossing=drain?.crossing(b.ball.p,b.ball.v,travel);
       if(crossing!=null)crossings[b.id]=crossing;
     }
     double? first;
     for(final c in crossings.values)if(first==null||c<first)first=c;
     final drainBefore=first!=null&&first<travel;
     if(drainBefore)travel=first!;
     _advance(travel);remaining-=travel;
     for(final b in bodies)if(crossings[b.id]==travel){
       if(!rearm.record(b.id))throw StateError('disarmed crossing scheduled');
       _drainLists.putIfAbsent(b.id,()=>[]).add(BodyDrain(b.id,tick,time,b.ball.p,b.ball.v,b.ball.omega));
     }
     if(drainBefore){_contacts(build:false);continue;}
     if(earliest.isEmpty){_contacts(build:false);continue;}
     final cs=_contacts(),keys=cs.map((c)=>c.key).toSet();
     if(earliest.any((k)=>!keys.contains(k)))throw StateError('TOI witness missing in assembled contacts');
     final pre=velocities,mass=masses;
     final entering=cs.where((c)=>_dot(c.row.normal,pre)<-1e-7).toList();
     if(entering.isEmpty)throw StateError('unresolved entering contact');
     R197D.enter("rows");
     final rows=cs.map((c)=>c.row).toList();
     final physical=List<FrictionConstraint>.of(rows);
     final omitted=<(int,double)>[];
     void stop(int index,bool low){
       final direction=low?1.0:-1.0;
       if(omitCanonicalStop(pre,physical,index)){omitted.add((index,direction));return;}
       final j=List<double>.filled(dim,0),z=List<double>.filled(dim,0);j[index]=direction;rows.add(FrictionConstraint(j,z,z,0,0,stop:true));
     }
     for(var i=0;i<hinges.length;i++){final h=hinges[i];if(h.angle<=h.restAngle)stop(_hingeDof(i),true);else if(h.angle>=h.maxAngle)stop(_hingeDof(i),false);}
     for(var i=0;i<linear.length;i++){final p=linear[i];if(p.q<=p.min)stop(_linearDof(i),true);else if(p.q>=p.max)stop(_linearDof(i),false);}
     final raw=rows.length+omitted.length;
     P3bPrecision.tick=tick;
     final strictRows={for(final c in cs)if(c.gap< -5e-7)rows.indexOf(c.row)};
     R197D.leave("rows");
     P4bFallback.tick=tick;P4bFallback.time=time;
       IslandResult solved;
       List<Object?> keysForRows()=>[for(final r in rows)cs.any((c)=>identical(c.row,r))?[for(final c in cs.where((c)=>identical(c.row,r)))[c.key.$1,c.key.$2,c.key.$3,c.sensor]]:null];
       try{solved=solveContactIslands(pre,mass,owners,rows,strictRows:strictRows,rowKeys:keysForRows);}
       on StateError catch(e,st){
        constraintFault={'tick':tick,'time':time,'horizon':horizon,'travel':travel,'remaining':remaining,'error':e.message,'stack':st.toString(),'pre':pre,'mass':mass,'rows':[for(var j=0;j<rows.length;j++){'key':keysForRows()[j],'normal':rows[j].normal,'t1':rows[j].t1,'t2':rows[j].t2,'mu':rows[j].mu,'restitution':rows[j].restitution,'stop':rows[j].stop}],'bodies':[for(final b in bodies){'id':b.id,'p':b.ball.p.list,'v':b.ball.v.list,'w':b.ball.omega.list}],'fallbackFailure':P4bFallback.failure};
        rethrow;
       }
     R197D.enter("finish");
     final out=solved.velocity;
     for(final (i,direction) in omitted){if(i<12||out[i]!=pre[i]||direction*out[i]<0)throw StateError('independent stop changed');}
     if(out.any((v)=>!v.isFinite)||rows.any((r)=>_dot(r.normal,out)<-1e-6)){
       constraintFault={
         'tick':tick,'time':time,'horizon':horizon,'travel':travel,'remaining':remaining,
         'earliest':[for(final k in earliest)[k.$1,k.$2,k.$3]],
         'bodies':[for(final b in bodies){'id':b.id,'p':b.ball.p.list,'v':b.ball.v.list,'w':b.ball.omega.list}],
         'hinges':[for(final h in hinges){'angle':h.angle,'speed':h.omega}],
         'linear':[for(final p in linear){'q':p.q,'speed':p.speed}],
         'pre':pre,'mass':mass,'out':out,'owners':owners,
         'islands':[for(final i in solved.islands)i.json()],
         'rows':[for(final r in rows){'key':cs.any((c)=>identical(c.row,r))?[for(final c in cs.where((c)=>identical(c.row,r))) [c.key.$1,c.key.$2,c.key.$3,c.sensor]]:null,
             'normal':r.normal,'t1':r.t1,'t2':r.t2,'mu':r.mu,'restitution':r.restitution,'stop':r.stop,'before':_dot(r.normal,pre),'after':_dot(r.normal,out)}],
         'omittedStops':[for(final (i,direction) in omitted)List<double>.generate(dim,(j)=>j==i?direction:0.0)]};
       throw StateError('unresolved coupled constraint');
     }
     double energy(List<double> v){double e=0;for(var i=0;i<dim;i++)e+=.5*mass[i]*v[i]*v[i];return e;}
     final before=energy(pre),after=energy(out);
     if(after>before+1e-7*m.max(1,before))throw StateError('nonpassive coupled impact');
     maxImpactEnergyGain=m.max(maxImpactEnergyGain,(after-before)/m.max(1,before));
     for(var i=0;i<2;i++){bodies[i].ball.v=V(out[6*i],out[6*i+1],out[6*i+2]);bodies[i].ball.omega=V(out[6*i+3],out[6*i+4],out[6*i+5]);}
     for(var i=0;i<hinges.length;i++){
       final h=hinges[i];h.omega=out[_hingeDof(i)];
       if(h.angle<=h.restAngle&&h.omega<0||h.angle>=h.maxAngle&&h.omega>0)h.omega=0;
     }
     for(var i=0;i<linear.length;i++){linear[i].speed=out[_linearDof(i)];linear[i].clampStop();}
     for(final c in entering)if(c.sensor!=null)control.observe(c.sensor!,time);
     events.add(SharedEvent(tick,time,List.unmodifiable(cs.map((c)=>c.key)),List.unmodifiable(entering.map((c)=>c.key)),Map.unmodifiable({for(final c in cs)if(c.sensor!=null)c.key:c.sensor!}),raw,rows.length,omitted.length,solved.islands));
     R197D.leave("finish");
   }
   throw StateError('shared event budget');
 }
}

