import 'dart:convert';
import 'dart:typed_data';
import 'lab/native/shared_r193_pair.dart';
Map<String,Object?> geometryWitness(SharedR193Pair t){
 final values=<double>[],labels=<String>[];
 void vector(String label,List<double> x){labels.add(label);values.addAll(x);}
 final scenes=[t.scene,...t.rails.map((r)=>r.shape)];
 for(var i=0;i<scenes.length;i++){
  final s=scenes[i];vector('scene:$i',[s.radius]);
  for(final f in s.surfaces)vector('face:$i:${f.id}:${f.partId}',[...f.a.list,...f.b.list,...f.c.list,...f.normal.list,f.friction,f.rebound,...f.velocity.list]);
 }
 for(var i=0;i<t.rails.length;i++)vector('rail:$i',[...t.rails[i].offset.list,...t.rails[i].drive.velocity.list]);
 for(var i=0;i<t.hinges.length;i++){final h=t.hinges[i];vector('hinge:$i',[...h.pivot.list,h.length,h.radius,h.inertia,h.restAngle,h.maxAngle,h.spring,h.damping,h.drive,h.rebound,h.friction,h.direction,h.angle,h.omega,h.energized?1.0:0.0]);}
 for(var i=0;i<t.linear.length;i++){final d=t.linear[i];vector('drive:$i',[...d.origin.list,...d.axis.list,d.mass,d.radius,d.min,d.max,d.equilibrium,d.spring,d.damping,d.restitution,d.q,d.speed]);}
 for(final b in t.bodies)vector(b.id,[b.radius,b.ball.mass,...b.ball.p.list,...b.ball.v.list,...b.ball.omega.list]);
 vector('gravity',t.gravity.list);vector('time',[t.time]);
 final bytes=ByteData(8);var hash=0xcbf29ce484222325;void add(int a){hash=(hash^a)*0x100000001b3;}
 for(final label in labels){for(final b in utf8.encode(label))add(b);add(0);}
 for(final v in values){bytes.setFloat64(0,v,Endian.little);for(var i=0;i<8;i++)add(bytes.getUint8(i));}
 return {'digest':hash.toUnsigned(64).toRadixString(16),'labels':labels,'values':values};
}
Map<String,Object?> geometryCompare(Map<String,Object?> actual,Map<String,Object?> expected){
 final a=actual['values'] as List,b=expected['values'] as List;
 if(a.length!=b.length||jsonEncode(actual['labels'])!=jsonEncode(expected['labels']))throw StateError('geometry layout mismatch');
 final x=ByteData(8),y=ByteData(8);var count=0;double max=0;int? first;
 for(var j=0;j<a.length;j++){x.setFloat64(0,(a[j] as num).toDouble());y.setFloat64(0,(b[j] as num).toDouble());if(x.getInt64(0)!=y.getInt64(0)){count++;first??=j;final d=((a[j] as num)-(b[j] as num)).abs();if(d>max)max=d.toDouble();}}
 return {'expected':expected['digest'],'actual':actual['digest'],'differentValues':count,'maxAbsDifference':max,'firstIndex':first,'totalValues':a.length};
}
