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
class AndroidCpuApi implements CpuApi {
 final DynamicLibrary libc=DynamicLibrary.open('libc.so');
 late final _tid=libc.lookupFunction<Int32 Function(),int Function()>('gettid');
 late final _cpu=libc.lookupFunction<Int32 Function(),int Function()>('sched_getcpu');
 late final _malloc=libc.lookupFunction<Pointer<Void> Function(IntPtr),Pointer<Void> Function(int)>('malloc');
 late final _free=libc.lookupFunction<Void Function(Pointer<Void>),void Function(Pointer<Void>)>('free');
 late final _clock=libc.lookupFunction<Int32 Function(Int32,Pointer<_Timespec>),int Function(int,Pointer<_Timespec>)>('clock_gettime');
 late final _get=libc.lookupFunction<Int32 Function(Int32,Int32),int Function(int,int)>('getpriority');
 late final _set=libc.lookupFunction<Int32 Function(Int32,Int32,Int32),int Function(int,int,int)>('setpriority');
 late final _errno=libc.lookupFunction<Pointer<Int32> Function(),Pointer<Int32> Function()>('__errno');
 Pointer<Void> _manager=nullptr,_session=nullptr;
 late final DynamicLibrary _android=DynamicLibrary.open('libandroid.so');
 late final _getManager=_android.lookupFunction<Pointer<Void> Function(),Pointer<Void> Function()>('APerformanceHint_getManager');
 late final _create=_android.lookupFunction<Pointer<Void> Function(Pointer<Void>,Pointer<Int32>,IntPtr,Int64),Pointer<Void> Function(Pointer<Void>,Pointer<Int32>,int,int)>('APerformanceHint_createSession');
 late final _report=_android.lookupFunction<Int32 Function(Pointer<Void>,Int64),int Function(Pointer<Void>,int)>('APerformanceHint_reportActualWorkDuration');
 late final _close=_android.lookupFunction<Void Function(Pointer<Void>),void Function(Pointer<Void>)>('APerformanceHint_closeSession');
 bool _freqReadable=false,_hintReady=false;
 AndroidCpuApi(){
  _freqReadable=_readFreq(cpu())!=null;
  try{_manager=_getManager();if(_manager!=nullptr){_hintReady=true; // probe actual callable session on the worker
    final t=tid();_hintReady=t!=null&&openHint(t);closeHint();}}
  catch(_){_hintReady=false;_manager=nullptr;}
 }
 @override int? tid(){try{final v=_tid();return v>0?v:null;}catch(_){return null;}}
 @override int? cpu(){try{final v=_cpu();return v>=0?v:null;}catch(_){return null;}}
 @override int? threadNs(){Pointer<_Timespec> p=nullptr;try{p=_malloc(sizeOf<_Timespec>()).cast();if(p==nullptr||_clock(3,p)!=0)return null;return p.ref.sec*1000000000+p.ref.nsec;}catch(_){return null;}finally{if(p!=nullptr)_free(p.cast());}}
 int? _readFreq(int? c){if(c==null)return null;try{final f=int.tryParse(File('/sys/devices/system/cpu/cpu$c/cpufreq/scaling_cur_freq').readAsStringSync().trim());return f!=null&&f>0?f:null;}catch(_){return null;}}
 @override int? frequency(int? c)=>_freqReadable?_readFreq(c):null;
 @override int? priority(int t){try{_errno().value=0;final p=_get(0,t);return _errno().value==0?p:null;}catch(_){return null;}}
 @override bool setPriority(int t,int v){try{return _set(0,t,v)==0&&priority(t)==v;}catch(_){return false;}}
 @override bool get hintAvailable=>_hintReady;
 @override bool openHint(int t){if(!_hintReady)return false;closeHint();Pointer<Int32> p=nullptr;try{p=_malloc(sizeOf<Int32>()).cast();if(p==nullptr)return false;p.value=t;_session=_create(_manager,p,1,8000000);return _session!=nullptr;}catch(_){return false;}finally{if(p!=nullptr)_free(p.cast());}}
 @override bool reportHint(int ns){try{return _session!=nullptr&&ns>0&&_report(_session,ns)==0;}catch(_){return false;}}
 @override void closeHint(){if(_session!=nullptr){try{_close(_session);}finally{_session=nullptr;}}}
}
CpuApi cpuApi(){if(!Platform.isAndroid)return NoCpuApi();try{return AndroidCpuApi();}catch(_){return NoCpuApi();}}
class CpuTelemetry {
 final CpuApi api;
 String variant='A';int? _lastTid;int threadSwitches=0;bool? variantEffective;
 final Map<int,int> _priorities={};
 CpuTelemetry(this.api);
 Map<String,bool> get support=>{'A':true,'B':true,'C':api.hintAvailable,'D':true};
 void start(String v){finish();variant=v;_lastTid=null;threadSwitches=0;variantEffective=v=='B'||v=='C'?true:null;}
 void _prepare(int? tid){
  if(_lastTid!=null&&tid!=_lastTid)threadSwitches++;
  if(variant=='B'&&tid!=null&&!_priorities.containsKey(tid)){
   final old=api.priority(tid);if(old==null){variantEffective=false;}else{if(api.setPriority(tid,-8)){_priorities[tid]=old;}else{variantEffective=false;}}
  }else if(variant=='B'&&tid==null){variantEffective=false;}
  if(variant=='C'&&(_lastTid==null||tid!=_lastTid))if(tid==null||!api.openHint(tid))variantEffective=false;
  _lastTid=tid;
 }
 Map<String,Object?> measure(void Function() step,{int delayUs=0}){
  if(variant=='D'&&delayUs>0){final wait=Stopwatch()..start();while(wait.elapsedMicroseconds<delayUs){}}
  final tid1=api.tid();_prepare(tid1);
  final cpu1=api.cpu(),freq1=api.frequency(cpu1),ns1=api.threadNs();
  final w=Stopwatch()..start();step();w.stop();
  final ns2=api.threadNs(),tid2=api.tid(),cpu2=api.cpu(),freq2=api.frequency(cpu2);
  if(tid1!=tid2){threadSwitches++; _lastTid=null; if(variant=='B'||variant=='C')variantEffective=false;}
  final wallNs=w.elapsedTicks*1000000000~/w.frequency;
  if(variant=='C'&&!api.reportHint(wallNs))variantEffective=false;
  return {'tidBefore':tid1,'tidAfter':tid2,'cpuBefore':cpu1,'cpuAfter':cpu2,'freqBeforeKHz':freq1,'freqAfterKHz':freq2,'threadCpuNs':tid1!=null&&tid1==tid2&&ns1!=null&&ns2!=null&&ns2>=ns1?ns2-ns1:null,'wallNs':wallNs};
 }
 void finish(){
  api.closeHint();
  for(final e in _priorities.entries){if(!api.setPriority(e.key,e.value))throw StateError('Worker priority restoration failed for thread ${e.key}');}
  _priorities.clear();
 }
}
