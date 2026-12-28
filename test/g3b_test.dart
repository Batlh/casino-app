import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:labor/asset_hashes.dart';
import 'package:labor/worker.dart';
import 'package:labor/cpu_telemetry.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:labor/main_pinball_v6_labor.dart' as app;
class SimApi extends NoCpuApi {
 int t=1,now=0;bool allow=false,hint=false;final priorities=<int,int>{1:0,2:0};final opened=<int>[];int closed=0;
 @override int tid()=>t; @override int cpu()=>t; @override int threadNs()=>now+=100;
 @override int? priority(int t)=>priorities[t];
 @override bool setPriority(int t,int v){if(v==-8&&!allow)return false;priorities[t]=v;return true;}
 @override bool get hintAvailable=>hint; @override bool openHint(int t){opened.add(t);return hint;}
 @override bool reportHint(int ns)=>true; @override void closeHint(){closed++;}
}
void main(){
 test('V4 typed 5-minute cutoff only',(){expect(isPlannedCutoff(RouteCancelled(requestedStopReason(null,true)!,1),null),true);});
 test('V4 manual cancellation wins at deadline',(){expect(requestedStopReason(StopReason.manual,true),StopReason.manual);expect(isPlannedCutoff(const RouteCancelled(StopReason.duration,1),StopReason.manual),false);});
 test('V4 STOP_P4 never neutral',(){expect(isPlannedCutoff(StateError('STOP_P4 cancelled'),null),false);});
 test('V4 worker failure before/after deadline never neutral',(){for(final expired in [true,false]){requestedStopReason(null,expired);expect(isPlannedCutoff(StateError('worker cancelled'),null),false);}});
 test('V4 lifecycle cancellation wins',(){expect(requestedStopReason(StopReason.lifecycle,true),StopReason.lifecycle);expect(isPlannedCutoff(const RouteCancelled(StopReason.lifecycle,1),null),false);});
 test('V5 unsupported C/non-effective B/unreadable frequency',(){final api=SimApi(),t=CpuTelemetry(api);expect(t.support['C'],false);t.start('B');final m=t.measure((){});expect(t.variantEffective,false);expect(m['freqBeforeKHz'],null);expect(m['freqAfterKHz'],null);t.finish();});
 test('V5 migration re-applies B and restores both priorities',(){final api=SimApi()..allow=true;final t=CpuTelemetry(api);t.start('B');t.measure((){expect(api.priorities[1],-8);});api.t=2;t.measure((){expect(api.priorities[2],-8);});expect(t.threadSwitches,1);expect(api.priorities,{1:0,2:0});t.finish();expect(api.priorities,{1:0,2:0});});
 test('V5 migration reopens C and reports work',(){final api=SimApi()..hint=true;final t=CpuTelemetry(api);t.start('C');t.measure((){for(var i=0;i<1000;i++){};});api.t=2;t.measure((){});expect(t.threadSwitches,1);expect(api.opened,[1,2]);expect(t.variantEffective,true);t.finish();});
 testWidgets('V4 system light/dark', (tester) async {tester.binding.platformDispatcher.platformBrightnessTestValue=Brightness.dark;await tester.pumpWidget(const app.V6LaborApp());await tester.pumpAndSettle();expect(Theme.of(tester.element(find.byType(app.LaborScreen))).brightness,Brightness.dark);tester.binding.platformDispatcher.platformBrightnessTestValue=Brightness.light;await tester.pumpAndSettle();expect(Theme.of(tester.element(find.byType(app.LaborScreen))).brightness,Brightness.light);tester.binding.platformDispatcher.clearPlatformBrightnessTestValue();});
 test('V2/V3 Windows exact route, A/D equivalent',() async{
  if(!Platform.isWindows)return;
  final inputs=<String,String>{};for(final e in assetHashes.entries){final bytes=File('assets/${e.key}').readAsBytesSync();expect(sha256.convert(bytes).toString(),e.value);inputs[e.key]=utf8.decode(bytes);}
  final port=V6Port();await port.start();try{
   for(final variant in ['CHECK','A','D']){final r=await executeRoute(port,assets:inputs,windows:true,correctness:variant=='CHECK',paced:variant!='CHECK',variant:variant);expect(r['status'],'PASS_P4');expect(r['committed'],17287);expect(r['deviceEquivalent'],true);expect((r['cpuTelemetry'] as List).length,r['requestCount']);if(variant=='CHECK')expect(r['digests'],jsonDecode(inputs['reference_digests.json']!));print('V2/V3 $variant PASS ${r['committed']} ticks ${r['stateValueCount']} values');}
  }finally{await port.close();}
 },timeout:const Timeout(Duration(minutes:5)));
}
