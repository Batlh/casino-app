import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter_test/flutter_test.dart';
import 'package:labor/cpu_telemetry.dart';
import 'package:labor/worker.dart';
import 'package:labor/main_pinball_v6_labor.dart' as app;
import 'sim_android_cpu.dart';
void main(){
 test('P3 old unreadable never sets',(){final a=SimAndroidCpu()..unreadOld=true;final t=CpuTelemetry(a)..start('B');t.measure((){expect(a.priorities[1],0);});expect(t.variantEffective,false);expect(a.priorities[1],0);});
 test('P3 refused set distinct from missing readback',(){final a=SimAndroidCpu()..refuseSet=true;final t=CpuTelemetry(a)..start('B');t.measure((){expect(a.priorities[1],0);});expect(t.variantEffective,false);expect(a.priorities[1],0);});
 test('P3 successful setter, missing readback still restores',(){final a=SimAndroidCpu()..missingReadback=true;final t=CpuTelemetry(a)..start('B');t.measure((){expect(a.priorities[1],-8);});expect(t.variantEffective,false);expect(a.priorities[1],0);});
 test('P3 successful setter, wrong readback still restores',(){final a=SimAndroidCpu()..wrongReadback=true;final t=CpuTelemetry(a)..start('B');t.measure((){expect(a.priorities[1],-8);});expect(t.variantEffective,false);expect(a.priorities[1],0);});
 test('P3 computation error restores before propagation',(){final a=SimAndroidCpu();final t=CpuTelemetry(a)..start('B');expect(()=>t.measure(()=>throw StateError('physics error')),throwsA(isA<StateError>().having((e)=>e.message,'physics','physics error')));expect(a.priorities[1],0);});
 test('P3 restore failure is STOP',(){final a=SimAndroidCpu()..refuseRestore=true;final t=CpuTelemetry(a)..start('B');expect(()=>t.measure((){}),throwsA(isA<StateError>().having((e)=>e.message,'STOP',startsWith('STOP_PRIORITY_RESTORE:'))));expect(a.priorities[1],-8);});
 test('P4 old thread disappears between frames, no stale restoration',(){final a=SimAndroidCpu();final t=CpuTelemetry(a)..start('B');t.measure((){expect(a.priorities[1],-8);});expect(a.priorities[1],0);a.priorities.remove(1);a.thread=2;t.measure((){expect(a.priorities[2],-8);});expect(a.priorities[2],0);expect(t.variantEffective,true);expect(t.threadSwitches,1);t.finish();});
 test('P5 C first report fails; initial support immutable, all 3 C runs, only C excluded',(){final a=SimAndroidCpu(failFirstHintReport:true);final t=CpuTelemetry(a);final support=Map<String,bool>.unmodifiable(t.support),runs=<Map<String,Object?>>[];for(final order in app.measurementOrders(support)){for(final v in order){t.start(v);t.measure((){});t.finish();runs.add({'variant':v,'variantEffective':t.variantEffective,'valid':true});}}expect(support['C'],true);expect(runs.where((r)=>r['variant']=='C').map((r)=>r['variantEffective']),[false,true,true]);expect(app.durationEligible('B',support,runs),true);expect(app.durationEligible('C',support,runs),false);expect(app.durationEligible('D',support,runs),false);});
 test('P6 startup unavailable C omitted from all rounds, B still available',(){final support=CpuTelemetry(SimAndroidCpu(hint:false)).support;expect(support['C'],false);expect(app.measurementOrders(support),[['A','B','D'],['D','B','A'],['B','A','D']]);});
 test('P7 typed manual and lifecycle reasons distinct',(){for(final s in [StopReason.manual,StopReason.lifecycle]){expect(requestedStopReason(s,true),s);expect(isPlannedCutoff(RouteCancelled(s,1),s),false);}});
 for(final lifecycle in [false,true])testWidgets('P7 actual UI export ${lifecycle?'lifecycle':'manual'}', (tester) async{
  Map? exported;
  await tester.pumpWidget(MaterialApp(home:app.LaborScreen(testExportSink:(bytes)async{exported=jsonDecode(utf8.decode(bytes)) as Map;return 'test';})));
  await tester.tap(find.byKey(const Key('start')));await tester.pump();
  bool progress=false;
  for(var i=0;i<150;i++){await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:20)));await tester.pump();if(!tester.widget<Text>(find.byKey(const Key('progress'))).data!.startsWith('Ticks: 0')){progress=true;break;}}
  expect(progress,true);
  if(lifecycle){tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);}else{await tester.tap(find.byKey(const Key('cancel')));}
  await tester.pump();
  for(var i=0;i<150;i++){await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:20)));if(lifecycle)tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);await tester.pump();if(tester.widget<ElevatedButton>(find.byKey(const Key('export'))).onPressed!=null)break;}
  expect(tester.widget<ElevatedButton>(find.byKey(const Key('export'))).onPressed,isNotNull);
  await tester.tap(find.byKey(const Key('export')));await tester.pumpAndSettle();
  final record=(exported!['results'] as List).last as Map;
  expect(record['status'],lifecycle?'STOP_CANCELLED_LIFECYCLE':'STOP_CANCELLED_MANUAL');
  expect(record['valid'],false);await tester.pumpWidget(const SizedBox.shrink());await tester.pump();expect(tester.takeException(),isNull);
 },timeout:const Timeout(Duration(seconds:20)));
 test('P8 real worker close idle and pending, restores priority and closes session',()async{
  if(!Platform.isWindows)return;
  final inputs={for(final f in Directory('assets').listSync().whereType<File>())f.uri.pathSegments.last:f.readAsStringSync()};
  for(final pending in [false,true])for(final variant in ['B','C']){
   final receiver=ReceivePort();final events=<Map>[];receiver.listen((x)=>events.add(x as Map));final port=V6Port(injectedCpuApi:SimAndroidCpu(observer:receiver.sendPort));await port.start();
   // Correctness true even for the short probe: no baseline shortcut.
   await port.send('init',{'assets':inputs,'windows':true,'correctness':true,'variant':variant});
   final first=port.send('step',{'ticks':16});if(!pending)await first;
   final clock=Stopwatch()..start();await port.close();clock.stop();await first;await Future<void>.delayed(const Duration(milliseconds:20));
   expect(port.cancelAcknowledged,true);expect(port.closed,true);expect(clock.elapsedMilliseconds,lessThan(2100));
   if(variant=='B')expect(events.where((e)=>e.containsKey('priority')).map((e)=>e['priority']),[-8,0]);
   if(variant=='C')expect(events.where((e)=>e.containsKey('session')).map((e)=>e['session']),[true,false]);receiver.close();
  }
 },timeout:const Timeout(Duration(seconds:20)));
}
