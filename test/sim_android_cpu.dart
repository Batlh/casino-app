import 'dart:isolate';
import 'package:labor/cpu_telemetry.dart';
// Transferable test double; no native handles or device access. Inside worker.
class SimAndroidCpu extends NoCpuApi {
 final SendPort? observer;
 bool hint, failFirstHintReport, refuseSet=false, unreadOld=false, missingReadback=false, wrongReadback=false, refuseRestore=false;
 bool session=false, firstReportFailed=false;
 int thread=1,now=0; final priorities=<int,int>{1:0,2:0};
 SimAndroidCpu({this.observer,this.hint=true,this.failFirstHintReport=false});
 @override int tid()=>thread;
 @override int cpu()=>0;
 @override int threadNs()=>now+=1000;
 @override int? frequency(int? cpu)=>null;
 @override int? priority(int t){
  final v=priorities[t];
  if(v==0&&unreadOld)return null;
  if(v==-8&&missingReadback)return null;
  if(v==-8&&wrongReadback)return -7;
  return v;
 }
 @override bool setPriority(int t,int v){
  if(!priorities.containsKey(t)||(v==-8&&refuseSet)||(v==0&&refuseRestore))return false;
  priorities[t]=v;observer?.send({'priority':v,'tid':t});return true;
 }
 @override bool get hintAvailable=>hint;
 @override bool openHint(int t){session=hint;observer?.send({'session':session});return session;}
 @override bool reportHint(int ns){if(failFirstHintReport&&!firstReportFailed){firstReportFailed=true;return false;}return session;}
 @override void closeHint(){if(session)observer?.send({'session':false});session=false;}
}
