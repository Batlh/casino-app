import 'dart:convert';import 'dart:math' as m;
import 'dart:io' show Platform;
import 'spatial.dart';import 'upper_join_r53.dart';import 'joined_three_input_r56.dart';import 'direct_return_r73e.dart';import 'timeline_cycle_r81.dart';import 'rollover_r81.dart';import 'compact_actual_r73c.dart' show CompactCycleControlR73;
import 'compact_repeat_r74e.dart' show ReturnRecord;
import 'integrated_lab.dart';import 'rule_events.dart';import 'hinge.dart';import 'plunger.dart';import 'player_pull_r47.dart';import 'ordered_shots_r37.dart';
import 'drop_deck.dart';
import 'drop_target_bank.dart' show DropPhase;
import 'mounted_gate.dart';
import 'outlane_kickback.dart';
import 'kickback_r75_integration.dart';
class CycleControlR76 extends CompactCycleControlR73 {
 final List<(int,int)> inputs; int? releaseTick; int generation=0; bool fastReturn=false; final resetModes=<String>[];
 CycleControlR76(super.old,super.lift,super.gate,super.player,this.inputs,this.targets,this.kick);
 final KickbackControl kick;
 int? postSaveRight, followupLeft; int explicitFrames=0, leftFrames=0;
 final List<DeckTarget> targets;
 @override void beginTick(double t,double dt,List<Flipper> hs,List<PinballPlunger> ls){final n=ls.length-targets.length;if(n<1||!identical(ls[n-1],kick.drive))throw StateError('drop mappings');for(var i=0;i<targets.length;i++){if(!identical(ls[n+i],targets[i].drive))throw StateError('drop drive identity');}super.beginTick(t,dt,hs,ls.sublist(0,n-1));kick.beginTick(t,dt,const [],[ls[n-1]]);if(phase==0&&postSaveRight!=null){final tick=(t*1000).round();if(tick>=postSaveRight!&&tick<postSaveRight!+20){hs[1].energized=true;explicitFrames++;}}if(phase==0&&followupLeft!=null){final tick=(t*1000).round();if(tick>=followupLeft!&&tick<followupLeft!+20){hs[0].energized=true;leftFrames++;}}if(phase==1&&fastReturn){lift.speed+=(-3000)*dt/lift.mass;lift.clampStop();}if(phase==4&&releaseTick!=null){final elapsed=(t*1000).round()-releaseTick!, input=inputs[generation-1];for(int i=0;i<hs.length;i++)hs[i].energized=i==input.$1&&elapsed>=input.$2&&elapsed<input.$2+20;}}
 @override void observe(String sensor,double time){super.observe(sensor,time);kick.observe(sensor,time);}
 void launchAgain(int tick){if(phase!=3||generation>=inputs.length)throw StateError('unexpected next request');serve();generation++;releaseTick=tick;}
 void classifyRealDrain(V p,DrainGate mouth){fastReturn=p.x>=mouth.minX&&p.x<=mouth.maxX&&p.y>=mouth.minY&&p.y<=mouth.maxY;resetModes.add(fastReturn?'center-fast-15000':'outlane-standard-12000');}
 void returnAgain(){if(phase!=4||generation==0||releaseTick==null)throw StateError('invalid actual next reset');phase=1;releaseTick=null;}
}
class PlayRecord {
 final String id; final int hit; final OrderedShotLedger ledger=OrderedShotLedger();int? release,drain,crest,join,deck;
 PlayRecord(this.id,this.hit,V initial,{this.release}){ledger.serve(id,initial);}
 Map<String,Object?> toJson()=>{'id':id,'release':release,'hit':hit,'crest':crest,'join':join,'deck':deck,'drain':drain,'score':ledger.score,'retired':ledger.drained,'awards':ledger.awards.map((e)=>e.toJson()).toList()};
}
/// Passive R79 return branch. Both modes use this *revised* geometry.
List<Triangle> rightReturnSpill(JoinedUpper l,List<Triangle> original){
 const old='lower:right-divider', guide='r79:right-return-spill';
 final matched=original.where((f)=>f.partId==old).toList();
 if(matched.length!=2||matched.expand((f)=>[f.a,f.b,f.c]).any((p)=>p.y!=85))throw StateError('unexpected original divider');
 V p(double x,double y,double h)=>V(x,y,-l.g.lab.lower.slope*(x-150)+h);
 List<Triangle> fence(String id,double x1,double y1,double x2,double y2,double h,double e,double mu){
  final a=p(x1,y1,0),b=p(x2,y2,0),c=p(x2,y2,h),d=p(x1,y1,h);
  return [Triangle('$id:a',a,b,c,e,partId:id,friction:mu),Triangle('$id:b',a,c,d,e,partId:id,friction:mu)];
 }
 // The aperture is upstream of the approach switch and is never reached on
 // the disabled downhill path. Remaining divider keeps unchanged plane/mu.
 return [...original.where((f)=>f.partId!=old),
  ...fence(old,236,85,300,85,35,matched.first.rebound,matched.first.friction),
  ...fence(guide,175,100,201,126,22,.25,0)];
}
List<Triangle> cutRollover(JoinedUpper l,List<Triangle> faces,double x,double y){
 final orig=faces.where((f)=>f.partId=='high'&&f.id.startsWith('high:0:')).toList();
 if(orig.length!=2||x-9.2<=-180||x+9.2>=l.left||y-1.6<=-120||y+1.6>=120)throw StateError('invalid slot');
 V p(double x,double y)=>V(x,y,l.deckZ(x));
 final outer=[p(-180,-120),p(l.left,-120),p(l.left,120),p(-180,120)];
 final hole=[p(x-9.2,y-1.6),p(x+9.2,y-1.6),p(x+9.2,y+1.6),p(x-9.2,y+1.6)];
 final f=orig.first;
 return [...faces.where((t)=>!orig.contains(t)),
 for(var i=0;i<4;i++)...[
 Triangle('rollSlot:$i:a',outer[i],outer[(i+1)%4],hole[(i+1)%4],f.rebound,friction:f.friction,partId:'high'),
 Triangle('rollSlot:$i:b',outer[i],hole[(i+1)%4],hole[i],f.rebound,friction:f.friction,partId:'high')
 ]];
}
List<Triangle> freezeParkedTarget(DeckTarget t)=>t.rail.shape.surfaces.map((f){
 final o=t.drive.origin+t.drive.axis*t.drive.q;
 return Triangle('frozen:${f.id}',f.a+o,f.b+o,f.c+o,f.rebound,friction:f.friction,partId:'frozen:${t.id}');
}).toList();

