import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labor/main_pinball_v6_labor.dart' as app;
import 'package:labor/worker.dart';
class SyntheticPort extends V6Port{
 int commit=0;final requested=<int>[];
 @override Future<Map<String,Object?>> send(String cmd,[Map<String,Object?> values=const {}])async{
  if(cmd=='init')return {'id':1,'runID':1};
  final n=values['ticks'] as int;requested.add(n);
  if(requested.length==1)await Future<void>.delayed(const Duration(milliseconds:50));
  commit+=n;
  return {'runID':1,'committed':commit,'batchCommitted':n,'done':commit==100,if(commit==100)'result':{'status':'TEST_ONLY','committed':commit}};
 }
}
void main(){
 test('nominal 16/17/17 requests and delayed worker debt preserve all ticks',()async{
  final p=SyntheticPort();
  try{
   final r=await executeRoute(p,assets:{},windows:true,correctness:false,paced:true);
   expect(p.requested,[16,17,17,16,17,17]);
   expect(r['committed'],100);expect(r['maxDebtTicks'],greaterThan(17));expect(r['lateRequests'],greaterThan(0));
  }finally{await p.close();}
 });
 test('60Hz nearest rank, discard first five and trailing four',(){
  final r=app.timingSummary({'stepTicks':List<int>.filled(17287,1000),'frequency':1000000});
  expect(r['n'],1032);expect(r['p95'],17);expect(r['warmup'],[16.0,17.0,17.0,16.0,17.0]);
 });
 testWidgets('M1 failed first run remains exportable, bounded state and nonfinite JSON',(tester)async{
  final raw=Float64List(250*52);
  for(var i=0;i<raw.length;i++)raw[i]=i.toDouble();
  raw[raw.length-1]=double.nan;raw[raw.length-2]=double.infinity;raw[raw.length-3]=double.negativeInfinity;
  final dir=Directory.systemTemp.createTempSync('v6-m1-export-');
  final file=File(dir.path+'/failed.json');
  try{
   await tester.pumpWidget(MaterialApp(home:app.LaborScreen(testFailedRun:{
    'status':'STOP_P4','fault':'synthetic failure '+List.filled(500,'x').join(),
    'correctness':true,'committed':250,'stateValues':raw,'nested':{'bad':double.nan},
   },testExportSink:(bytes)async{file.writeAsBytesSync(bytes,flush:true);return file.path;})));
   await tester.tap(find.byKey(const Key('start')));await tester.pumpAndSettle();
   final status=tester.widget<Text>(find.byKey(const Key('status'))).data!;
   expect(status,startsWith('STOP/UNGÜLTIG: Tick 250'));expect(status.length,lessThan(230));
   final button=tester.widget<ElevatedButton>(find.byKey(const Key('export')));expect(button.onPressed,isNotNull);
   await tester.tap(find.byKey(const Key('export')));await tester.pumpAndSettle();
   expect(file.existsSync(),true);
   final out=jsonDecode(file.readAsStringSync()) as Map;
   expect(out['appVersion'],'0.10.1+5');expect(out['platformVersion'],isNotEmpty);expect(out['releaseMode'],false);
   expect((out['buildFlags'] as Map)['P3B_STRICT'],true);expect((out['buildFlags'] as Map).length,6);
   final r=(out['results'] as List).single as Map;
   expect(r['valid'],false);expect(r['evaluated'],false);expect(r['stateValuesFirstTick'],51);
   expect(r['stateValuesTicks'],200);expect(r['stateValuesTruncated'],true);
   final values=r['stateValues'] as List;
   expect(values.length,10400);expect(values.first,2600.0);
   expect(values.sublist(values.length-3),['-Infinity','Infinity','NaN']);expect(r['nested']['bad'],'NaN');
   expect(r['fault'].toString().length,greaterThan(500));
   await tester.pumpWidget(const SizedBox.shrink());await tester.pump();expect(tester.takeException(),isNull);
  }finally{if(file.existsSync())file.deleteSync();dir.deleteSync();}
 });
 testWidgets('actual separate entry, worker starts and cancels safely',(tester)async{
  app.main();await tester.pump();
  expect(find.byKey(const Key('start')),findsOneWidget);
  expect(find.byKey(const Key('status')),findsOneWidget);
  await tester.tap(find.byKey(const Key('start')));await tester.pump();
  bool progress=false;
  for(var i=0;i<150;i++){
   await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:20)));
   await tester.pump();
   final info=tester.widget<Text>(find.byKey(const Key('progress'))).data!;
   if(!info.startsWith('Ticks: 0')){progress=true;break;}
  }
  expect(progress,true,reason:'actual isolate and verified assets must advance');
  await tester.tap(find.byKey(const Key('cancel')));await tester.pump();
  for(var i=0;i<100;i++){
   await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:20)));await tester.pump();
   final label=tester.widget<Text>(find.byKey(const Key('status'))).data!;
   if(label.startsWith('STOP/UNGÜLTIG')&&tester.widget<ElevatedButton>(find.byKey(const Key('start'))).onPressed!=null)break;
  }
  expect(tester.widget<Text>(find.byKey(const Key('status'))).data!,startsWith('STOP/UNGÜLTIG'));
  expect(tester.widget<ElevatedButton>(find.byKey(const Key('start'))).onPressed,isNotNull,reason:'bounded worker cleanup completed before dispose');
  await tester.pumpWidget(const SizedBox.shrink());await tester.pump();
  expect(tester.takeException(),isNull);
 },timeout:const Timeout(Duration(seconds:20)));
}
