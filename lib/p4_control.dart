import 'lab/native/spatial.dart';
import 'lab/native/hinge.dart';
import 'lab/native/plunger.dart';
import 'lab/native/mechanic_control.dart';
import 'lab/native/kickback_r75_integration.dart';
import 'lab/native/outlane_kickback.dart';
import 'lab/native/unified_mechanisms.dart';
import 'lab/native/shared_r193_pair.dart';
import 'lab/native/pair_kernel.dart';
import 'p4_ownership.dart';
/// Separate test-only control. Player control delegated in every state.
class P3Control extends MechanicControl{
 final MechanicControl playerInput;
 final KickbackControl kick;
 final PinballPlunger player,lift,gate,buffer;
 int phase=0;
 P3Control(this.playerInput,this.kick,this.player,this.lift,this.gate,this.buffer):super([]);
 @override void beginTick(double t,double dt,List<Flipper> hs,List<PinballPlunger> ls){
  if(ls.length!=7||!identical(ls[0],player)||!identical(ls[2],lift)||!identical(ls[3],gate)||!identical(ls[4],kick.drive)||!identical(ls[6],buffer))throw StateError('P3 actuator mapping');
  playerInput.beginTick(t,dt,hs,ls.sublist(0,2));
  final f=phase>=1&&phase<=3?-12000.0:6500.0;
  final g=phase==4?(60*lift.speed+2500*(lift.q-gate.q)+100*(lift.speed-gate.speed)).clamp(-6500.0,6500.0).toDouble():gate.q>0?-6500.0:-1500.0;
  final k=phase==2?6500.0:phase==3?-6500.0:-1500.0;
  lift.speed+=f*dt/lift.mass;gate.speed+=g*dt/gate.mass;lift.clampStop();gate.clampStop();
  kick.beginTick(t,dt,const [],[ls[4]]);
  buffer.speed+=k*dt/buffer.mass;buffer.clampStop();
 }
 @override void observe(String sensor,double t){playerInput.observe(sensor,t);kick.observe(sensor,t);}
 static void allowLower(bool outside){if(!outside)throw StateError('lower before actual exit');}
 static void allowOpen(bool bottom,bool empty,int queued){if(!bottom||!empty||queued!=1)throw StateError('open without lower empty single queue');}
 static void allowRaise(bool closed,bool oneBody){if(!closed||!oneBody)throw StateError('raise before closed single-body tray');}
}
ShooterFrame liveFrame(SharedR193Pair world,PairBody body,V seat,double u,bool release){
 final gate=world.hinges[2],head=world.plungers.single;
 final sensors=<String>{},hits=<HeadContact>[];
 for(final e in world.lastEvents){
  for(final s in e.sensors.entries)if(s.key.$1==body.id)sensors.add(s.value);
  if(e.contacts.any((c)=>c.$1==body.id&&c.$3=='plunger:0'))hits.add(HeadContact(e.tick,(e.time*1e6).round()));
 }
 return ShooterFrame(tick:world.tick,time:world.time,seatError:(body.ball.p-seat).length,ballSpeed:body.ball.v.length,headQ:head.q,headSpeed:head.speed,u:u,gateAngle:gate.angle,gateRest:gate.restAngle,gateSpeed:gate.omega,sensors:sensors,headContacts:hits,drains:world.drainCounts,worldFailed:world.failed,releaseCommand:release);
}

