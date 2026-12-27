import 'dart:math' as m;
import 'spatial.dart';

/// Bounds only: original Scene, triangle order and narrow phase are unchanged.
/// Fallback to the complete narrow phase outside bounded numerical domain
/// or on numerically ill-conditioned triangles. All units mm.
class R196Bounds {
  static const limit=4096.0;
  static const pad=2.0; // includes 1e-6 acceptance band and roundoff budget.
  final double minX,maxX,minY,maxY,minZ,maxZ;
  final bool safe;
  R196Bounds(Triangle t):
    minX=m.min(t.a.x,m.min(t.b.x,t.c.x)),
    maxX=m.max(t.a.x,m.max(t.b.x,t.c.x)),
    minY=m.min(t.a.y,m.min(t.b.y,t.c.y)),
    maxY=m.max(t.a.y,m.max(t.b.y,t.c.y)),
    minZ=m.min(t.a.z,m.min(t.b.z,t.c.z)),
    maxZ=m.max(t.a.z,m.max(t.b.z,t.c.z)),
    safe=_conditioned(t);
  static bool bounded(V p)=>p.finite&&p.x.abs()<=limit&&p.y.abs()<=limit&&p.z.abs()<=limit;
  static bool _conditioned(Triangle t) {
    if(!bounded(t.a)||!bounded(t.b)||!bounded(t.c))return false;
    final ab=t.b-t.a, ac=t.c-t.a, bc=t.c-t.b;
    final side2=m.max(ab.dot(ab),m.max(ac.dot(ac),bc.dot(bc)));
    final cross=ab.cross(ac), area2=cross.dot(cross);
    // Extremely loose determinant error envelope for Ericson's dot-products
    // and products/subtractions in a bounded coordinate domain.
    final e=4096*2.220446049250313e-16*side2*3*4*limit*limit;
    return area2.isFinite && area2>32*e && 16*m.sqrt(side2)*e/area2<.25;
  }
}
class R196Segment {
  final bool safe;
  final double minX,maxX,minY,maxY,minZ,maxZ;
  R196Segment._(this.safe,this.minX,this.maxX,this.minY,this.maxY,this.minZ,this.maxZ);
  factory R196Segment(V p,V delta,double radius){
    final end=p+delta, r=radius+R196Bounds.pad;
    if(!R196Bounds.bounded(p)||!R196Bounds.bounded(end)||!delta.finite||
        !r.isFinite||radius<=0||radius>R196Bounds.limit)
      return R196Segment._(false,0,0,0,0,0,0);
    return R196Segment._(true,m.min(p.x,end.x)-r,m.max(p.x,end.x)+r,
        m.min(p.y,end.y)-r,m.max(p.y,end.y)+r,m.min(p.z,end.z)-r,m.max(p.z,end.z)+r);
  }
  bool retains(R196Bounds b)=>!safe||!b.safe||
      !(maxX<b.minX||minX>b.maxX||maxY<b.minY||minY>b.maxY||maxZ<b.minZ||minZ>b.maxZ);
}

/// Original index order, exact retains remains mandatory on each candidate.
class R196Neighborhood {
 R196Segment? outer;
 List<int>? list;
 bool _contains(R196Segment a,R196Segment b)=>a.safe&&b.safe&&a.minX<=b.minX&&a.maxX>=b.maxX&&a.minY<=b.minY&&a.maxY>=b.maxY&&a.minZ<=b.minZ&&a.maxZ>=b.maxZ;
 Iterable<int> query(V center,double radius,R196Segment segment,List<R196Bounds> bounds){
  if(outer!=null&&list!=null&&_contains(outer!,segment))return list!;
  final next=R196Segment(center,const V(0,0,0),radius+8);
  if(!_contains(next,segment))return Iterable<int>.generate(bounds.length);
  outer=next;list=[for(var i=0;i<bounds.length;i++)if(next.retains(bounds[i]))i];
  return list!;
 }
}

/// A2: conservative box and plane distance lower bounds; fall back outside
/// original bounded/conditioned domain. Margin is 0.01 mm above narrow guard.
class R196FaceGuard {
 final R196Bounds bounds;
 final double nx,ny,nz,ax,ay,az;
 R196FaceGuard(Triangle f,this.bounds):nx=f.normal.x,ny=f.normal.y,nz=f.normal.z,ax=f.a.x,ay=f.a.y,az=f.a.z;
 bool excludes(V p,double r,R196Segment query){
  if(!bounds.safe||!query.safe||!p.finite||!r.isFinite||r<=0)return false;
  final dx=p.x<bounds.minX?bounds.minX-p.x:p.x>bounds.maxX?p.x-bounds.maxX:0.0;
  final dy=p.y<bounds.minY?bounds.minY-p.y:p.y>bounds.maxY?p.y-bounds.maxY:0.0;
  final dz=p.z<bounds.minZ?bounds.minZ-p.z:p.z>bounds.maxZ?p.z-bounds.maxZ:0.0;
  final sq=dx*dx+dy*dy+dz*dz,rr=r*r;
  final plane=(p.x-ax)*nx+(p.y-ay)*ny+(p.z-az)*nz;
  if(!sq.isFinite||!rr.isFinite||!plane.isFinite)return false;
  return sq>rr||plane.abs()>r;
 }
}
