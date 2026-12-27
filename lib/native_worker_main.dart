import 'dart:io';
import 'dart:convert';
import 'worker.dart';
Future<void> main(List<String> args)async{
 final inputs={for(final f in Directory('assets').listSync().whereType<File>())f.uri.pathSegments.last:f.readAsStringSync()};
 final port=V6Port();await port.start();
 try{
  final r1=await executeRoute(port,assets:inputs,windows:true,correctness:true,paced:false);
  if(r1['status']!='PASS_P4')throw StateError(jsonEncode(r1));
  File('evidence/correctness_1.json').writeAsStringSync(jsonEncode(r1));
  final r2=await executeRoute(port,assets:inputs,windows:true,correctness:true,paced:false);
  if(r2['status']!='PASS_P4'||r2['deviceEquivalent']!=true)throw StateError(jsonEncode(r2));
  File('evidence/correctness_2.json').writeAsStringSync(jsonEncode(r2));
  print('G1 correctness replay PASS 17287 each');
  if(args.contains('measure')){
   for(final paced in [true,false])for(var i=1;i<=3;i++){
    final r=await executeRoute(port,assets:inputs,windows:true,correctness:false,paced:paced);
    if(r['status']!='PASS_P4'||r['deviceEquivalent']!=true)throw StateError(jsonEncode(r));
    File('evidence/measure_${paced?"paced":"unpaced"}_$i.json').writeAsStringSync(jsonEncode(r));
    print('measure $paced $i PASS');
   }
  }
 }finally{port.close();}
}
