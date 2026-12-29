import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labor/worker.dart';
import 'package:labor/main_pinball_v6_labor.dart' as app;
void main(){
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
}
