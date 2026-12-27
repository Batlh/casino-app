import 'lab/native/contact_islands.dart';
import 'geometry_witness.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'lab/native/r197d_profile.dart';
import 'dart:io';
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

void main(){
 reject(()=>P3Control.allowLower(false),'lower before actual exit');
 reject(()=>P3Control.allowOpen(false,true,1),'open without lower empty single queue');
 reject(()=>P3Control.allowRaise(false,true),'raise before closed single-body tray');
 reject(()=>P3Control.allowOpen(true,true,2),'open without lower empty single queue');
 final guard=DrainArming();
 reject(()=>guard.arm('test',false),'arm before outside');
 check(guard.record('test')&&!guard.record('test')&&!guard.isArmed('test'),'H2 duplicate disarmed not counted');
 reject(()=>P3OwnershipObserver(shooterId:'B-route',returnId:'A-shooter',startTick:25,startTime:.025),'new return observer lacks known drain');
 final cfg=jsonDecode(File('assets/plate_proof.json').readAsStringSync())['plate'],f=jsonDecode(File('assets/plate_scene_frame.json').readAsStringSync());
 final origin=V.read(f['origin']),u=V.read(f['uAxis']),v=V.read(f['vAxis']);
 final xy=cfg['xy_mm'],z=(cfg['base_z_mm'] as num).toDouble(),h=(cfg['height_mm'] as num).toDouble();
 V world(double x,double y,double z)=>origin+u*x+v*y+V(0,0,z);
 final p=[for(final zz in [z,z+h])for(final yy in [xy[2],xy[3]])for(final xx in [xy[0],xy[1]])world(xx,yy,zz)];
 final faces=<Triangle>[];
 void quad(String id,int a,int b,int c,int d){faces.add(Triangle('buffer:$id:a',p[a],p[b],p[c],0,friction:0,partId:'buffer:$id'));faces.add(Triangle('buffer:$id:b',p[a],p[c],p[d],0,friction:0,partId:'buffer:$id'));}
 quad('bottom',0,2,3,1);quad('top',4,5,7,6);quad('back',0,4,6,2);quad('impact',1,3,7,5);quad('sideL',0,1,5,4);quad('sideR',2,6,7,3);
 final buffer=PinballPlunger(origin:const V(0,0,0),axis:const V(0,0,1),mass:.5,radius:1,min:0,max:25,equilibrium:0,spring:0,damping:60,restitution:0,q:0);
 final rail=CoupledMeshRail(Scene(10,faces),buffer);

 final seed=jsonDecode(File('assets/route_seed.json').readAsStringSync());

 final live=R193LiveSession(),old=live.table;
 final a=PairBody('A-shooter',old.ball,old.scene.radius),b=PairBody('B-route',Ball(V.read(seed['p']),V.read(seed['v']),omega:V.read(seed['w'])),old.scene.radius);
 final lift=old.rails[1].drive,gate=old.rails[2].drive,player=live.plunger;
 final prior=old.control as ManualFirstPlayControl;
 final control=P3Control(live.manual,prior.kick,player,lift,gate,buffer);
 final t=SharedR193Pair(old.scene,a,b,control:control,hinges:old.hinges,plungers:old.plungers,rails:[...old.rails,rail],gravity:old.gravity,drain:old.drain);
 print(jsonEncode(geometryWitness(t)));
}
