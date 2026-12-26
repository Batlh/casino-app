import 'dart:convert';
import 'dart:io';
import '../lib/games/pinball/experimental_r193/live_session.dart';

void require(bool ok,String message){if(!ok)throw StateError(message);}
void main(){
 final watch=Stopwatch()..start();
 final s=R193LiveSession();
 final start=s.snapshot(includeGeometry:true);
 s.advance(32); require(s.table.tick==0,'auto play');
 s.setControls(left:false,right:false,pull:true);
 while(s.table.tick<2000&&!s.terminal) {
   s.advance((2000-s.table.tick).clamp(1,32));
 }
 require(s.fault==null&&s.table.tick==2000,'pull phase '+(s.fault??''));
 final pulled=s.snapshot();
 require(s.plunger.q==0&&s.plunger.speed==0,'seat plunger');
 s.setControls(left:false,right:false,pull:false);
 while(s.contactTick==null&&!s.terminal&&s.table.tick<2100)s.advance(1);
 require(s.contactTick!=null&&s.fault==null,'true plunger contact '+(s.fault??''));
 final contact=s.snapshot();
 require(s.eventCounts.containsKey('plunger:0'),'no physical event');
 final leftRest=s.table.hinges[0].angle,rightRest=s.table.hinges[1].angle;
 s.setControls(left:true,right:false,pull:false);
 s.advance(20);
 require(s.table.hinges[0].angle>leftRest,'left actuator did not move');
 require(!s.table.hinges[1].energized,'right unexpectedly energized');
 final left=s.snapshot();
 s.setControls(left:false,right:true,pull:false);
 s.advance(20);
 require(s.table.hinges[1].angle>rightRest,'right actuator did not move');
 require(!s.table.hinges[0].energized,'left unexpectedly energized');
 final right=s.snapshot();
 s.setControls(left:false,right:false,pull:false);
 s.advance(20);
 require(!s.table.hinges[0].energized&&!s.table.hinges[1].energized,'release missing');
 require(s.fault==null&&!s.terminal,'fault '+(s.fault??''));
 require(identical(s.initialBall,s.table.ball),'ball identity changed');
 require(s.inputCounts['left']==20&&s.inputCounts['right']==20&&s.inputCounts['pull']==2000,'input counts');
 require(start['ball'].toString()!=s.snapshot()['ball'].toString(),'ball not moved');
 require((start['geometry'] as List).isNotEmpty,'missing render mesh');
 watch.stop();
 stdout.writeln(jsonEncode({'status':'PASS_BOUNDED_MANUAL_NATIVE_SLICE',
  'runtimeMs':watch.elapsedMilliseconds,'geometryFaces':(start['geometry'] as List).length,
  'initial':{...start}..remove('geometry')..remove('rails'),
  'pulled':{...pulled}..remove('rails'), 'contact':{...contact}..remove('rails'),
  'left':{...left}..remove('rails'),'right':{...right}..remove('rails'),
  'end':{...s.snapshot()}..remove('rails')}));
}

