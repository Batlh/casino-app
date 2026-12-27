import 'lab/native/contact_islands.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'lab/native/r197d_profile.dart';
import 'geometry_witness.dart';
import 'dart:math' as m;
import 'lab/live_session.dart';
import 'lab/native/spatial.dart';
import 'lab/native/pair_kernel.dart';
import 'lab/native/shared_r193_pair.dart';
import 'lab/native/shared_ownership.dart';
import 'lab/native/plunger.dart';
import 'lab/native/hinge.dart';
import 'lab/native/mechanic_control.dart';
import 'lab/native/unified_mechanisms.dart';

import 'lab/native/direct_return_r73e.dart';
import 'lab/native/upper_join_r53.dart';
import 'p4_control.dart';
import 'p4_ownership.dart';
int assertions=0;
void check(bool v,String label){if(!v)throw StateError(label);assertions++;}
void reject(void Function() f,String msg){try{f();}on StateError catch(e){check(e.message==msg,'wrong guard');return;}throw StateError('guard wrongly accepted');}

class RouteRun{
 final Map<String,String> inputs;
 final bool windows,correctness;
 final states=Float64List(24000*52),times=Int64List(24000);
 final phases=Uint8List(24000),events=Uint16List(24000);
 final digests=<String>[];
 late final Iterator<int> iterator;
 Map<String,Object?>? result,geometry;
 int committedCount=0;bool finished=false;
 RouteRun(this.inputs,{required this.windows,required this.correctness}){iterator=_run().iterator;if(!iterator.moveNext()||iterator.current!=0)throw StateError("geometry/setup not prepared");}
 int step(int n){
  if(n<1||n>32||finished)throw StateError('invalid batch');
  final before=committedCount;
  for(var x=0;x<n;x++){if(!iterator.moveNext()){finished=true;break;}}
  return committedCount-before;
 }
 Iterable<int> _run()sync*{
 assertions=0;P3bPrecision.attempts=0;P3bPrecision.failures=0;P3bPrecision.tick=0;P3bPrecision.trace.clear();
 P4bFallback.attempts=0;P4bFallback.tick=0;P4bFallback.time=0;P4bFallback.trace.clear();P4bFallback.failure=null;
 R197D.calls.clear();R197D.incl.clear();R197D.self.clear();R197D.ops.clear();R197D.ticks.clear();
 R197D.staticTested=0;R197D.staticRetained=0;R197D.railTested=0;R197D.railRetained=0;R197D.prunedEvents=0;R197D.prunedIndependentStops=0;R197D.maxRawConstraints=0;
 R197D.normalMasks=0;R197D.impactMasks=0;R197D.ordinaryIterations=0;R197D.persistentIterations=0;R197D.receiverIterations=0;R197D.impactBinarySearches=0;R197D.impactBinaryIterations=0;

 reject(()=>P3Control.allowLower(false),'lower before actual exit');
 reject(()=>P3Control.allowOpen(false,true,1),'open without lower empty single queue');
 reject(()=>P3Control.allowRaise(false,true),'raise before closed single-body tray');
 reject(()=>P3Control.allowOpen(true,true,2),'open without lower empty single queue');
 final guard=DrainArming();
 reject(()=>guard.arm('test',false),'arm before outside');
 check(guard.record('test')&&!guard.record('test')&&!guard.isArmed('test'),'H2 duplicate disarmed not counted');
 reject(()=>P3OwnershipObserver(shooterId:'B-route',returnId:'A-shooter',startTick:25,startTime:.025),'new return observer lacks known drain');
 final cfg=jsonDecode(inputs['plate_proof.json']!)['plate'],f=jsonDecode(inputs['plate_scene_frame.json']!);
 final origin=V.read(f['origin']),u=V.read(f['uAxis']),v=V.read(f['vAxis']);
 final xy=cfg['xy_mm'],z=(cfg['base_z_mm'] as num).toDouble(),h=(cfg['height_mm'] as num).toDouble();
 V world(double x,double y,double z)=>origin+u*x+v*y+V(0,0,z);
 final p=[for(final zz in [z,z+h])for(final yy in [xy[2],xy[3]])for(final xx in [xy[0],xy[1]])world(xx,yy,zz)];
 final faces=<Triangle>[];
 void quad(String id,int a,int b,int c,int d){faces.add(Triangle('buffer:$id:a',p[a],p[b],p[c],0,friction:0,partId:'buffer:$id'));faces.add(Triangle('buffer:$id:b',p[a],p[c],p[d],0,friction:0,partId:'buffer:$id'));}
 quad('bottom',0,2,3,1);quad('top',4,5,7,6);quad('back',0,4,6,2);quad('impact',1,3,7,5);quad('sideL',0,1,5,4);quad('sideR',2,6,7,3);
 final buffer=PinballPlunger(origin:const V(0,0,0),axis:const V(0,0,1),mass:.5,radius:1,min:0,max:25,equilibrium:0,spring:0,damping:60,restitution:0,q:0);
 final rail=CoupledMeshRail(Scene(10,faces),buffer);

 final seed=jsonDecode(inputs['route_seed.json']!);
 final ref=correctness?jsonDecode(inputs['reference_digests.json']!) as List:const [];
 final live=R193LiveSession(),old=live.table;
 final a=PairBody('A-shooter',old.ball,old.scene.radius),b=PairBody('B-route',Ball(V.read(seed['p']),V.read(seed['v']),omega:V.read(seed['w'])),old.scene.radius);
 final lift=old.rails[1].drive,gate=old.rails[2].drive,player=live.plunger;
 final prior=old.control as ManualFirstPlayControl;
 final control=P3Control(live.manual,prior.kick,player,lift,gate,buffer);
 final t=SharedR193Pair(old.scene,a,b,control:control,hinges:old.hinges,plungers:old.plungers,rails:[...old.rails,rail],gravity:old.gravity,drain:old.drain);
 geometry=geometryWitness(t);final geomCheck=geometryCompare(geometry!,Map<String,Object?>.from(jsonDecode(inputs['reference_geometry.json']!)));
 if(windows&&geomCheck['differentValues']!=0)throw StateError('Windows geometry mismatch');
 final o=SharedOwnership(t,old.originalSeat,player,a.id,windowUs:60000000);
 

 final layout=DirectReturn(JoinedUpper(entryX:15.0),wide:190,bank:0,throat:30);
 final cycles=<Map<String,Object?>>[],transitions=<Map<String,Object?>>[];
 PairBody shot=a,queued=b;
 var shooter=P3OwnershipObserver(shooterId:shot.id,returnId:queued.id);
 P3OwnershipObserver? next;
 int cycle=1,prefix=0,committed=0,phaseStart=0,trayStreak=0,finalStreak=0,releaseAt=701;
 int? actualHit,exit,firstWaitPlate,firstShotPlate,bottom,openAt,closeAt,stage1Pass,raised,seat,finish,gateBottom,complianceSince;
 V? waitAnchor,trayAnchor,shotAnchor,releaseSpin,outsideSpin;
 double maxWaitDrift=0,maxTrayDrift=0,maxShotDrift=0,maxGateDelta=0,maxDeflection=0;
 double? hitSpeed,bExitU;
 String? fault;Map<String,Object?>? mismatch;
 final watch=Stopwatch()..start(),stepClock=Stopwatch()..start();

 final byte=ByteData(8);
 String digest(Map<String,Object?> f,List<double> x){
   var h=0xcbf29ce484222325;
   void add(int b){h=(h^b)*0x100000001b3;}
   for(final v in x){byte.setFloat64(0,v,Endian.little);for(var j=0;j<8;j++)add(byte.getUint8(j));}
   for(final b in utf8.encode(jsonEncode(f)))add(b);
   return h.toUnsigned(64).toRadixString(16);
 }

 live.manual.pull=true;
 void advance(int phase){control.phase=phase;phaseStart=t.tick;transitions.add({'cycle':cycle,'tick':t.tick,'phase':phase,'nextTick':t.tick+1});}
 bool stoppedAt(PinballPlunger p,double q)=>p.q==q&&p.speed==0;
 bool inTray(V p)=>p.x>=20.9&&p.x<=32.1&&p.y.abs()<=3.001;
 bool closed()=>buffer.q.abs()<=pairGapTolerance&&buffer.speed.abs()<=pairVelocityTolerance;
 final drainedBaseline=<String,int>{};
 final fallbackHistory=<Map<String,Object?>>[];int observedFallbacks=0;bool fallbackLogTruncated=false;
 List<Map<String,Object>> numbered()=>[for(final e in t.drainLists.entries)for(var j=0;j<e.value.length;j++){'number':j+1,...e.value[j].json()}];
 Map<String,Object?> cycleSummary()=>{'cycle':cycle,'shot':shot.id,'queued':queued.id,'release':releaseAt,'hit':actualHit,'hitSpeed':hitSpeed,'releaseSpin':releaseSpin?.list,'outsideSpin':outsideSpin?.list,'outside':exit,'gateBottom':gateBottom,'bottom':bottom,'open':openAt,'close':closeAt,'tray':stage1Pass,'waitPlate':firstWaitPlate,'shotPlate':firstShotPlate,'raised':raised,'seat':seat,'finish':finish,'finalStreak':finalStreak,'maxWaitDrift':maxWaitDrift,'maxTrayDrift':maxTrayDrift,'maxShotDrift':maxShotDrift,'maxGateDelta':maxGateDelta,'maxDeflection':maxDeflection,'seatWitness':next?.lipWitnesses,'seatTicks':next?.seatTicks,'start':shooter.finalStart?.json(),'drains':numbered(),'bExitU':bExitU};
 yield 0; // Setup and geometry proof complete before clock starts.
 try{
 for(var i=1;i<=(windows?17287:24000);i++){
  var didRelease=false;
  if(i>=releaseAt&&live.manual.pull&&(cycle==1?o.seatQualified:shooter.seatQualified)&&control.phase==0){
   releaseAt=i;didRelease=true;
   if(cycle==1){check(o.seatQualified,'original A seat');o.authorizeInitialRelease(shot.id);}else check(shooter.seatQualified,'second R81 seat');
   releaseSpin=shot.ball.omega;live.manual.pull=false;
  }
  final current=control.phase;
  if(current>=1)check(shooter.state==ShooterState.outside||shooter.state==ShooterState.drained,'outside before return actuation');
  if(current==2)check(stoppedAt(lift,0)&&stoppedAt(gate,0),'open only bottom');
  if(current==4)check(closed(),'raising only closed plate');
  final start=stepClock.elapsedTicks;t.step();times[i-1]=stepClock.elapsedTicks-start;phases[i-1]=current;
  if(correctness&&P4bFallback.attempts>observedFallbacks){
   final count=P4bFallback.attempts-observedFallbacks;
   if(count>P4bFallback.trace.length||fallbackHistory.length+count>1024)fallbackLogTruncated=true;
   else{fallbackHistory.addAll(P4bFallback.trace.skip(P4bFallback.trace.length-count));}
   observedFallbacks=P4bFallback.attempts;
  }
  if(windows&&i==11571){
   check(P4bFallback.trace.isNotEmpty,"L2 missing fallback");
   final x=P4bFallback.trace.first;
   check(x["tick"]==11571&&x["stage"]==1&&(x["indices"] is List&&(x["indices"] as List).length==6&&List.generate(6,(j)=>(x["indices"] as List)[j]==j).every((x)=>x))&&((x["time"] as num)-11.57040669).abs()<1e-7,"L2 first fallback identity/time");
   final v=x["out"] as List;
   check((v[0]-150.33424).abs()<1e-4&&(v[1]-65.54667).abs()<1e-4&&(v[2]+23.33028).abs()<1e-4,"L3 postimpact velocity");
  }
  if(cycle==1&&exit==null)o.accept();
  final su=layout.aperture.toLane(shot.ball.p),qu=layout.aperture.toLane(queued.ball.p+V(0,0,layout.stroke-lift.q));
  final prior=shooter.state;
  shooter.consume(liveFrame(t,shot,old.originalSeat,su.x,didRelease));
  if(shooter.state==ShooterState.outside&&prior!=ShooterState.outside){
   t.armAfterOutside(shot.id,true);outsideSpin=shot.ball.omega;
  }
  if(next!=null)next!.consume(liveFrame(t,queued,old.originalSeat,layout.aperture.toLane(queued.ball.p).x,false));

  final sensors=t.lastEvents.expand((e)=>e.sensors.entries).toList();
  bool sensed(String id,String prefix)=>sensors.any((x)=>x.key.$1==id&&x.value.startsWith(prefix));
  final waitPlate=sensed(queued.id,'rail:5:buffer:'),waitFloor=sensed(queued.id,'mesh:direct:floor:'),waitTray=sensed(queued.id,'rail:1:aperture:platform');
  final shotPlate=sensed(shot.id,'rail:5:buffer:'),shotTray=sensed(shot.id,'rail:1:aperture:platform');
  if(waitPlate&&firstWaitPlate==null)firstWaitPlate=i;
  if(shotPlate&&firstShotPlate==null)firstShotPlate=i;
  if(actualHit==null&&shooter.firstContact!=null){actualHit=shooter.firstContact!.tick;hitSpeed=shot.ball.v.length;}
  if(gateBottom==null&&stoppedAt(gate,0))gateBottom=i;
  // K3: write the exact numeric state into bounded typed buffers only.
  var pos=(i-1)*52;
  void write(double x){states[pos++]=x;}
  void vec(V v){write(v.x);write(v.y);write(v.z);}
  for(final body in t.bodies){vec(body.ball.v);vec(body.ball.omega);}
  for(final h in t.hinges)write(h.omega);
  for(final d in t.linear)write(d.speed);
  vec(a.ball.p);vec(b.ball.p);
  for(final h in t.hinges){write(h.angle);write(h.omega);}
  for(final d in t.linear){write(d.q);write(d.speed);}
  write(t.time);check(pos==i*52,'52 state values');
  events[i-1]=t.lastEvents.length;
  if(correctness){
   final ev=[for(final e in t.lastEvents)e.json()];
  final frame={'tick':t.tick,'time':t.time,'a':a.ball.p.list,'av':a.ball.v.list,'aw':a.ball.omega.list,
    'b':b.ball.p.list,'bv':b.ball.v.list,'bw':b.ball.omega.list,'events':ev,'drains':[for(final d in t.drains.values)d.json()],'ownership':o.snapshot()};
  final sa=layout.aperture.toLane(a.ball.p),sb=layout.aperture.toLane(b.ball.p+V(0,0,layout.stroke-lift.q));
  final projection={...frame,'phase':current,'aObserver':shooter.state.name,'aStart':shooter.finalStart?.json(),'bSeatStreak':next?.seatStreak,
    'liftQ':lift.q,'liftSpeed':lift.speed,'gateQ':gate.q,'gateSpeed':gate.speed,'bufferQ':buffer.q,'bufferSpeed':buffer.speed,
    'laneGateAngle':old.hinges[2].angle,'laneGateSpeed':old.hinges[2].omega,'laneGateRest':old.hinges[2].restAngle,
    'aU':sa.x,'bLocal':sb.list,'aReturnLocal':layout.aperture.toLane(a.ball.p+V(0,0,layout.stroke)).list,
    'bPlate':sensed(b.id,'rail:5:buffer:'),'bFloor':sensed(b.id,'mesh:direct:floor:'),'bTray':sensed(b.id,'rail:1:aperture:platform'),'aPlate':sensed(a.id,'rail:5:buffer:'),'aTray':sensed(a.id,'rail:1:aperture:platform'),'playerQ':player.q,'playerSpeed':player.speed,
    'drainIds':t.drains.keys.toList(),'returnBlockerA':current>=1?'shooter-reserved':'original-player','returnBlockerB':shooter.returnBlocker(queued.id)};
   final physical=states.sublist((i-1)*52,i*52);
   final actual=digest(projection,physical);digests.add(actual);
   if(i>ref.length||actual!=ref[i-1]){
    mismatch??={'tick':i,'expected':i<=ref.length?ref[i-1]:null,'actual':actual,'state':physical.toList(),'projection':projection};
    if(windows)throw StateError('Windows reference digest mismatch');
   }
  }
  if(cycle==1)prefix++;
  check(a.ball.p.z>=-300&&b.ball.p.z>=-300,'body escaped');
  check(identical(t.low.ball,old.ball)&&identical(t.high.ball,b.ball),'stable body identity');
  final shotNew=(t.drainCounts[shot.id]??0)>(drainedBaseline[shot.id]??0);
  if(current<=3&&shotNew)throw StateError('shot drained before stage1 complete');
  if(shotTray&&waitTray)throw StateError('two balls on tray');
  if(current<=1&&firstWaitPlate!=null){
    check(waitPlate&&waitFloor&&queued.ball.v.length<2,'wait support lost');
    waitAnchor??=queued.ball.p;maxWaitDrift=m.max(maxWaitDrift,(queued.ball.p-waitAnchor!).length);check(maxWaitDrift<.25,'wait drift');
  }
  if(current==3&&waitPlate)throw StateError('closing plate contacts wait body');
  if(current==4){
   check(waitTray,'return unsupported during lift');
   maxGateDelta=m.max(maxGateDelta,(lift.q-gate.q).abs());check(maxGateDelta<=12,'gate tracking error');
  }
  if(current>=4&&firstShotPlate!=null){
   check(closed()&&shotPlate,'shot waits at closed plate');
   if(shotAnchor==null&&shot.ball.v.length<2)shotAnchor=shot.ball.p;
   if(shotAnchor!=null){maxShotDrift=m.max(maxShotDrift,(shot.ball.p-shotAnchor!).length);check(maxShotDrift<.25,'shot hold drift');}
  }
  if(current>=5){
   final d=260-lift.q;maxDeflection=m.max(maxDeflection,d);check(d<=.05,'B3 lift deflection exceeds limit');
   if(d>=.005){complianceSince??=i;check(i-complianceSince!<20,'B3 recovery late');}else{complianceSince=null;}
  }
  check(P3bPrecision.failures==0,'strict convergence failure');
  // One role per stable identity. Queue is only a committed current crossing;
  // the seeded initial route body is in play until its first true drain.
  final shotRole=shotNew?'queue':shooter.state==ShooterState.outside?'play':'shooter';
  final waitRole=current>=5&&next!.seatQualified?'shooter':current>=4||waitTray?'tray':(t.drainCounts[queued.id]??0)>0?'queue':'play';
  final roleMap={shot.id:shotRole,queued.id:waitRole};
  check(roleMap.length==2&&roleMap.values.where((x)=>x=='tray').length<=1&&roleMap.values.where((x)=>x=='queue').length<=1&&roleMap.values.where((x)=>x=='shooter').length<=1,'U6 invalid role partition');

  committed=i;committedCount=i;
  if(current==0&&shooter.state==ShooterState.outside&&firstWaitPlate!=null&&queued.ball.v.length<2){
   exit=i;P3Control.allowLower(true);advance(1);
  }else if(current==1&&stoppedAt(lift,0)&&stoppedAt(gate,0)){
   bottom=i;P3Control.allowOpen(true,!waitTray&&!shotTray,roleMap.values.where((x)=>x=='queue').length);openAt=i;advance(2);
  }else if(current==2&&qu.x<32.7){
   closeAt=i;bExitU=qu.x;advance(3);
  }else if(current==3){
   if(inTray(qu)&&waitTray&&queued.ball.v.length<2&&queued.ball.omega.finite&&queued.ball.omega.length<100){
     trayAnchor??=queued.ball.p;final d=(queued.ball.p-trayAnchor!).length;
     if(d<.25){trayStreak++;maxTrayDrift=m.max(maxTrayDrift,d);}else{trayStreak=0;trayAnchor=null;}
   }else{trayStreak=0;trayAnchor=null;}
   if(trayStreak>=250&&stoppedAt(buffer,0)){
    final shotBottom=layout.aperture.toLane(shot.ball.p+V(0,0,layout.stroke));
    P3Control.allowRaise(true,!shotTray&&(!shotNew||shotBottom.x>=56));
    stage1Pass=i;
    next=P3OwnershipObserver(shooterId:queued.id,returnId:shot.id,startTick:i,startTime:t.time,knownDrains:t.drainCounts);
    live.manual.pull=true;advance(4);
   }
  }else if(current==4&&stoppedAt(lift,lift.max)&&gate.q>258){
   raised=i;advance(5);
  }else if(current==5&&next!.seatQualified){
   seat=i;advance(6);
  }else if(current==6){
   check(next!.seatQualified&&closed(),'final seat held');
   check(shotNew&&firstShotPlate!=null&&shotPlate,'other return held');
   finalStreak++;
   if(finalStreak>=500){
    finish=i;cycles.add(cycleSummary());
    if(cycle==2)break;
    if(windows)check(prefix==8876,'first cycle finish not exact');
    cycle=2;final tmp=shot;shot=queued;queued=tmp;
    shooter=next!;next=null;
    drainedBaseline.addAll(t.drainCounts);
    releaseAt=i+1;phaseStart=i;trayStreak=0;finalStreak=0;
    actualHit=null;exit=null;firstWaitPlate=null;firstShotPlate=null;bottom=null;openAt=null;closeAt=null;stage1Pass=null;raised=null;seat=null;finish=null;gateBottom=null;complianceSince=null;
    waitAnchor=null;trayAnchor=null;shotAnchor=null;releaseSpin=null;outsideSpin=null;hitSpeed=null;bExitU=null;
    maxWaitDrift=0;maxTrayDrift=0;maxShotDrift=0;maxGateDelta=0;maxDeflection=0;
    advance(0);
   }
  }
  final maxPhase={0:cycle==1?2638:1938,1:2970,2:650,3:678,4:6340,5:2774,6:1000}[control.phase]!;
  if(i-phaseStart>maxPhase)throw StateError('phase timeout '+control.phase.toString());
  yield i;
 }
 }catch(e){fault=e.toString();}
 watch.stop();
 if(cycles.length<cycle)cycles.add(cycleSummary());
 result={'status':fault!=null?'STOP_P4':cycle==2&&finish!=null&&(!windows||committed==17287)?'PASS_P4':'STOP_P4_BOUNDED','fault':fault,
 'attemptedTick':t.tick,'committed':committed,'assertions':assertions,'exactPrefix':prefix,'cycles':cycles,'drains':numbered(),
 'maxImpactGain':t.maxImpactEnergyGain,'constraintFault':t.constraintFault,'overlapDiagnostic':t.overlapDiagnostic,'failedLinear':[for(final p in t.linear){'q':p.q,'speed':p.speed}],'contactMin':t.contactMin,'precisionAttempts':P3bPrecision.attempts,'precisionFailures':P3bPrecision.failures,'precisionTrace':P3bPrecision.trace,'mismatch':mismatch,'fallbackTrace':P4bFallback.trace,'fallbackFailure':P4bFallback.failure,'fallbackCount':P4bFallback.attempts,'fallbackHistory':fallbackHistory,'fallbackLogTruncated':fallbackLogTruncated,'frequency':stepClock.frequency,'stepTicks':times.sublist(0,committed),'phases':phases.sublist(0,committed),'eventCounts':events.sublist(0,committed),'stateValues':states.sublist(0,committed*52),'digests':digests,'geometry':geomCheck,'profile':R197D.snapshot(),'transitions':transitions,'nativeUs':watch.elapsedMicroseconds};
}


}

