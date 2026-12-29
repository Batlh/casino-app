import 'dart:typed_data';
import 'package:labor/anzeige/display.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labor/anzeige/frames.dart';
import 'package:labor/cpu_telemetry.dart';
import 'package:labor/main_pinball_v6_labor.dart';
class FrequencyProbe extends NoCpuApi {
 int reads=0;
 @override int? cpu()=>2;
 @override int? frequency(int? cpu){reads++;return 1000;}
}
Float64List state(int us)=>Float64List.fromList(List.generate(52,(i)=>us/1000+i));
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('A5 linear interpolation 60/120 Hz with independent route reset',(){
  for(final hz in [60,120]){
   final s=RouteFrames();
   for(var k=1;k<=60;k++){final t=k*50~/3*1000;s.add(t~/1000,t+1000,state(t));}
   for(var i=7;i<55;i++){
    final t=(i*1000000/hz).round();final p=s.frame(t);
    expect(s.held.last,false);expect(p![23],closeTo((t-33300)/1000+23,.01));
   }
   final fresh=RouteFrames();expect(fresh.frame(1000),isNull);expect(fresh.held.single,true);
  }
 });
 test('A6 missing right endpoint freezes then recovers exactly',(){
  final s=RouteFrames()..add(16,16000,state(16000))..add(33,33000,state(33000));
  expect(s.frame(60000)![23],closeTo(49.7,.01));
  final frozen=s.displayed![23];
  expect(s.frame(75000)![23],frozen);expect(s.frame(83000)![23],frozen);
  s.add(66,84000,state(66000));expect(s.frame(90000)![23],closeTo(79.7,.01));
  expect(s.held,[false,true,true,false]);
 });
 test('frequency read at boundaries only',(){
  final p=FrequencyProbe(),t=CpuTelemetry(p)..start('Z2');
  t.sampleFrequency();for(int i=0;i<100;i++){t.measure((){});}
  t.sampleFrequency();expect(p.reads,2);
 });
 test('series order fixed',()=>expect(measurementOrders,[['Z0','Z1','Z2'],['Z1','Z2','Z0'],['Z2','Z0','Z1']]));
 test('A8 visual FrameTiming callback drain lasts at least 1.5 seconds',()async{
  final session=DisplaySession(fancy:false,record:true);
  session.start(Stopwatch()..start(),const TestVSync());
  final clock=Stopwatch()..start();await session.finish();
  expect(clock.elapsedMilliseconds,greaterThanOrEqualTo(1500));
  session.dispose();
 });
}