List<Triangle> rightWallPocket(JoinedUpper l,List<Triangle> fs,double relief) {
 const id='lower:right-wall';
 final a=fs.where((f)=>f.partId==id).toList();
 if(a.length!=2||a.expand((e)=>[e.a,e.b,e.c]).any((p)=>p.y!=135))throw StateError('unexpected pocket boundary');
 final vertices=a.expand((e)=>[e.a,e.b,e.c]).toList();
 final minX=vertices.map((p)=>p.x).reduce(m.min),maxX=vertices.map((p)=>p.x).reduce(m.max);
 final slope=l.g.lab.lower.slope;
 final minH=vertices.map((p)=>p.z+slope*(p.x-150)).reduce(m.min);
 final maxH=vertices.map((p)=>p.z+slope*(p.x-150)).reduce(m.max);
 if(minX>160||maxX<231||(minH.abs()>1e-8))throw StateError('unexpected wall span or floor');
 final out=fs.where((f)=>f.partId!=id).toList();
 V pt(double x,double y,double h)=>V(x,y,-slope*(x-150)+h);
 void quad(String tag,String part,V a,V b,V c,V d,double rebound,double friction){
  if((b-a).cross(c-a).length>1e-10)out.add(Triangle('$tag:a',a,b,c,rebound,partId:part,friction:friction));
  if((c-a).cross(d-a).length>1e-10)out.add(Triangle('$tag:b',a,c,d,rebound,partId:part,friction:friction));
 }
 final pts=< (double,double)>[(minX,135),(160,135),(171,135+relief),(211,135+relief),(231,135),(maxX,135)];
 final floor=fs.firstWhere((f)=>f.partId=='lower:right-outlane');
 for(var i=0;i<pts.length-1;i++){
  final (x1,y1)=pts[i]; final (x2,y2)=pts[i+1];
  if(x2<=x1)continue;
  quad('r85:wall:$i',id,pt(x1,y1,0),pt(x2,y2,0),pt(x2,y2,maxH),pt(x1,y1,maxH),a.first.rebound,a.first.friction);
  if(y1!=135||y2!=135)quad('r85:relief-floor:$i','lower:right-outlane',pt(x1,135,0),pt(x2,135,0),pt(x2,y2,0),pt(x1,y1,0),floor.rebound,floor.friction);
 }
 return out;
}
void main(List<String>a){
 if((a.length!=7&&a.length!=8)||!['parkedOn','parkedOff'].contains(a[0]))throw ArgumentError('mode, first left bat tick, stop tick');
 final inputAt=int.parse(a[1]), stopAt=int.parse(a[2]), postSave=int.parse(a[3]);if(postSave!=0&&(a[0]!='parkedOn'||postSave<10038))throw ArgumentError('post-save right pulse must be on the enabled original return, after established main entry');
 final left=a.length==8?int.parse(a[7]):null;if(left!=null&&(!Platform.isWindows||a[0]!='parkedOn'||postSave!=10998||left!=13130||stopAt!=22000||a[4]!='lever'||double.parse(a[5])!=91||double.parse(a[6])!=8.5||inputAt!=4567))throw ArgumentError('left pulse only for the Windows R86 fixture 10998 at tick 13130');final disabled=a[0]=='parkedOff'; final mode=a[4], y=double.parse(a[5]), depth=double.parse(a[6]); const x=-100.0; if(!['original','frozen','slot','lever'].contains(mode)||!y.isFinite||!depth.isFinite||depth<3||depth>9)throw ArgumentError('mode and finite mount');
 final entry=15.0,first=inputAt,nextSide=-1,nextAt=100000,count=1;if(count<1||count>4)throw ArgumentError('laboratory test max four cycles');
 final l=JoinedUpper(entryX:entry),old=joinedThree(l,release:2000,first:first,second:100000,thirdSide:1,third:9500);final b=old.ball,layout=DirectReturn(l,wide:190,bank:0,throat:30);final laneGate=MountedLaneGate(l,blocked:false), k=R75KickbackLayout(), kr=k.rail(), kick=KickbackControl(kr.drive,armed:!disabled);final allTargets=[DeckTarget(l,'drop-A',14,80,towardY:true),DeckTarget(l,'drop-B',42,84,towardY:false,halfWidth:8)];for(final x in allTargets){x.drive.q=x.drive.min;x.drive.raiseCommand=false;x.phase=DropPhase.down;}final targets=mode=='original'?allTargets:allTargets.take(1).toList();final r=layout.mechanism(layout.trayFaces(),top:true),g=layout.gate(),p=old.plungers.single as PlayerPlunger,c=CycleControlR76(old.control,r.drive,g.drive,p,List.generate(count-1,(i)=>i==0?(nextSide,nextAt):(-1,100000)),targets,kick);final originalDeck=cutDeck(l,old.scene.surfaces,allTargets);
 final fixture=mode=='lever'||mode=='slot';
 final deck=fixture?cutRollover(l,originalDeck,x,y):originalDeck;
 final lever=mode=='lever'?DeckRollover(pivot:V(x,y,l.deckZ(x)-depth)):null;
 final scene=Scene(10,[...rightWallPocket(l,rightReturnSpill(l,k.faces(layout.aperture.cut(deck))),19.0),...layout.route(),if(mode!='original')...freezeParkedTarget(allTargets.last)]);
 final pts=List<V>.of([[304.9946973422225, 35.32561486048927, -0.8138660724791937], [304.8750218111344, 36.57605337143778, -0.8054975441225065]].map(V.read));
 final fs=scene.surfaces.where((q)=>q.partId=='lower:right-inlane-guide').toList();
 if(fs.length!=2)throw StateError('unexpected guide triangles');
 print(jsonEncode({'radius':scene.radius,'triangles':[for(final f in fs){'id':f.id,'vertices':[f.a.list,f.b.list,f.c.list],'plane_normal':f.normal.list,'rebound':f.rebound,'friction':f.friction,'centers':[for(final pc in pts) (() {
   final foot=f.closest(pc), delta=pc-foot;
   return {'foot':foot.list,'distance':delta.length,'radial_normal':delta.unit.list,'feature_active':scene.activeFeature(f,foot),'at_vertex':[f.a,f.b,f.c].any((q)=>(q-foot).length<1e-8),'radius_match_1e_6':(delta.length-scene.radius).abs()<=1e-6};
 })()]}]}));
}
