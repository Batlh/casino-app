import 'package:flutter_test/flutter_test.dart';
import 'package:labor/worker.dart';
import 'package:labor/cpu_telemetry.dart';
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
 testWidgets('V4 system light/dark', (tester) async {tester.binding.platformDispatcher.platformBrightnessTestValue=Brightness.dark;await tester.pumpWidget(const app.V6LaborApp());await tester.pumpAndSettle();expect(Theme.of(tester.element(find.byType(app.LaborScreen))).brightness,Brightness.dark);tester.binding.platformDispatcher.platformBrightnessTestValue=Brightness.light;await tester.pumpAndSettle();expect(Theme.of(tester.element(find.byType(app.LaborScreen))).brightness,Brightness.light);tester.binding.platformDispatcher.clearPlatformBrightnessTestValue();});
}
