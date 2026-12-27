import 'dart:convert';import 'dart:math' as m;
import 'dart:io' show Platform;
import 'multi_epoch_r189.dart';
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
 int? postSaveRight, followupLeft; int explicitFrames=0, leftFrames=0; int rightSecondFrames=0;
 final List<DeckTarget> targets;
 @override void beginTick(double t,double dt,List<Flipper> hs,List<PinballPlunger> ls){final n=ls.length-targets.length;if(n<1||!identical(ls[n-1],kick.drive))throw StateError('drop mappings');for(var i=0;i<targets.length;i++){if(!identical(ls[n+i],targets[i].drive))throw StateError('drop drive identity');}super.beginTick(t,dt,hs,ls.sublist(0,n-1));kick.beginTick(t,dt,const [],[ls[n-1]]);if(phase==0&&postSaveRight!=null){final tick=(t*1000).round();if(tick>=postSaveRight!&&tick<postSaveRight!+20){hs[1].energized=true;explicitFrames++;}}if(phase==0){final tick=(t*1000).round();if(tick>=13728&&tick<13748){hs[1].energized=true;rightSecondFrames++;}}if(phase==0&&followupLeft!=null){final tick=(t*1000).round();if(tick>=followupLeft!&&tick<followupLeft!+20){hs[0].energized=true;leftFrames++;}}if(phase==1&&fastReturn){lift.speed+=(-3000)*dt/lift.mass;lift.clampStop();}if(phase==4&&releaseTick!=null){final elapsed=(t*1000).round()-releaseTick!, input=inputs[generation-1];for(int i=0;i<hs.length;i++)hs[i].energized=i==input.$1&&elapsed>=input.$2&&elapsed<input.$2+20;}}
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
 final left=a.length==8?int.parse(a[7]):null;if(left!=null&&(!Platform.isWindows||a[0]!='parkedOn'||postSave!=10998||left!=13134||(stopAt!=22000&&stopAt!=30000&&stopAt!=35000&&stopAt!=60000)||a[4]!='lever'||double.parse(a[5])!=91||double.parse(a[6])!=8.5||inputAt!=4567))throw ArgumentError('left pulse only for the Windows R86 fixture 10998 at tick 13134');final disabled=a[0]=='parkedOff'; final mode=a[4], y=double.parse(a[5]), depth=double.parse(a[6]); const x=-100.0; if(!['original','frozen','slot','lever'].contains(mode)||!y.isFinite||!depth.isFinite||depth<3||depth>9)throw ArgumentError('mode and finite mount');
 final entry=15.0,first=inputAt,nextSide=0,nextAt=2590,count=3;if(count<1||count>4)throw ArgumentError('laboratory test max four cycles');
 final l=JoinedUpper(entryX:entry),old=joinedThree(l,release:2000,first:first,second:100000,thirdSide:1,third:9500);final b=old.ball,layout=DirectReturn(l,wide:190,bank:0,throat:30);final laneGate=MountedLaneGate(l,blocked:false), k=R75KickbackLayout(), kr=k.rail(), kick=KickbackControl(kr.drive,armed:!disabled);final allTargets=[DeckTarget(l,'drop-A',14,80,towardY:true),DeckTarget(l,'drop-B',42,84,towardY:false,halfWidth:8)];for(final x in allTargets){x.drive.q=x.drive.min;x.drive.raiseCommand=false;x.phase=DropPhase.down;}final targets=mode=='original'?allTargets:allTargets.take(1).toList();final r=layout.mechanism(layout.trayFaces(),top:true),g=layout.gate(),p=old.plungers.single as PlayerPlunger,c=CycleControlR76(old.control,r.drive,g.drive,p,List.generate(count-1,(i)=>i==0?(nextSide,nextAt):(-1,100000)),targets,kick);final originalDeck=cutDeck(l,old.scene.surfaces,allTargets);
 final fixture=mode=='lever'||mode=='slot';
 final deck=fixture?cutRollover(l,originalDeck,x,y):originalDeck;
 final lever=mode=='lever'?DeckRollover(pivot:V(x,y,l.deckZ(x)-depth)):null;
 final scene=Scene(10,[...rightWallPocket(l,rightReturnSpill(l,k.faces(layout.aperture.cut(deck))),19.0),...layout.route(),if(mode!='original')...freezeParkedTarget(allTargets.last)]);if(postSave!=0)c.postSaveRight=postSave;c.followupLeft=left;final seat=l.map(l.lane.world(V(m.sqrt(75),0,10)));final t=TimelineMechanismTableR81Rollover(scene,b,c,originalSeat:seat,rails:[...old.rails,r,g,kr,...targets.map((x)=>x.rail)],hinges:[...old.hinges,laneGate,if(lever!=null)lever],plungers:old.plungers,gravity:old.gravity,drain:old.drain);final sw=lever==null?null:MechanicalSwitch(lever,contactId:'hinge:${old.hinges.length+1}');final rolloverId='hinge:${old.hinges.length+1}';final rollHits=<List<Object>>[];double maxRoll=0,maxRollPen=0;int rearmFrames=0;final d=old.drain;if(d is! IntegratedDrain)throw StateError('unknown physical drain mouth configuration');final bank=scene.surfaces.where((f)=>f.partId=='upper-bank').toList();final returns=<ReturnRecord>[],plays=<PlayRecord>[];final guards=<String>[];int? finalHold,kickHit,kickBack,kickSense,spillHit,mainReentry;int gateEvents=0;String? fault;int? postShot,postRamp,postDeck,postBank;
 void reject(String name,void Function() f){try{f();}on StateError{guards.add(name);return;}throw StateError('guard accepted $name');}
 reject('initialRequest',t.requestNextServe);reject('initialArm',t.armNextDrain);
 final policy=MultiEpochPolicy(null);
 final P1=('P1',1,1), P2=('P2',1,2), P1B2=('P1',2,3);
 bool initialQualified=false;
 void logPolicy(String action)=>print(jsonEncode({'r189Policy':action,'tick':t.tick,...policy.snapshot()}));
 int witnessInitialSeat=0;
 try{for(int i=0;i<stopAt;i++){
 t.step(.001);if(allTargets.any((x)=>!x.drive.down||x.drive.raiseCommand||x.latched))throw StateError('parked target moved or scored');if(!identical(b,t.ball)||!identical(p,t.plungers.single)||!identical(scene,t.scene))throw StateError('continuity');final ev=t.lastFrame.map((e)=>e.id).toSet(),local=layout.aperture.toLane(b.p+V(0,0,layout.stroke-r.drive.q));final clear=bank.every((f)=>(b.p-f.closest(b.p)).length>10.25);bool interesting=laneGate.events.length!=gateEvents||(left!=null&&t.tick>=left&&t.tick<=left+21);
 if(t.tick<=2000){if((b.p-seat).length<.02&&b.v.length<10&&p.q==0&&p.speed==0&&ev.contains('mesh:aperture:lane:rear')&&ev.any((s)=>s.startsWith('mesh:shooter:seat-lip:'))){witnessInitialSeat++;}else{witnessInitialSeat=0;}if(t.tick==2000){initialQualified=witnessInitialSeat>=250;if(!initialQualified)throw StateError('initial release not qualified');logPolicy('explicit-initial-release');} if(witnessInitialSeat==250||t.tick==1999||t.tick==2000)print(jsonEncode({'r185Witness':'initial-seat','tick':t.tick,'time':t.time,'stable':witnessInitialSeat,'seatError':(b.p-seat).length,'ballSpeed':b.v.length,'pQ':p.q,'pSpeed':p.speed,'pullForce':p.pullForce,'events':t.lastFrame.map((e)=>e.toJson()).toList()}));}
 if(plays.isEmpty&&c.phase==0&&ev.contains('plunger:0'))print(jsonEncode({'r185Witness':'first-plunger-contact','tick':t.tick,'clock':t.time,'pullForce':p.pullForce,'events':t.lastFrame.where((e)=>e.id=='plunger:0').map((e)=>e.toJson()).toList()}));
 if(plays.length==1&&plays.last.crest==null&&layout.aperture.toLane(b.p).x>50)print(jsonEncode({'r185Witness':'first-crest-tick','tick':t.tick,'clock':t.time,'position':b.p.list,'laneX':layout.aperture.toLane(b.p).x}));
 if(t.drainHistory.length==1&&ev.contains('drain'))print(jsonEncode({'r185Witness':'first-drain','tick':t.tick,'clock':t.time,'drainTime':t.drainTime,'drained':t.drained,'events':t.lastFrame.where((e)=>e.id=='drain').map((e)=>e.toJson()).toList(),'sameEvent':identical(t.drainHistory.single,t.lastFrame.firstWhere((e)=>e.id=='drain'))}));
 if(lever!=null){
   final hits=t.lastFrame.where((e)=>e.id==rolloverId).map((e)=>e.toJson()).toList();rollHits.addAll(hits);
   final closeBefore=sw!.events.length, edgeBefore=lever.edges.length;
   sw.accept(t.lastFrame,t.time,.001);
   maxRoll=m.max(maxRoll,(lever.angle-RolloverLever.home).abs());
   maxRollPen=m.max(maxRollPen,11-(b.p-lever.closest(b.p,lever.angle)).length);
   if(!lever.closed&&(lever.angle-RolloverLever.home).abs()<.05&&lever.omega.abs()<.10){rearmFrames++;}else{rearmFrames=0;}
   if(hits.isNotEmpty||sw.events.length!=closeBefore||lever.edges.length!=edgeBefore)interesting=true;
   if(t.tick>=11250&&t.tick<=13100||interesting||rearmFrames==20)print(jsonEncode({'leverTick':t.tick,'time':t.time,'p':b.p.list,'v':b.v.list,'closed':lever.closed,'angle':lever.angle,'omega':lever.omega,'hits':hits,'minSampleClearance':(b.p-lever.closest(b.p,lever.angle)).length-11,'supports':ev.where((e)=>e.startsWith('mesh:')).toList()}));
 }gateEvents=laneGate.events.length;if(kickSense==null&&ev.contains('mesh:kick-switch')){kickSense=t.tick;interesting=true;}if(spillHit==null&&ev.contains('mesh:r79:right-return-spill')){spillHit=t.tick;interesting=true;}
 if(mainReentry==null&&spillHit!=null&&kickHit!=null&&!t.drained&&b.p.y<75&&b.p.x>=150&&b.p.x<226&&b.v.y<0&&ev.contains('mesh:lower:main')){mainReentry=t.tick;interesting=true;}
 if(kickHit==null&&ev.contains('rail:3:kick-face')){kickHit=t.tick;interesting=true;}if(kickHit!=null&&kickBack==null&&b.p.x<320&&b.v.x<0&&!t.drained&&ev.contains('mesh:lower:right-outlane')){kickBack=t.tick;interesting=true;}
 if(postSave!=0&&t.tick>=postSave&&t.tick<=postSave+21&&ev.contains('hinge:1')&&old.hinges[1].energized&&old.hinges[1].angle>old.hinges[1].restAngle&&old.hinges[1].omega>0&&!t.drained&&mainReentry!=null){if(postShot==null){postShot=t.tick;interesting=true;}}
 if(postShot!=null&&t.tick>postShot&&!t.drained){
 if(postRamp==null&&ev.contains('mesh:return')&&b.v.x<0){postRamp=t.tick;interesting=true;}
 if(postDeck==null&&ev.contains('mesh:high')&&b.p.x<50){postDeck=t.tick;interesting=true;}
 if(postBank==null&&ev.contains('mesh:upper-bank')){postBank=t.tick;interesting=true;}}
 if(plays.isEmpty&&c.phase==0&&ev.contains('plunger:0')){policy.initialContact(P1,t.lastFrame.firstWhere((e)=>e.id=='plunger:0'),t.lastFrame,t.tick,qualified:initialQualified);logPolicy('initial-contact');plays.add(PlayRecord('play1',t.tick,b.p,release:2000));interesting=true;}
 else if(c.phase==4&&plays.length==t.drainHistory.length&&ev.contains('plunger:0')){policy.contact(policy.owner,t.lastFrame.firstWhere((e)=>e.id=='plunger:0'),t.lastFrame,t.tick,arm:t.armNextDrain);logPolicy('actual-contact');plays.add(PlayRecord('play${plays.length+1}',t.tick,b.p,release:c.releaseTick));reject('duplicateArm${plays.length}',t.armNextDrain);reject('postArmRequest${plays.length}',t.requestNextServe);interesting=true;}
 if(plays.isNotEmpty&&plays.last.drain==null){final play=plays.last;if(t.tick>play.hit)play.ledger.accept(ShotSample(play.id,t.tick-play.hit,t.drained?t.drainP!:b.p,bankImpact:!t.drained&&ev.contains('mesh:upper-bank'),bankClear:clear,drain:t.drained));final u=layout.aperture.toLane(b.p).x;if(u>50&&play.crest==null)play.crest=t.tick;if(ev.contains('mesh:join-floor'))play.join??=t.tick;if(ev.contains('mesh:high')&&play.deck==null){play.deck=t.tick;interesting=true;}if(t.drained){if(!ev.contains('drain')||t.drainHistory.length!=plays.length||play.ledger.active!=0)throw StateError('not a genuine current drain');play.drain=t.tick;final committed=t.lastFrame.firstWhere((e)=>e.id=='drain');if(!identical(committed,t.drainHistory.last))throw StateError('drain not committed');policy.drain(policy.owner,committed,t.lastFrame,t.drainHistory,t.tick);logPolicy('drain');c.classifyRealDrain(t.drainP!,d.mouths[1]);returns.add(ReturnRecord());reject('prematureRequest${plays.length}',t.requestNextServe);reject('prematureArm${plays.length}',t.armNextDrain);if(c.phase==0)c.startReturn();else c.returnAgain();interesting=true;}}
 if(returns.isNotEmpty){final rec=returns.last;
 if(c.phase==1){if(r.drive.q>0&&ev.any((s)=>s.contains('aperture:platform')))throw StateError('return tray not physically reset before arrival');if(r.drive.q==0&&r.drive.speed==0&&g.drive.q==0&&g.drive.speed==0&&rec.bottom==null){rec.bottom=t.tick;interesting=true;}if(rec.bottom!=null&&local.x>=20.9&&local.x<=32.1&&local.y.abs()<=3.001&&ev.any((s)=>s.contains('aperture:platform'))&&b.v.length<2&&b.omega.finite&&b.omega.length<100){rec.anchor??=b.p;final drift=(b.p-rec.anchor!).length;if(drift<.25){rec.stable++;rec.maxDrift=m.max(rec.maxDrift,drift);}else{rec.stable=0;rec.anchor=b.p;}}else{rec.anchor=null;rec.stable=0;}if(rec.stable>=250&&rec.seated==null){rec.seated=t.tick;c.startLift();interesting=true;}}
 if(c.phase==2){rec.maxDelta=m.max(rec.maxDelta,(r.drive.q-g.drive.q).abs());if(rec.maxDelta>12)throw StateError('gate tracking failure');if(r.drive.q==r.drive.max&&r.drive.speed==0&&g.drive.q>g.drive.max-2){rec.flush=t.tick;c.retract();interesting=true;}}
 if(c.phase==3){if((b.p-seat).length<.02&&b.v.length<10&&p.q==0&&p.speed==0&&ev.contains('mesh:aperture:lane:rear')&&ev.any((s)=>s.startsWith('mesh:shooter:seat-lip:'))){rec.seatStable++;}else{rec.seatStable=0;}final currentSeat=rec.seatStable>=250&&t.seatStreak>=250&&t.seatLipWitnesses.containsKey('mesh:shooter:seat-lip:-1.0')&&t.seatLipWitnesses.containsKey('mesh:shooter:seat-lip:1.0')&&t.drained&&!t.failed&&p.q==0&&p.speed==0&&t.drainHistory.length==t.armedReturns+1;
 if(currentSeat&&rec.seatAt==null){rec.seatAt=t.tick;interesting=true;}
 final capacity=c.phase==3&&c.generation<c.inputs.length;
 void reserve(){policy.reserve(policy.owner,t.tick,currentSeat:currentSeat,capacity:capacity,explicitCommand:true,permit:t.requestNextServe,launch:(){reject('duplicateRequest${plays.length}',t.requestNextServe);reject('armBeforeContact${plays.length}',t.armNextDrain);c.launchAgain(t.tick);});logPolicy('reserved');interesting=true;}
 if(currentSeat&&t.tick==30097&&policy.state==TurnState.ended&&plays.length==1){policy.advance(P1,P2,currentSeat:currentSeat);logPolicy('explicit-advance');if(!capacity)throw StateError('missing input capacity');if(!disabled){if(!kick.resetReady)throw StateError('first return kickback reset not ready');kick.reset();print(jsonEncode({'firstReturnKickReset':t.tick,'kickArmed':kick.armed,'kickQ':kr.drive.q,'kickV':kr.drive.speed,'kickResets':kick.resets}));}reserve();}
 if(currentSeat&&t.tick==43673&&policy.state==TurnState.ended&&plays.length==2){policy.advance(P2,P1B2,currentSeat:currentSeat);logPolicy('explicit-advance');}
 if(currentSeat&&t.tick==43673&&policy.state==TurnState.ready&&plays.length==2){reserve();}
 if(currentSeat&&t.tick==55245&&policy.state==TurnState.ended&&plays.length==3&&!capacity){if(!disabled&&kick.triggers.isNotEmpty&&kick.resetReady)kick.reset();finalHold=t.tick;interesting=true;}
 if(currentSeat&&rec.seatAt!=null&&t.tick>rec.seatAt!&&finalHold==null)throw StateError('missed explicit fixture command');}}
 if(t.tick>=13729&&(t.tick<=14800||ev.any((x)=>x=='mesh:return'||x=='mesh:high'||x=='drain')))print(jsonEncode({'r142':true,'tick':t.tick,'phase':c.phase,'rightSecondFrames':c.rightSecondFrames,'rightActive':old.hinges[1].energized,'rightAngle':old.hinges[1].angle,'rightOmega':old.hinges[1].omega,'p':b.p.list,'v':b.v.list,'contacts':t.lastFrame.map((e)=>e.toJson()).toList()}));
if(i%25==24||interesting||t.tick==9501||t.tick==14725||(t.tick>=4550&&t.tick<=4625)||ev.any((x)=>x.startsWith('hinge:0')||x.startsWith('hinge:1'))||ev.contains('mesh:kick-switch')||ev.contains('rail:3:kick-face')||(t.tick>=10998&&t.tick<=11024)){print(jsonEncode({'tick':t.tick,'phase':c.phase,'bat0':[old.hinges[0].angle,old.hinges[0].omega],'bat1':[old.hinges[1].angle,old.hinges[1].omega],'rightEnergized':old.hinges[1].energized,if(left!=null)'leftEnergized':old.hinges[0].energized,'contactDetails':t.lastFrame.where((e)=>e.id=='drain'||e.id.startsWith('hinge:')||e.id=='rail:3:kick-face'||e.id=='mesh:kick-switch'||e.id=='mesh:r79:right-return-spill'||mainReentry==t.tick&&e.id=='mesh:lower:main'||postRamp==t.tick&&e.id=='mesh:return'||postDeck==t.tick&&e.id=='mesh:high'||postBank==t.tick&&e.id=='mesh:upper-bank').map((e)=>e.toJson()).toList(),'p':b.p.list,'local':local.list,'v':b.v.list,'w':b.omega.list,'q':r.drive.q,'gateQ':g.drive.q,'playerQ':p.q,'scores':plays.map((x)=>x.ledger.score).toList(),'stable':returns.isEmpty?0:returns.last.stable,'seatStable':returns.isEmpty?0:returns.last.seatStable,'timelineSeat':t.seatStreak,'seatLips':t.seatLipWitnesses,'returns':returns.length,'drains':t.drainHistory.length,'events':ev.toList(),'gateSwitches':gateEvents,'kickQ':kr.drive.q,'kickV':kr.drive.speed,'kickTriggers':kick.triggers.length,'dropQ':allTargets.map((x)=>x.drive.q).toList(),'dropScore':0,'dropEvents':const []}));}
 if(finalHold!=null&&t.tick-finalHold>=2500)break;if(b.p.z< -300)throw StateError('actual escaped');
 }}catch(e){fault=e.toString();}
 logPolicy('outcome');
 print(jsonEncode({'summary':true,'mount':mode,'leverPivot':lever?.pivot.list,'hingeCount':t.hinges.length,'linearCount':t.linear.length,'rolloverId':rolloverId,'maxRoll':maxRoll,'maxRollPen':maxRollPen,'rollHits':rollHits,'rollEdges':lever?.edges.map((e)=>e.json()).toList(),'rollEvents':sw?.events,'postSave':postSave,'explicitFrames':c.explicitFrames,if(left!=null)'followupLeft':left,if(left!=null)'leftFrames':c.leftFrames,'postShot':postShot,'postRamp':postRamp,'postDeck':postDeck,'postBank':postBank,'guide':'r79:right-return-spill','spillHit':spillHit,'mainReentry':mainReentry,'inputAt':inputAt,'stopAt':stopAt,'kickDisabled':disabled,'dropParked':true,'kickSense':kickSense,'kickSwitchFrames':kick.switchFrames,'kickResets':kick.resets,'kickWork':kick.work,'gateSwitches':laneGate.events.map((e)=>e.toJson()).toList(),'kickTriggers':kick.triggers,'kickHit':kickHit,'kickBack':kickBack,'kickArmedAtEnd':kick.armed,'dropScore':0,'dropEvents':const [],'dropCompletions':0,'dropResets':0,'fault':fault,'entry':entry,'requestedRounds':count,'plays':plays.map((e)=>e.toJson()).toList(),'returns':returns.map((e)=>e.toJson()).toList(),'drains':t.drainHistory.map((e)=>e.toJson()).toList(),'resetModes':c.resetModes,'requests':t.requests,'requestLips':t.requestWitnesses,'finalSeatLips':t.seatLipWitnesses,'reserves':t.physicalReserves.map((e)=>e.toJson()).toList(),'guards':guards,'holdAt':finalHold,'tick':t.tick,'p':b.p.list,'seatError':(b.p-seat).length,'q':r.drive.q,'gateQ':g.drive.q,'sameBall':identical(b,t.ball),'sameScene':identical(scene,t.scene),'samePlunger':identical(p,t.plungers.single),'maxPersistentInward':t.maxPersistentInward,'maxImpactEnergyGain':t.maxImpactEnergyGain}));
}
