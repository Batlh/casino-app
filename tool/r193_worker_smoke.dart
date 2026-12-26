import 'dart:convert';
import 'dart:io';
import '../lib/games/pinball/experimental_r193/worker.dart';
void require(bool ok,String error){if(!ok)throw StateError(error);}
Future<void> main()async{
 final w=IsolateSessionPort();
 try{
  final first=await w.start();
  require(first['tick']==0&&(first['geometry'] as List).length==704,'initial state');
  final idle=await w.step((false,false,false),8);
  require(idle['tick']==0,'unexpected auto movement');
  final active=await w.step((true,false,true),8);
  require(active['tick']==8,'actual committed steps');
  require((active['inputs'] as Map)['pull']==8&&(active['inputs'] as Map)['left']==8,'manual counts');
  require(((active['hinges'] as List)[0] as Map)['energized']==true,'physical hinge input');
  final release=await w.step((false,false,false),8);
  require(release['tick']==16&&((release['hinges'] as List)[0] as Map)['energized']==false,'release');
  require(release['fault']==null,'solver fault');
  stdout.writeln(jsonEncode({'status':'PASS_WORKER_REAL_SOLVER','initialTick':first['tick'],'activeTick':active['tick'],'releaseTick':release['tick'],'inputs':release['inputs'],'ball':release['ball']}));
 }finally{w.close();}
}

