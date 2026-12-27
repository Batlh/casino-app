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

typedef ContactKey=(String,String,String);
int _keyCompare(ContactKey a,ContactKey b){
 final x=a.$1.compareTo(b.$1);if(x!=0)return x;
 final y=a.$2.compareTo(b.$2);return y!=0?y:a.$3.compareTo(b.$3);
}
class SharedEvent {
 final int tick;final double time;
 final List<ContactKey> contacts,entering;
 final int rawRows,solvedRows,omittedStops;
 const SharedEvent(this.tick,this.time,this.contacts,this.entering,this.rawRows,this.solvedRows,this.omittedStops);
 Map<String,Object> json()=>{'tick':tick,'time':time,'contacts':[for(final c in contacts)[c.$1,c.$2,c.$3]],
  'entering':[for(final c in entering)[c.$1,c.$2,c.$3]],'rawRows':rawRows,'solvedRows':solvedRows,'omittedStops':omittedStops};
}
class _C {
 final ContactKey key;
 final String? sensor;
 final FrictionConstraint row;
 _C(this.key,this.sensor,this.row);
}
/// Independent two-ball R81-style laboratory with actual finite-inertia
/// hinge/plunger/rail and actual triangle meshes. No rules/drain/re-serve.
/// Both Ball instances share one event horizon and one generalized solve.
/// Deliberately bounded by the existing <=16 DOF / <=10 constraint solver.
class SharedR81TwoBall {
 final Scene scene;
 final PairBody low,high;
 final MechanicControl control;
 final V gravity;
 final List<Flipper> hinges;
 final List<PinballPlunger> plungers;
 final List<CoupledMeshRail> rails;
 final double pairMu,pairRebound;
 final bool broadphase;
 late final List<PinballPlunger> linear;
 final _bounds=<Scene,List<R196Bounds>>{};
 int tick=0;
 double time=0;
 bool failed=false;
 double maxImpactEnergyGain=0;
 List<SharedEvent> lastEvents=const [];
 List<PairBody> get bodies=>[low,high];
 int get dim=>12+hinges.length+linear.length;
 SharedR81TwoBall._(this.scene,this.low,this.high,this.control,this.gravity,this.hinges,this.plungers,this.rails,this.pairMu,this.pairRebound,this.broadphase){
   linear=List.unmodifiable([...plungers,...rails.map((r)=>r.drive)]);
   if(dim>16||linear.toSet().length!=linear.length||hinges.toSet().length!=hinges.length)throw ArgumentError('shared DOF budget <=16 / unique actuators');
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
 factory SharedR81TwoBall(Scene scene,PairBody a,PairBody b,{MechanicControl? control,V gravity=const V(0,0,-9810),
  List<Flipper> hinges=const [],List<PinballPlunger> plungers=const [],List<CoupledMeshRail> rails=const [],
  double pairMu=0,double pairRebound=1,bool broadphase=true}){
  final (l,h)=a.id.compareTo(b.id)<0?(a,b):(b,a);
  return SharedR81TwoBall._(scene,l,h,control??MechanicControl([]),gravity,List.unmodifiable(hinges),List.unmodifiable(plungers),List.unmodifiable(rails),pairMu,pairRebound,broadphase);
 }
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
 _C _surface(int bi,String id,String sensor,V n,double mu,double e,{int? dof,V? velocityJac}){
   final b=bodies[bi];final arm=n*(-b.radius);
   List<double> jac(V d){
     final j=List<double>.filled(dim,0);_put(j,bi*6,d);_put(j,bi*6+3,arm.cross(d));
     if(dof!=null)j[dof]=-d.dot(velocityJac!);
     return j;
   }
   final (t,u)=_tangents(n);
   return _C((b.id,'',id),sensor,FrictionConstraint(jac(n),jac(t),jac(u),mu,e));
 }
 _C _pair(V n){
   final a=low.radius,b=high.radius;
   List<double> jac(V d){
     final j=List<double>.filled(dim,0);
     _put(j,0,d*(-1));_put(j,3,(n*a).cross(d)*(-1));
     _put(j,6,d);_put(j,9,(n*(-b)).cross(d));
     return j;
   }
   final (t,u)=_tangents(n);
   return _C(_pairKey,null,FrictionConstraint(jac(n),jac(t),jac(u),pairMu,pairRebound));
 }
 List<_C> _contacts(){
   final cs=<_C>[];
   final p=high.ball.p-low.ball.p,g=p.length-low.radius-high.radius;
   if(g< -pairGapTolerance)throw StateError('pair overlap');
   if(g<=pairGapTolerance)cs.add(_pair(p.unit));
   for(var bi=0;bi<2;bi++){
     final b=bodies[bi];
     for(final (i,s,o,_) in _meshes()){
       final local=b.ball.p-o;
       for(final f in s.surfaces){
         final foot=f.closest(local),sep=local-foot,gap=sep.length-b.radius;
         if(gap< -1e-6)throw StateError('mesh overlap');
         if(gap.abs()>1e-6||sep.length==0)continue;
         if(!s.activeFeature(f,foot)&&sep.cross(f.normal).length>1e-5)continue;
         cs.add(_surface(bi,_meshId(i,f),_meshSensor(i,f),sep.unit,f.friction,f.rebound,
           dof:i<0?null:_linearDof(plungers.length+i),velocityJac:i<0?null:rails[i].drive.axis));
       }
     }
     for(var i=0;i<hinges.length;i++){
       final h=hinges[i],center=h.closest(b.ball.p,h.angle),sep=b.ball.p-center,gap=sep.length-b.radius-h.radius;
       if(gap< -1e-6)throw StateError('hinge overlap');
       if(gap.abs()>1e-6||sep.length==0)continue;
       final n=sep.unit,point=center+n*h.radius;
       final tangent=h is DeckRollover?h.tangentAt(point):V(0,0,h.direction).cross(point-h.pivot);
       cs.add(_surface(bi,'hinge:$i','hinge:$i',n,h.friction,h.rebound,dof:_hingeDof(i),velocityJac:tangent));
     }
     for(var i=0;i<plungers.length;i++){
       final p=plungers[i],sep=b.ball.p-p.center,gap=sep.length-b.radius-p.radius;
       if(gap< -1e-6)throw StateError('plunger overlap');
       if(gap.abs()>1e-6||sep.length==0)continue;
       cs.add(_surface(bi,'plunger:$i','plunger:$i',sep.unit,0,p.restitution,dof:_linearDof(i),velocityJac:p.axis));
     }
   }
   cs.sort((a,b)=>_keyCompare(a.key,b.key));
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
     for(final b in bodies){
       for(final (i,s,o,v) in _meshes()){
         final p=b.ball.p-o,delta=(b.ball.v-v)*horizon;
         final bs=broadphase?_bounds.putIfAbsent(s,()=>[for(final f in s.surfaces)R196Bounds(f)]):null;
         final segment=R196Segment(p,delta,s.radius);
         for(var j=0;j<s.surfaces.length;j++){
           if(bs!=null&&!segment.retains(bs[j]))continue;
           final f=s.surfaces[j],h=sweepTimelineMesh(s,p,delta,f);
           consider(h==null?null:h.t*horizon,(b.id,'',_meshId(i,f)));
         }
       }
       for(var i=0;i<hinges.length;i++){
         final h=hinges[i],hit=h is DeckRollover?h.sweepInLocalFrame(b.ball,b.radius,horizon):sweepCandidateHinge(b.ball,b.radius,h,horizon);
         consider(hit?.seconds,(b.id,'','hinge:$i'));
       }
       for(var i=0;i<plungers.length;i++){
         final p=plungers[i],sep=b.ball.p-p.center;
         if(sep.length>0&&(sep.length-b.radius-p.radius).abs()<1e-7&&(b.ball.v-p.velocity).dot(sep.unit)>=-1e-8)continue;
         consider(plungerToi(b.ball,b.radius,p,horizon),(b.id,'','plunger:$i'));
       }
     }
     _advance(travel);remaining-=travel;
     if(earliest.isEmpty){_contacts();continue;}
     final cs=_contacts(),keys=cs.map((c)=>c.key).toSet();
     if(earliest.any((k)=>!keys.contains(k)))throw StateError('TOI witness missing in assembled contacts');
     final pre=velocities,mass=masses;
     final entering=cs.where((c)=>_dot(c.row.normal,pre)<-1e-7).toList();
     if(entering.isEmpty)throw StateError('unresolved entering contact');
     final rows=cs.map((c)=>c.row).toList();
     void stop(int index,bool low){final j=List<double>.filled(dim,0),z=List<double>.filled(dim,0);j[index]=low?1:-1;rows.add(FrictionConstraint(j,z,z,0,0,stop:true));}
     for(var i=0;i<hinges.length;i++){final h=hinges[i];if(h.angle<=h.restAngle)stop(_hingeDof(i),true);else if(h.angle>=h.maxAngle)stop(_hingeDof(i),false);}
     for(var i=0;i<linear.length;i++){final p=linear[i];if(p.q<=p.min)stop(_linearDof(i),true);else if(p.q>=p.max)stop(_linearDof(i),false);}
     final raw=rows.length,omitted=redundantAdmissibleStops(pre,rows);
     for(final row in omitted)rows.remove(row);
     if(rows.length>10)throw StateError('shared contact budget <=10');
     final out=rows.any((c)=>c.mu>0)?solveR40(pre,mass,rows).velocity:resolveImpactTargets(pre,mass,[for(final c in rows)NormalConstraint(c.normal,c.restitution,mechanicalStop:c.stop)]);
     for(final c in omitted){final i=c.normal.indexWhere((v)=>v!=0);if(i<12||out[i]!=pre[i]||c.normal[i]*out[i]<0)throw StateError('independent stop changed');}
     if(out.any((v)=>!v.isFinite)||rows.any((r)=>_dot(r.normal,out)<-1e-6))throw StateError('unresolved coupled constraint');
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
     events.add(SharedEvent(tick,time,List.unmodifiable(cs.map((c)=>c.key)),List.unmodifiable(entering.map((c)=>c.key)),raw,rows.length,omitted.length));
   }
   throw StateError('shared event budget');
 }
}
