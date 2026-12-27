import 'dart:math' as m;
import 'spatial.dart';
import 'generalized_manifold.dart';
import 'impact_restitution.dart';

/// Bounded, frictionless two-body component; not a new game/table engine.
/// Uses the existing Ball state and normal manifold solver. mm, s, kg.
const pairTick=0.001;
const pairGapTolerance=1e-6;
const pairTimeTolerance=1e-12;
const pairVelocityTolerance=1e-6;
bool _bounded(V v,double limit)=>v.finite&&v.x.abs()<=limit&&v.y.abs()<=limit&&v.z.abs()<=limit;
void _finiteBody(PairBody b){
  if(!_bounded(b.ball.p,1e6)||!_bounded(b.ball.v,1e8)||!b.ball.omega.finite||
      !b.radius.isFinite||b.radius<.01||b.radius>4096||
      b.ball.mass<1e-6||b.ball.mass>1e6||!b.ball.mass.isFinite)
    throw ArgumentError('pair numerical domain');
}
class PairBody {
  final String id;
  final Ball ball;
  final double radius;
  PairBody(this.id,this.ball,this.radius){
    if(id.isEmpty)throw ArgumentError('body id');
    _finiteBody(this);
  }
}
(PairBody,PairBody) _ordered(PairBody a,PairBody b){
  if(a.id==b.id||identical(a.ball,b.ball))throw ArgumentError('unique ball IDs and identity');
  _finiteBody(a);_finiteBody(b);
  return a.id.compareTo(b.id)<0?(a,b):(b,a);
}
void _horizon(double h){
  if(!h.isFinite||h<0||h>pairTick+pairTimeTolerance)throw ArgumentError('fixed tick horizon');
}
class PairHit {
  final PairBody low,high;
  final double seconds;
  final V normal;
  const PairHit(this.low,this.high,this.seconds,this.normal);
}
/// Earliest entering sphere-sphere root for uniform motion over one event horizon.
/// Exact tangent has no inward impulse, hence no new collision event. Sub-tolerance
/// initial penetration is treated as touch; deeper overlap stops explicitly.
/// Uses projected closest distance and stable root c/(-b+sqrt(discriminant)).
PairHit? pairSweep(PairBody x,PairBody y,double horizon){
  _horizon(horizon);
  final (a,b)=_ordered(x,y);
  final p=b.ball.p-a.ball.p,v=b.ball.v-a.ball.v,r=a.radius+b.radius;
  final dist=p.length;
  if(dist<r-pairGapTolerance)throw StateError('initial pair overlap');
  if(dist<=r+pairGapTolerance){
    final n=p.unit;
    if(v.dot(n)<-pairVelocityTolerance)return PairHit(a,b,0,n);
    return null;
  }
  if(horizon==0)return null;
  final speed2=v.dot(v), pv=p.dot(v);
  if(speed2==0||pv>=0)return null;
  final tc=-pv/speed2;
  if(tc>horizon&&(p+v*horizon).length>r+pairGapTolerance)return null;
  final closest=p+v*tc, gap2=(r-closest.length)*(r+closest.length);
  if(gap2<=0)return null;
  final denom=-pv+m.sqrt(speed2*gap2);
  if(denom<=0||!denom.isFinite)throw StateError('invalid pair root');
  final seconds=(dist-r)*(dist+r)/denom;
  if(seconds<0||seconds>horizon+pairTimeTolerance)return null;
  final t=m.min(seconds,horizon), d=p+v*t;
  if((d.length-r).abs()>pairGapTolerance)throw StateError('uncertain pair root');
  final n=d.unit;
  if(v.dot(n)>=-pairVelocityTolerance)return null;
  return PairHit(a,b,t,n);
}
void _restitution(double e){
  if(!e.isFinite||e<0||e>1)throw ArgumentError('restitution');
}
/// Standalone pair-only normal impulse, equal/opposite on centers.
double applyPairImpulse(PairBody x,PairBody y,double e){
  _restitution(e);
  final (a,b)=_ordered(x,y);
  final p=b.ball.p-a.ball.p;
  if((p.length-a.radius-b.radius).abs()>pairGapTolerance)throw StateError('pair not touching');
  final n=p.unit,vn=(b.ball.v-a.ball.v).dot(n);
  if(vn>=-pairVelocityTolerance)return 0;
  final j=-(1+e)*vn/(1/a.ball.mass+1/b.ball.mass);
  a.ball.v=a.ball.v+n*(-j/a.ball.mass);
  b.ball.v=b.ball.v+n*(j/b.ball.mass);
  return j;
}
/// Infinite stationary inward-facing plane dot(n,p)>=offset+r.
/// Smooth, immovable; external impulse means ball momentum alone need not conserve.
class PairWall {
  final String id;final V inward;final double offset,restitution;
  PairWall(this.id,this.inward,this.offset,this.restitution){
    if(id.isEmpty||!inward.finite||(inward.length-1).abs()>1e-10||
      !offset.isFinite||offset.abs()>1e6)throw ArgumentError('wall');
    _restitution(restitution);
  }
  double gap(PairBody b)=>inward.dot(b.ball.p)-offset-b.radius;
  double? sweep(PairBody b,double h){
    final g=gap(b),vn=inward.dot(b.ball.v);
    if(g< -pairGapTolerance)throw StateError('initial wall overlap');
    if(vn>=-pairVelocityTolerance)return null;
    if(g<=pairGapTolerance)return 0;
    final t=-g/vn;
    return t<=h+pairTimeTolerance?m.min(t,h):null;
  }
}
class _Contact {
  final (int,String,String) key;
  final List<double> jacobian;
  final double restitution;
  _Contact(this.key,this.jacobian,this.restitution);
}
int _compare(_Contact a,_Contact b){
  final k=a.key.$1.compareTo(b.key.$1);
  if(k!=0)return k;
  final x=a.key.$2.compareTo(b.key.$2);return x!=0?x:a.key.$3.compareTo(b.key.$3);
}
class PairEvent {
  final int tick;
  final double offsetSeconds;
  final List<(int,String,String)> contacts;
  const PairEvent(this.tick,this.offsetSeconds,this.contacts);
  Map<String,Object> json()=>{'tick':tick,'offsetSeconds':offsetSeconds,
    'contacts':[for(final c in contacts)[c.$1,c.$2,c.$3]]};
}
/// Actual two spheres share one timeline and solve simultaneous pair/wall
/// constraints together. No cloned independent boards. No gravity/friction,
/// no actuators or return rules; this is a small integration witness.
class PairArena {
  final PairBody low,high;
  final List<PairWall> walls;
  final double restitution;
  int tick=0;
  bool failed=false;
  List<PairEvent> lastEvents=const [];
  PairArena._(this.low,this.high,this.walls,this.restitution);
  factory PairArena(PairBody a,PairBody b,{List<PairWall> walls=const [],double restitution=1}){
    _restitution(restitution);
    final (x,y)=_ordered(a,b);
    final ws=[...walls]..sort((a,b)=>a.id.compareTo(b.id));
    if(ws.map((w)=>w.id).toSet().length!=ws.length||ws.length>4)throw ArgumentError('unique <=4 walls');
    return PairArena._(x,y,List.unmodifiable(ws),restitution);
  }
  List<PairBody> get bodies=>[low,high];
  V get momentum=>low.ball.v*low.ball.mass+high.ball.v*high.ball.mass;
  double get energy=>.5*(low.ball.mass*low.ball.v.dot(low.ball.v)+high.ball.mass*high.ball.v.dot(high.ball.v));
  void _advance(double t){for(final b in bodies)b.ball.p=b.ball.p+b.ball.v*t;}
  List<_Contact> _contacts(){
    final out=<_Contact>[];
    final p=high.ball.p-low.ball.p,r=low.radius+high.radius;
    final g=p.length-r;
    if(g< -pairGapTolerance)throw StateError('pair penetration after advance');
    if(g<=pairGapTolerance){
      final n=p.unit;
      out.add(_Contact((0,low.id,high.id),[-n.x,-n.y,-n.z,n.x,n.y,n.z],restitution));
    }
    for(var i=0;i<2;i++){
      final b=bodies[i];
      for(final w in walls){
        final g=w.gap(b);
        if(g< -pairGapTolerance)throw StateError('wall penetration after advance');
        if(g<=pairGapTolerance){
          final n=w.inward,j=List<double>.filled(6,0);
          j[i*3]=n.x;j[i*3+1]=n.y;j[i*3+2]=n.z;
          out.add(_Contact((1,b.id,w.id),j,w.restitution));
        }
      }
    }
    out.sort(_compare);
    return out;
  }
  void step(){
    if(failed)throw StateError('pair arena failed');
    try{_step();}catch(_){failed=true;lastEvents=const [];rethrow;}
  }
  void _step(){
    tick++;final events=<PairEvent>[];
    double remaining=pairTick,elapsed=0;
    for(var iteration=0;iteration<64;iteration++){
      double? t=pairSweep(low,high,remaining)?.seconds;
      for(final b in bodies)for(final w in walls){
        final q=w.sweep(b,remaining);
        if(q!=null&&(t==null||q<t))t=q;
      }
      if(t==null){_advance(remaining);_contacts();lastEvents=List.unmodifiable(events);return;}
      _advance(t);remaining-=t;elapsed+=t;
      final cs=_contacts();
      if(cs.isEmpty||cs.length>9)throw StateError('pair arena contact budget');
      final v=[...low.ball.v.list,...high.ball.v.list],mass=[
        for(final b in bodies)...List<double>.filled(3,b.ball.mass)];
      double dot(List<double> a,List<double>b){
        double x=0;for(var i=0;i<a.length;i++)x+=a[i]*b[i];return x;
      }
      if(!cs.any((c)=>dot(c.jacobian,v)<-pairVelocityTolerance))throw StateError('no entering contact');
      final before=energy;
      final out=resolveImpactTargets(v,mass,[for(final c in cs)NormalConstraint(c.jacobian,c.restitution)]);
      if(out.any((v)=>!v.isFinite))throw StateError('nonfinite contact');
      if(cs.any((c)=>dot(c.jacobian,out)<-pairVelocityTolerance))throw StateError('unresolved inward contact');
      low.ball.v=V(out[0],out[1],out[2]);high.ball.v=V(out[3],out[4],out[5]);
      if(energy>before+1e-7*m.max(1,before))throw StateError('nonpassive pair arena');
      events.add(PairEvent(tick,elapsed,List.unmodifiable(cs.map((c)=>c.key))));
      if(remaining<=pairTimeTolerance){if(remaining>0)_advance(remaining);_contacts();lastEvents=List.unmodifiable(events);return;}
    }
    throw StateError('pair arena event budget');
  }
}
