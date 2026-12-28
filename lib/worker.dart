import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'route_run.dart';
import 'cpu_telemetry.dart';
enum StopReason { manual, lifecycle, duration }
StopReason? requestedStopReason(StopReason? requested,bool expired)=>requested??(expired?StopReason.duration:null);
bool isPlannedCutoff(Object error,StopReason? requested)=>error is RouteCancelled&&error.reason==StopReason.duration&&requested==null;
class RouteCancelled implements Exception { final StopReason reason; final int committed; const RouteCancelled(this.reason,this.committed); @override String toString()=> 'Route cancelled: ${reason.name}'; }
class V6Port{
 final ReceivePort rx=ReceivePort(),errors=ReceivePort();
 final CpuApi? injectedCpuApi;
 V6Port({this.injectedCpuApi});
 Isolate? isolate;SendPort? tx;Completer<Map<String,Object?>>? pending;
 Completer<Map<String,Object?>>? _cancelAck;int? _cancelId;Future<void>? _closing;
 bool closed=false;int id=0;
 bool cancelAcknowledged=false;
 Future<void> start()async{
  if(isolate!=null||closed||_closing!=null)throw StateError('already started');
  final ready=Completer<void>();
  rx.listen((x){
   if(x is SendPort){tx=x;ready.complete();return;}
   if(x is Map){
    final isCancel=x['id']==_cancelId&&_cancelAck!=null;
    final p=isCancel?_cancelAck:pending;if(!isCancel)pending=null;
    if(p!=null&&!p.isCompleted){if(x['error']!=null)p.completeError(StateError(x['error'].toString()));else p.complete(Map<String,Object?>.from(x));}
   }
  });
  errors.listen((error){if(!ready.isCompleted)ready.completeError(StateError(error.toString()));final p=pending;pending=null;if(p!=null&&!p.isCompleted)p.completeError(StateError(error.toString()));final ack=_cancelAck;if(ack!=null&&!ack.isCompleted)ack.completeError(StateError(error.toString()));});
  isolate=await Isolate.spawn(_worker,(rx.sendPort,injectedCpuApi),onError:errors.sendPort);
  await ready.future;
 }
 Future<Map<String,Object?>> send(String cmd,[Map<String,Object?> values=const {}]){
  if(closed||_closing!=null||tx==null||pending!=null)throw StateError('unavailable or busy');
  final p=Completer<Map<String,Object?>>();pending=p;final request=++id;
  tx!.send({'cmd':cmd,'id':request,...values});
  return p.future.then((r){if(r['id']!=request)throw StateError('response ID');return r;});
 }
 Future<void> close()=>_closing??=_closeGracefully();
 Future<void> _closeGracefully()async{
  if(closed)return;
  try{
   final outstanding=pending;
   if(outstanding!=null)try{await outstanding.future.timeout(const Duration(seconds:1));}catch(_){}
   if(tx!=null){
    final ack=Completer<Map<String,Object?>>();_cancelAck=ack;_cancelId=++id;
    tx!.send({'cmd':'cancel','id':_cancelId});
    try{final result=await ack.future.timeout(const Duration(seconds:1));cancelAcknowledged=result['cancelled']==true;}catch(_){}
   }
  }finally{
   closed=true;isolate?.kill(priority:Isolate.immediate);rx.close();errors.close();
   final p=pending;pending=null;if(p!=null&&!p.isCompleted)p.completeError(StateError('closed'));
  }
 }
}
void _worker((SendPort,CpuApi?) arguments){
 final (parent, injectedCpuApi)=arguments;
 final inbox=ReceivePort();parent.send(inbox.sendPort);
 RouteRun? route; Float64List? baseline;Uint8List? phases;Uint16List? counts;List<String>? digests;
 Map<String,String>? inputs;bool? targetWindows;int runID=0;
 final byte=ByteData(8);final telemetry=CpuTelemetry(injectedCpuApi??cpuApi());
 bool same(double a,double b){byte.setFloat64(0,a);final x=byte.getInt64(0);byte.setFloat64(0,b);return x==byte.getInt64(0);}
 inbox.listen((raw){
  final msg=Map<String,Object?>.from(raw as Map),id=msg['id'];
  try{
   switch(msg['cmd']){
    case 'probe':parent.send({'id':id,'variantSupport':telemetry.support});break;
    case 'init':
     if(route!=null&&!route!.finished)throw StateError('previous run active');
     final isCorrect=msg['correctness']==true,windows=msg['windows']==true;
     if(inputs==null){inputs=Map<String,String>.from(msg['assets'] as Map);targetWindows=windows;}
     if(targetWindows!=windows)throw StateError('target change');
     if(!isCorrect&&baseline==null)throw StateError('correctness first');
     telemetry.start(msg['variant'] as String? ?? 'A');
     route=RouteRun(inputs!,windows:windows,correctness:isCorrect);runID++;
     parent.send({'id':id,'runID':runID});break;
    case 'step':
     final r=route!;final n=msg['ticks'] as int;
     final clock=Stopwatch();late int committed;
     final cpuTelemetry=telemetry.measure((){clock.start();committed=r.step(n);clock.stop();},delayUs:msg['delayUs'] as int? ?? 0);
     final extras={'cpuTelemetry':cpuTelemetry,'threadSwitches':telemetry.threadSwitches,'variantEffective':telemetry.variantEffective};
     if(r.finished)telemetry.finish();
     if(!r.finished){parent.send({'id':id,'runID':runID,'committed':r.committedCount,'batchCommitted':committed,'workerUs':clock.elapsedMicroseconds,...extras,'done':false});break;}
     final result=Map<String,Object?>.of(r.result!);
     if(result['status']!='PASS_P4'){parent.send({'id':id,'runID':runID,'committed':r.committedCount,'batchCommitted':committed,'workerUs':clock.elapsedMicroseconds,...extras,'done':true,'result':result});break;}
     final v=result.remove('stateValues') as Float64List,p=result['phases'] as Uint8List,e=result['eventCounts'] as Uint16List;
     if(baseline==null){baseline=v;phases=p;counts=e;digests=List<String>.from(result['digests'] as List);}
     else{
      if(v.length!=baseline!.length||p.length!=phases!.length||e.length!=counts!.length)throw StateError('per-device run length mismatch');
      for(var i=0;i<v.length;i++)if(!same(v[i],baseline![i]))throw StateError('per-device state differs tick ${i~/52+1} index ${i%52}: ${baseline![i]} vs ${v[i]}');
      for(var i=0;i<p.length;i++)if(p[i]!=phases![i]||e[i]!=counts![i])throw StateError('per-device phase/event count differs tick ${i+1}');
      if(r.correctness){final d=result['digests'] as List;for(var i=0;i<d.length;i++)if(d[i]!=digests![i])throw StateError('same-worker digest differs tick ${i+1}');}
     }
     result['deviceEquivalent']=true;result['stateValueCount']=v.length;
     parent.send({'id':id,'runID':runID,'committed':r.committedCount,'batchCommitted':committed,'workerUs':clock.elapsedMicroseconds,...extras,'done':true,'result':result});break;
    case 'cancel':telemetry.finish();route=null;parent.send({'id':id,'runID':runID,'cancelled':true});break;
    default:throw StateError('unknown request');
   }
  }catch(e,st){try{telemetry.finish();}catch(restore){parent.send({'id':id,'error':'$e; $restore','stack':st.toString()});return;}parent.send({'id':id,'error':e.toString(),'stack':st.toString()});}
 });
}
Future<Map<String,Object?>> executeRoute(V6Port port,{required Map<String,String> assets,required bool windows,required bool correctness,required bool paced,void Function(int,int)? onProgress,bool Function()? cancelled,StopReason? Function()? stopReason,String variant='A'} )async{
 final init=await port.send('init',{'assets':assets,'windows':windows,'correctness':correctness,'variant':variant});final rid=init['runID'];
 final clock=Stopwatch()..start();var committed=0,bucket=0,maxDebt=0,late=0;final roundTrips=<int>[];final frames=<Map<String,Object?>>[];int switches=0;bool? effective;
 while(true){
  final reason=stopReason?.call()??(cancelled?.call()==true?StopReason.manual:null);if(reason!=null){await port.send('cancel');throw RouteCancelled(reason,committed);}
  final next=(bucket+1)*50~/3,previous=bucket*50~/3,n=next-previous;
  if(paced&&variant!='D'){final target=next*1000;while(clock.elapsedMicroseconds<target){final wait=target-clock.elapsedMicroseconds;await Future<void>.delayed(Duration(microseconds:wait));}}
  final afterWait=stopReason?.call()??(cancelled?.call()==true?StopReason.manual:null);if(afterWait!=null){await port.send('cancel');throw RouteCancelled(afterWait,committed);}
  final delayUs=paced&&variant=='D'?next*1000-clock.elapsedMicroseconds:0;
  final measuredDue=clock.elapsedMicroseconds~/1000;final due=paced&&variant=='D'&&measuredDue<next?next:measuredDue,rawDebt=due-committed;
  if(paced&&rawDebt>maxDebt)maxDebt=rawDebt;
  if(paced&&rawDebt>n)late++;
  final start=clock.elapsedMicroseconds;final reply=await port.send('step',{'ticks':n,'delayUs':delayUs>0?delayUs:0});roundTrips.add(clock.elapsedMicroseconds-start);
  if(reply['cpuTelemetry'] is Map)frames.add(Map<String,Object?>.from(reply['cpuTelemetry'] as Map));
  switches=(reply['threadSwitches'] as int?)??switches;effective=reply['variantEffective'] as bool?;
  if(reply['runID']!=rid)throw StateError('stale run response');
  final c=reply['committed'] as int,b=reply['batchCommitted'] as int;if(c!=committed+b||b<0||b>n)throw StateError('tick accounting');
  committed=c;bucket++;onProgress?.call(committed,maxDebt);
  if(reply['done']==true){
   final result=Map<String,Object?>.from(reply['result'] as Map);
   return {...result,'paced':paced,'correctness':correctness,'requestCount':bucket,'wallUs':clock.elapsedMicroseconds,'maxDebtTicks':maxDebt,'lateRequests':late,'roundTripUs':roundTrips,'cpuTelemetry':frames,'threadSwitches':switches,'variantEffective':effective,'variant':variant};
  }
  if(b!=n)throw StateError('incomplete request before terminal');
 }
}
