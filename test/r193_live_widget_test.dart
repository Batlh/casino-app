import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/pinball/experimental_r193/lab_screen.dart';
import 'package:gluckspfennig/games/pinball/experimental_r193/live_session.dart';
import 'package:gluckspfennig/games/pinball/experimental_r193/worker.dart';

/// Deterministic offscreen entry: real solver, no replay/fake world.
/// Production uses the separately verified isolate transport.
class DirectPort implements SessionPort {
  final session=R193LiveSession();
  @override Future<World> start()async=>session.snapshot(includeGeometry:true);
  @override Future<World> step((bool,bool,bool) buttons,int ticks)async {
    session.setControls(left:buttons.$1,right:buttons.$2,pull:buttons.$3);
    session.advance(ticks);
    return session.snapshot();
  }
  @override void close(){}
}
void main() {
  testWidgets('R193 entry, actual manual inputs, committed mesh/ball and release',(tester)async {
    final actual=DirectPort();
    await tester.pumpWidget(R193LabApp(portFactory:()=>actual,autoTick:false));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('physical-table')),findsOneWidget);
    expect(actual.session.table.tick,0);
    expect(actual.session.geometry.length,704);
    final pull=await tester.startGesture(tester.getCenter(find.byKey(const Key('pull-control'))),pointer:101);
    await tester.pump();
    await tester.tap(find.byKey(const Key('step-eight')));
    await tester.pumpAndSettle();
    expect(actual.session.table.tick,8);
    expect(actual.session.inputCounts['pull'],8);
    final painter=(tester.widget<CustomPaint>(find.byKey(const Key('physical-table'))).painter!) as LabPainter;
    expect(painter.world['ball'],actual.session.table.ball.p.list);
    expect(painter.world['plunger'],actual.session.plunger.center.list);
    await pull.up();
    await tester.pump();
    await tester.tap(find.byKey(const Key('step-eight')));
    await tester.pumpAndSettle();
    final rest=actual.session.table.hinges[0].angle;
    final left=await tester.startGesture(tester.getCenter(find.byKey(const Key('left-control'))),pointer:102);
    await tester.pump();
    await tester.tap(find.byKey(const Key('step-eight')));
    await tester.pumpAndSettle();
    expect(actual.session.table.hinges[0].angle,greaterThan(rest));
    expect(actual.session.table.hinges[0].energized,true);
    await left.up();
    await tester.pump();
    await tester.tap(find.byKey(const Key('step-eight')));
    await tester.pumpAndSettle();
    expect(actual.session.table.hinges[0].energized,false);
    final right=await tester.startGesture(tester.getCenter(find.byKey(const Key('right-control'))),pointer:103);
    await tester.pump();
    await tester.tap(find.byKey(const Key('step-eight')));
    await tester.pumpAndSettle();
    expect(actual.session.table.hinges[1].energized,true);
    expect(actual.session.table.hinges[1].angle,greaterThan(actual.session.table.hinges[1].restAngle));
    await right.up();
    await tester.pump();
    await tester.tap(find.byKey(const Key('step-eight')));
    await tester.pumpAndSettle();
    expect(actual.session.table.hinges[1].energized,false);
    expect(actual.session.table.tick,48);
    expect(actual.session.fault,isNull);
    expect(tester.takeException(),isNull);
  });
}

