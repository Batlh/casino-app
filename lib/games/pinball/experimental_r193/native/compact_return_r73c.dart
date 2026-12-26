import 'dart:math' as m;
import 'spatial.dart';
import 'upper_join_r53.dart';
import 'aperture_r70.dart';
import 'unified_mechanisms.dart';
import 'plunger.dart';

/// Exploratory compact underdeck route: gravity funnel -> continuous chute ->
/// single lift under the genuine shooter floor aperture. All dimensions are
/// virtual laboratory geometry, not measured physical machine dimensions.
class CompactReturnR73C {
 final JoinedUpper lab;
 final ApertureLayout aperture;
 final double stroke;
 CompactReturnR73C(this.lab,{this.stroke=260}):aperture=ApertureLayout(lab);
 V xy(V v)=>V(v.x,v.y,0);
 V get finalHead => (xy(aperture.mapped(0,0))-xy(aperture.mapped(1,0))).unit;
 V get end=>aperture.mapped(ApertureLayout.u1,0)+V(0,0,-stroke);
 final start=const V(450,0,-195);
 V get p1=>const V(410,225,0);
 V get p2=>xy(end)-finalHead*90;
 V curve(double t){final a=1-t;return xy(start)*(a*a*a)+p1*(3*a*a*t)+p2*(3*a*t*t)+xy(end)*(t*t*t);}
 V tangent(double t){final a=1-t;return ((p1-xy(start))*(3*a*a)+(p2-p1)*(6*a*t)+(xy(end)-p2)*(3*t*t)).unit;}
 V side(V f)=>V(-f.y,f.x,0);
 void quad(List<Triangle> fs,String n,V a,V b,V c,V d,{double mu=.22,double r=0}){
  fs.add(Triangle('$n:a',a,b,c,r,friction:mu,partId:n));fs.add(Triangle('$n:b',a,c,d,r,friction:mu,partId:n));
 }
 List<Triangle> route(){
  final fs=<Triangle>[];final f=tangent(0),s=side(f);
  List<V> ring(double h,double z)=>[for(final (a,b) in [(-1,-1),(1,-1),(1,1),(-1,1)]) V(start.x,start.y,z)+f*(h*a)+s*(h*b)];
  final rim=ring(170,-100),top=ring(170,-65),out=ring(17,-165);
  for(int i=0;i<4;i++){final j=(i+1)%4;quad(fs,'compact:funnel:$i',rim[i],rim[j],out[j],out[i],mu:.25);quad(fs,'compact:funnelwall:$i',rim[i],top[i],top[j],rim[j],mu:0);}
  // Route stations with shared mesh vertices; the final station is the actual
  // front edge of the aperture at bottom stroke. No arbitrary catch teleport.
  final centers=<V>[start-f*35+const V(0,0,4),for(int i=0;i<=80;i++)curve(i/80)+V(0,0,start.z+(end.z-start.z)*i/80)];
  final directions=<V>[f,for(int i=0;i<=80;i++)tangent(i/80)];
  final left=<V>[],right=<V>[],ups=<V>[];
  for(int i=0;i<centers.length;i++){final t=(i-1).clamp(0,80)/80;final q=(t/.12).clamp(0.0,1.0),h=20+20*m.pow(1-q,2)-(20-ApertureLayout.half)*m.pow(t,5);final d=side(directions[i]);left.add(centers[i]+d*h);right.add(centers[i]-d*h);ups.add(V(0,0,8+27*q));}
  // Exact seam endpoints, preserving orientation.
  final a=aperture.mapped(ApertureLayout.u1,-ApertureLayout.half)+V(0,0,-stroke),b=aperture.mapped(ApertureLayout.u1,ApertureLayout.half)+V(0,0,-stroke);
  if((left.last-a).length<(left.last-b).length){left[left.length-1]=a;right[right.length-1]=b;}else{left[left.length-1]=b;right[right.length-1]=a;}
  const up=V(0,0,35);
  for(int i=0;i<left.length-1;i++){
   quad(fs,'compact:chute:$i',left[i],right[i],right[i+1],left[i+1],mu:i<12?0:.14);
   quad(fs,'compact:left:$i',left[i],left[i+1],left[i+1]+ups[i+1],left[i]+ups[i],mu:0);
   quad(fs,'compact:right:$i',right[i],right[i]+ups[i],right[i+1]+ups[i+1],right[i+1],mu:0);
  }
  quad(fs,'compact:rearstop',left.first,left.first+up,right.first+up,right.first,mu:0);
  // Bottom access through the front of the aperture shaft. The wall is only
  // present above the real entry opening; three other sides guide the lift.
  final corners=[aperture.mapped(ApertureLayout.u0,-ApertureLayout.half),aperture.mapped(ApertureLayout.u1,-ApertureLayout.half),aperture.mapped(ApertureLayout.u1,ApertureLayout.half),aperture.mapped(ApertureLayout.u0,ApertureLayout.half)];
  final along=(xy(aperture.mapped(1,0))-xy(aperture.mapped(0,0))).unit,across=(xy(aperture.mapped(0,1))-xy(aperture.mapped(0,0))).unit;
  V shaftCorner(int i,double z,double margin){
   final su=i==0||i==3?-1.0:1.0,sy=i<2?-1.0:1.0;
   return corners[i]+V(0,0,z)+along*(su*margin)+across*(sy*margin);
  }
  // Physical relieved guide: exact bottom and top opening, slightly roomier
  // shaft midsection. The finite ball does not need to squeeze along a
  // numerically tangent rear/side wall for all 260 mm of lift.
  for(int i=0;i<4;i++){
   final j=(i+1)%4;final levels=[(i==1?-stroke+35:-stroke,i==1 ? .7 : 0.0),(-stroke+40,.8),(-20.0,.8),(0.0,0.0)];
   for(int k=0;k<levels.length-1;k++){final (z0,m0)=levels[k];final (z1,m1)=levels[k+1];quad(fs,'compact:shaft:$i:$k',shaftCorner(i,z0,m0),shaftCorner(j,z0,m0),shaftCorner(j,z1,m1),shaftCorner(i,z1,m1),mu:0);}
  }
  return fs;
 }
 CoupledMeshRail lift()=>CoupledMeshRail(Scene(10,aperture.plate()),PinballPlunger(origin:V(0,0,-stroke),axis:const V(0,0,1),mass:.5,radius:1,min:0,max:stroke,equilibrium:0,spring:0,damping:60,restitution:0,q:0));
}
