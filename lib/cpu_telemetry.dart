import 'dart:ffi';
import 'dart:io';

// Native calls are made only on the dispatch worker. No affinity, permissions,
// governor, system setting, or native build changes are involved.
abstract class CpuApi {
 int? tid(); int? cpu(); int? threadNs(); int? frequency(int? cpu);
 int? priority(int tid); bool setPriority(int tid,int value);
 bool get hintAvailable; bool openHint(int tid); bool reportHint(int ns); void closeHint();
}
class NoCpuApi implements CpuApi {
 @override int? tid()=>null; @override int? cpu()=>null;
 @override int? threadNs()=>null; @override int? frequency(int? cpu)=>null;
 @override int? priority(int tid)=>null; @override bool setPriority(int tid,int value)=>false;
 @override bool get hintAvailable=>false; @override bool openHint(int tid)=>false;
 @override bool reportHint(int ns)=>false; @override void closeHint(){}
}
final class _Timespec extends Struct { @Long() external int sec; @Long() external int nsec; }
class AndroidCpuApi extends NoCpuApi {
 final DynamicLibrary libc=DynamicLibrary.open('libc.so');
 late final _tid=libc.lookupFunction<Int32 Function(),int Function()>('gettid');
 late final _cpu=libc.lookupFunction<Int32 Function(),int Function()>('sched_getcpu');
 late final _malloc=libc.lookupFunction<Pointer<Void> Function(IntPtr),Pointer<Void> Function(int)>('malloc');
 late final _free=libc.lookupFunction<Void Function(Pointer<Void>),void Function(Pointer<Void>)>('free');
 late final _clock=libc.lookupFunction<Int32 Function(Int32,Pointer<_Timespec>),int Function(int,Pointer<_Timespec>)>('clock_gettime');
 @override int? tid(){try{final v=_tid();return v>0?v:null;}catch(_){return null;}}
 @override int? cpu(){try{final v=_cpu();return v>=0?v:null;}catch(_){return null;}}
 @override int? threadNs(){Pointer<_Timespec> p=nullptr;try{p=_malloc(sizeOf<_Timespec>()).cast();if(p==nullptr||_clock(3,p)!=0)return null;return p.ref.sec*1000000000+p.ref.nsec;}catch(_){return null;}finally{if(p!=nullptr)_free(p.cast());}}
 int? _readFreq(int? c){if(c==null)return null;try{final f=int.tryParse(File('/sys/devices/system/cpu/cpu$c/cpufreq/scaling_cur_freq').readAsStringSync().trim());return f!=null&&f>0?f:null;}catch(_){return null;}}
 @override int? frequency(int? c)=>_readFreq(c);
}
CpuApi cpuApi(){if(!Platform.isAndroid)return NoCpuApi();try{return AndroidCpuApi();}catch(_){return NoCpuApi();}}
class CpuTelemetry {
 final CpuApi api;
 int? _lastTid;
 int threadSwitches=0;
 CpuTelemetry(this.api);
 void start(String v){_lastTid=null;threadSwitches=0;}
 int? sampleFrequency()=>api.frequency(api.cpu());
 Map<String,Object?> measure(void Function() step){
  final tid1=api.tid(),cpu1=api.cpu(),ns1=api.threadNs();
  if(_lastTid!=null&&tid1!=_lastTid)threadSwitches++;
  final w=Stopwatch()..start();
  try{step();}finally{w.stop();}
  final ns2=api.threadNs(),tid2=api.tid(),cpu2=api.cpu();
  if(tid1!=tid2)threadSwitches++;
  _lastTid=tid2;
  final wallNs=w.elapsedTicks*1000000000~/w.frequency;
  return {'tidBefore':tid1,'tidAfter':tid2,'cpuBefore':cpu1,'cpuAfter':cpu2,'threadCpuNs':tid1!=null&&tid1==tid2&&ns1!=null&&ns2!=null&&ns2>=ns1?ns2-ns1:null,'wallNs':wallNs};
 }
 void finish(){}
}
