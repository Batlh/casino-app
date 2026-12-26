import 'dart:math' as m;
import 'spatial.dart';
import 'hinge.dart';
import 'upper_join_r53.dart';
import 'r71_pivot_mechanisms.dart' show PivotEvent;

/// Adapt R71 OneWayGate angular travel/stop/sensor to the actual R75
/// straight shooter mouth. World-Z pivot: horizontal lane flap, not a
/// claim to be the old vertical wire. No powered input or ball writes.
class MountedLaneGate extends Flipper {
 static const station=50.0, lateral=13.0, armLength=15.0, armRadius=1.0;
 static const springRate=7.5, damper=.5, moment=.75;
 final List<PivotEvent> events=[];
 final V forward, inward;
 double _clock=0;
 MountedLaneGate._(V pivot,double q, this.forward,this.inward,{required bool blocked})
    :super(pivot:pivot,length:armLength,radius:armRadius,inertia:moment,
      restAngle:q,maxAngle:q+(blocked ? .001 : m.pi/2),spring:springRate,damping:damper,
      drive:0,rebound:.2,direction:1);
 factory MountedLaneGate(JoinedUpper lab,{bool blocked=false}){
  final a=lab.map(lab.lane.point(station,lateral,10));
  final f=lab.map(lab.lane.point(station+1,0,10))-lab.map(lab.lane.point(station,0,10));
  final i=lab.map(lab.lane.point(station,-15,10))-lab.map(lab.lane.point(station,15,10));
  final forward=V(f.x,f.y,0).unit,inward=V(i.x,i.y,0).unit;
  if(inward.cross(forward).z<.999999)throw StateError('incorrect mount direction');
  return MountedLaneGate._(a,m.atan2(inward.y,inward.x),forward,inward,blocked:blocked);
 }
 double get opening=>angle-restAngle;
 @override void advance(double dt){
  final a=angle,w=omega;
  super.advance(dt);
  final b=angle,mark=restAngle+m.pi/4;
  if(a<mark&&b>=mark&&w>0)events.add(PivotEvent('gate-open-switch',_clock+(mark-a)/w,mark,w,1));
  if(a>mark&&b<=mark&&w<0)events.add(PivotEvent('gate-close-switch',_clock+(mark-a)/w,mark,w,-1));
  _clock+=dt;
 }
 /// Swept capsule sampled certificate plus Lipschitz bounds between samples.
 /// Every center sample distance to every actual fixed triangle exceeds the
 /// capsule radius plus sampling interpolation bound. Dynamic original rails
 /// at this station are separate below/behind aperture; callers verify.
 Map<String,Object> certify(Scene scene){
  const n=120, radial=30;
  final margin=length/(2*radial)+length*(maxAngle-restAngle)/(2*n);
  double min=double.infinity;String nearest='';
  for(int i=0;i<=n;i++){
    final tip=tipAt(restAngle+(maxAngle-restAngle)*i/n);
    for(int j=0;j<=radial;j++){
      final p=pivot+(tip-pivot)*(j/radial);
      for(final f in scene.surfaces){
        final d=(p-f.closest(p)).length;
        if(d<min){min=d;nearest=f.partId;}
      }
    }
  }
  if(min<radius+margin)throw StateError('unqualified swept gate clearance $min/$margin $nearest');
  return {'pivot':pivot.list,'tipRest':tipAt(restAngle).list,'tipOpen':tipAt(maxAngle).list,
    'forward':forward.list,'inward':inward.list,'radius':radius,'length':length,
    'angleRange':[restAngle,maxAngle],'minimumCenterClearance':min,
    'lipschitzSampleMargin':margin,'nearest':nearest};
 }
}
