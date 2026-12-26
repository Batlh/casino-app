import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/main.dart' as app;
import 'package:gluckspfennig/games/pinball/experimental_r193/lab_screen.dart';

void main() {
 testWidgets('explicit PINBALL_R193_LAB flag selects actual app entry before storage',(tester)async {
   expect(const bool.fromEnvironment('PINBALL_R193_LAB'),true);
   await app.main();
   await tester.pump();
   expect(find.byType(R193LabScreen),findsOneWidget);
   expect(find.textContaining('R193 Physiklabor'),findsOneWidget);
   // Isolate start is asynchronous; test harness wall clock must be used.
   for(var i=0;i<20&&find.byKey(const Key('physical-table')).evaluate().isEmpty;i++){
     await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:100)));
     await tester.pump();
   }
   expect(find.byKey(const Key('physical-table')),findsOneWidget);
   expect(find.textContaining('Simulation: 0 ms'),findsOneWidget);
   final p=(tester.widget<CustomPaint>(find.byKey(const Key('physical-table'))).painter!) as LabPainter;
   expect(p.geometry.length,704);
   expect(p.world['tick'],0);
   await tester.pumpWidget(const SizedBox.shrink());
   await tester.pump();
   expect(tester.takeException(),isNull);
 });
}

