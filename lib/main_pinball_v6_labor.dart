import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kReleaseMode,kDebugMode,visibleForTesting;
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'asset_hashes.dart';
import 'worker.dart';
const _platform=MethodChannel('io.github.batlh.gluckspfennig.labor/export');
const _appVersion='0.10.1+3';
const _flags=<String,bool>{
 'ANSCHLAG':bool.fromEnvironment('ANSCHLAG'),
 'ABBRUCH':bool.fromEnvironment('ABBRUCH'),
 'P3B_STRICT':bool.fromEnvironment('P3B_STRICT'),
 'R196_BROADPHASE':bool.fromEnvironment('R196_BROADPHASE'),
 'T1_PROFILE':bool.fromEnvironment('T1_PROFILE'),
 'PINBALL_R193_LAB':bool.fromEnvironment('PINBALL_R193_LAB'),
};
bool get _flutterTest=>kDebugMode&&Platform.environment['FLUTTER_TEST']=='true';
void main(){
 if(!kReleaseMode&&!_flutterTest)throw StateError('V6 Mess-App requires Release mode');
 if(!(_flags['ANSCHLAG']!&&_flags['R196_BROADPHASE']!&&_flags['P3B_STRICT']!&&!_flags['ABBRUCH']!&&!_flags['T1_PROFILE']!&&_flags['PINBALL_R193_LAB']!))throw StateError('V6 build flags invalid');
 runApp(const V6LaborApp());
}
Object? jsonSafe(Object? value){
 if(value is double&&!value.isFinite)return value.isNaN?'NaN':value.isNegative?'-Infinity':'Infinity';
 if(value is Map)return {for(final e in value.entries)e.key.toString():jsonSafe(e.value)};
 if(value is List)return [for(final x in value)jsonSafe(x)];
 return value;
}
Map<String,Object?> failedRecord(Map<String,Object?> run,{String? fault,int fallbackTick=0}){
 final out=Map<String,Object?>.of(run),state=out['stateValues'];
 final committed=(out['committed'] as int?)??fallbackTick;
 out['committed']=committed;out['valid']=false;out['evaluated']=false;
 out['fault']=fault??out['fault']?.toString()??out['status']?.toString()??'Unbekannter Fehler';
 out['timing']=<String,Object?>{};
 if(state is List){
  final count=state.length~/52,keep=count<200?count:200,start=(count-keep)*52;
  out['stateValues']=state.sublist(start,count*52);
  out['stateValuesFirstTick']=count-keep+1;
  out['stateValuesTicks']=keep;
  out['stateValuesTruncated']=count>keep;
  out['stateValuesOriginalCount']=state.length;
 }else{out['stateValuesUnavailable']=true;}
 return out;
}
String shortError(Object? raw){
 final s=(raw?.toString()??'Unbekannter Fehler').replaceAll(RegExp(r'[\r\n]+'),' ');
 return s.length>180?s.substring(0,180)+'...':s;
}
Uint8List exportPayload(List<Map<String,Object?>> runs,List<Map<String,Object?>> samples,[Map<String,bool> variantSupport=const {}])=>
 Uint8List.fromList(utf8.encode(jsonEncode(jsonSafe({
  'appVersion':_appVersion,'platform':Platform.operatingSystem,'platformVersion':Platform.version,
  'releaseMode':kReleaseMode,'buildFlags':_flags,'deviceSamples':samples,'results':runs,'variantSupport':variantSupport,
 }))));
class _StoredFailure implements Exception{
 final String summary;const _StoredFailure(this.summary);
 @override String toString()=>summary;
}
class V6LaborApp extends StatelessWidget{
 const V6LaborApp({super.key});
 @override Widget build(BuildContext context)=>MaterialApp(theme:ThemeData.light(),darkTheme:ThemeData.dark(),themeMode:ThemeMode.system,title:'Glückspfennig - V6 Labor',home:const LaborScreen());
}
Map<String,Object?> timingSummary(Map<String,Object?> run){
 final x=run['stepTicks'] as List,f=run['frequency'] as int,n=x.length;
 final sample=<double>[],warm=<double>[];double max=0;int maxStart=0,maxEnd=0,above5=0,above8=0,above12=0,above16=0;
 for(var k=1;k*50~/3<=n;k++){final a=(k-1)*50~/3,b=k*50~/3;var sum=0;for(var i=a;i<b;i++)sum+=x[i] as int;final ms=sum*1000/f;
  if(k<=5){warm.add(ms);continue;}sample.add(ms);if(ms>max){max=ms;maxStart=a+1;maxEnd=b;}if(ms>5)above5++;if(ms>8)above8++;if(ms>12)above12++;if(ms>16.67)above16++;
 }
 sample.sort();if(sample.isEmpty)return {'n':0,'warmup':warm};
 double quantile(double p)=>sample[(p*sample.length).ceil()-1];
 return {'n':sample.length,'warmup':warm,'p50':quantile(.5),'p95':quantile(.95),'p99':quantile(.99),'max':max,'maxStart':maxStart,'maxEnd':maxEnd,'above5':above5,'above8':above8,'above12':above12,'above16_67':above16};
}
Map<String,Object?> acceptedRun(Map<String,Object?> run){
 run['valid']=true;run['evaluated']=true;run['timing']=timingSummary(run);return run;
}
List<List<String>> measurementOrders(Map<String,bool> support)=>[
 for(final order in const [['A','B','C','D'],['D','C','B','A'],['B','A','D','C']])
  [for(final variant in order)if(variant!='C'||support['C']==true)variant]
];
bool durationEligible(String variant,Map<String,bool> support,List<Map<String,Object?>> runs){
 if((variant!='B'&&variant!='C')||support[variant]!=true)return false;
 final initial=runs.where((r)=>r['variant']==variant&&r['thermalRoute']==null).toList();
 return initial.length==3&&initial.every((r)=>r['valid']==true&&r['variantEffective']==true);
}
class LaborScreen extends StatefulWidget{
 const LaborScreen({super.key,this.testFailedRun,this.testExportSink});
 @visibleForTesting final Map<String,Object?>? testFailedRun;
 @visibleForTesting final Future<String?> Function(Uint8List)? testExportSink;
 @override State<LaborScreen> createState()=>_LaborScreenState();
}
class _LaborScreenState extends State<LaborScreen> with WidgetsBindingObserver{
 V6Port? port;Map<String,String>? inputs;bool busy=false,abort=false,hasBaseline=false;
 StopReason? requestedStop;String durationVariant='B';Map<String,bool> variantSupport={};
 String status='Bereit. Keine Produktdaten.';int ticks=0,debt=0,lastObservedTick=0;
 final runs=<Map<String,Object?>>[];
 final deviceSamples=<Map<String,Object?>>[];
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);}
 @override void didChangeAppLifecycleState(AppLifecycleState s){if(s!=AppLifecycleState.resumed&&busy){abort=true;requestedStop=StopReason.lifecycle;keepOn(false).catchError((Object _){});}}
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);abort=true;requestedStop=StopReason.lifecycle;if(!busy){port?.close();port=null;}keepOn(false).catchError((Object _){});super.dispose();}
 Future<void> keepOn(bool enabled)async{if(Platform.isAndroid)await _platform.invokeMethod<void>('keepScreenOn',enabled);}
 Never storeFailure(Map<String,Object?> data,{String? fault}){final invalid=failedRecord(data,fault:fault,fallbackTick:lastObservedTick);runs.add(invalid);throw _StoredFailure('Tick ${invalid['committed']}: ${shortError(invalid['fault'])}');}
 Future<Map<String,String>> loadInputs()async{
  final r=<String,String>{};
  for(final entry in assetHashes.entries){
   final d=await rootBundle.load('assets/${entry.key}'),bytes=d.buffer.asUint8List(d.offsetInBytes,d.lengthInBytes);
   if(sha256.convert(bytes).toString()!=entry.value)throw StateError('Asset SHA mismatch: ${entry.key}');
   r[entry.key]=utf8.decode(bytes);
  }
  return r;
 }
 Future<Map<String,Object?>> readDevice()async{
  if(!Platform.isAndroid)return {'platform':Platform.operatingSystem,'time':DateTime.now().toIso8601String()};
  final m=await _platform.invokeMapMethod<String,Object?>('deviceStatus');
  if(m==null)throw StateError('device status unavailable');
  return {...m,'time':DateTime.now().toIso8601String()};
 }
 void thermalGuard(Map<String,Object?> x,{bool starting=false}){
  if(!Platform.isAndroid)return;
  if(x['plugged']!=0)throw StateError('Messung nur ohne Ladekabel');
  final therm=x['thermalStatus'];
  if(therm is int&&(starting?therm>=2:therm>=3))throw StateError('Gerät zu warm oder Thermalwarnung');
 }
 Future<void> start({bool thermal=false})async{
  if(busy)return;
  setState((){busy=true;abort=false;requestedStop=null;ticks=0;debt=0;lastObservedTick=0;status='Prüfe Assets und starte Worker';if(!thermal){runs.clear();deviceSamples.clear();hasBaseline=false;}});
  try{
   await keepOn(true);
   if(_flutterTest&&widget.testFailedRun!=null)storeFailure(widget.testFailedRun!);
   inputs??=await loadInputs();
   if(port==null){port=V6Port();await port!.start();}
   final initial=await readDevice();thermalGuard(initial,starting:true);deviceSamples.add(initial);
   if(!thermal)variantSupport=Map<String,bool>.unmodifiable(Map<String,bool>.from((await port!.send('probe'))['variantSupport'] as Map));
   int priorProgress=-100,lastCommitted=0;bool partial=false;
   Stopwatch? thermalClock;
   Future<Map<String,Object?>> one(bool correct,bool paced,String variant)async{
    priorProgress=-100;lastCommitted=0;
    final r=await executeRoute(port!,assets:inputs!,windows:Platform.isWindows,correctness:correct,paced:paced,variant:variant,stopReason:()=>requestedStopReason(requestedStop,thermalClock!=null&&thermalClock.elapsed>=const Duration(minutes:5)),
     onProgress:(t,d){lastCommitted=t;lastObservedTick=t;if(mounted&&(t-priorProgress>=100)){priorProgress=t;setState((){ticks=t;debt=d;});}});
    if(r['status']!='PASS_P4')storeFailure(r);
    if(requestedStop!=null)throw RouteCancelled(requestedStop!,lastCommitted);
    try{final sample=await readDevice();deviceSamples.add(sample);thermalGuard(sample);r['deviceStatus']=sample;}catch(e){storeFailure({...r,'status':'STOP_DEVICE','originalStatus':r['status']},fault:e.toString());}
    return acceptedRun(r);
   }
   if(!thermal){
    final r=await one(true,false,'CHECK');runs.add(r);hasBaseline=true;
    for(final (i,order) in measurementOrders(variantSupport).indexed){
     for(final variant in order){
      if(mounted)setState(()=>status='Runde ${i+1}/3: $variant (5 s Pause)');
      final pause=Stopwatch()..start();await Future<void>.delayed(const Duration(seconds:5));pause.stop();
      final run=await one(false,true,variant);run['round']=i+1;run['pauseBeforeUs']=pause.elapsedMicroseconds;runs.add(run);
     }
    }
    for(var i=1;i<=3;i++){
     if(mounted)setState(()=>status='Ohne Takt $i/3 (5 s Pause)');
     final pause=Stopwatch()..start();await Future<void>.delayed(const Duration(seconds:5));pause.stop();final run=await one(false,false,'UNPACED');run['pauseBeforeUs']=pause.elapsedMicroseconds;runs.add(run);
    }
   }else{
    if(!hasBaseline||!durationEligible(durationVariant,variantSupport,runs))throw StateError('Prüflauf zuerst');
    final clock=Stopwatch()..start();thermalClock=clock;int count=0;
    while(clock.elapsed<const Duration(minutes:5)){
     if(mounted)setState(()=>status='Dauerlauf: Route ${count+1}');
     try{
      final run=await one(false,true,durationVariant);run['thermalWallUs']=clock.elapsedMicroseconds;run['thermalRoute']=++count;runs.add(run);
     }on RouteCancelled catch(e){
      if(isPlannedCutoff(e,requestedStop)){
       runs.add({'status':'THERMAL_PARTIAL_NOT_EVALUATED','variant':durationVariant,'correctness':false,'paced':true,'committed':e.committed,'thermalWallUs':clock.elapsedMicroseconds,'thermalRoute':count+1,'timing':{},'valid':false,'evaluated':false});partial=true;break;
      }
      rethrow;
     }
    }
    thermalClock=null;deviceSamples.add(await readDevice());
   }
   if(mounted)setState(()=>status=partial?'Dauerlauf planmäßig beendet, letzte Teilroute nicht gewertet':'Fertig: ${runs.where((r)=>r['valid']==true).length} vollständige Läufe. Export möglich.');
  }catch(e){
   if(e is! _StoredFailure){runs.add(failedRecord({'status':e is RouteCancelled?'STOP_CANCELLED_${e.reason.name.toUpperCase()}':'STOP_TRANSPORT','committed':lastObservedTick},fault:e.toString()));}
   if(mounted)setState(()=>status='STOP/UNGÜLTIG: ${e is _StoredFailure?e.summary:'Tick $lastObservedTick: ${shortError(e)}'}');
   await port?.close();port=null;hasBaseline=false;
  }
  finally{
   if(!mounted){await port?.close();port=null;}
   try{await keepOn(false);}catch(e){if(mounted)setState(()=>status='WARNUNG: Bildschirmfreigabe fehlgeschlagen: ${shortError(e)}');}
   if(mounted)setState(()=>busy=false);
  }
 }
 Future<void> export()async{
  if(busy||runs.isEmpty)return;
  try{final payload=exportPayload(runs,deviceSamples,variantSupport);String? uri;if(_flutterTest&&widget.testExportSink!=null){uri=await widget.testExportSink!(payload);}else if(Platform.isAndroid){uri=await _platform.invokeMethod<String>('save',payload);}else if(Platform.isWindows){final root=await Directory.systemTemp.createTemp('V6-Labor-Export-');final file=File(root.path+'/V6-Labor-Messwerte.json');await file.writeAsBytes(payload,flush:true);uri=file.path;}else{throw UnsupportedError('Export platform');}if(mounted)setState(()=>status=uri==null?'Export abgebrochen':'Export gespeichert: '+uri);}catch(e){if(mounted)setState(()=>status='Exportfehler: $e');}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Glückspfennig - V6 Labor')),body:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  const Text('Zwei-Kugel-Messroute, keine spielbare App. Nominale 60-Hz-Physikzeit ist keine Display-FPS-Messung.'),
  if(Platform.isWindows)const Text('Windows: Fokuswechsel oder Klick in ein anderes Fenster kann den Lauf abbrechen.'),
  const SizedBox(height:12),Text(status,key:const Key('status')),Text('Ticks: $ticks | Tickschuld: $debt',key:const Key('progress')),
  const SizedBox(height:8),Wrap(spacing:8,children:[
   ElevatedButton(key:const Key('start'),onPressed:busy?null:()=>start(),child:const Text('Start: Prüflauf + Messserie')),
   DropdownButton<String>(value:durationVariant,items:[for(final v in ['B','C'])DropdownMenuItem(value:v,enabled:durationEligible(v,variantSupport,runs),child:Text('Dauerlauf $v'))],onChanged:busy||!hasBaseline?null:(v){if(v!=null)setState(()=>durationVariant=v);}),
   ElevatedButton(key:const Key('thermal'),onPressed:busy||!hasBaseline||!durationEligible(durationVariant,variantSupport,runs)?null:()=>start(thermal:true),child:const Text('5-min Dauerlauf')),
   ElevatedButton(key:const Key('cancel'),onPressed:busy?()=>setState((){abort=true;requestedStop=StopReason.manual;}):null,child:const Text('Abbrechen')),
   ElevatedButton(key:const Key('export'),onPressed:busy||runs.isEmpty?null:export,child:const Text('JSON exportieren'))]),
  if(variantSupport['C']==false)const Text('C nicht unterstützt'),if(runs.any((r)=>r['variant']=='B'&&r['variantEffective']==false))const Text('B nicht wirksam gesetzt'),if(runs.any((r)=>r['variant']=='C'&&r['variantEffective']==false))const Text('C nicht durchgängig wirksam'),
  Expanded(child:ListView(children:[for(final r in runs)Text('${r['status']=='THERMAL_PARTIAL_NOT_EVALUATED'?'Teilroute nicht gewertet':r['valid']==false?'UNGÜLTIG: ${r['status']}':r['correctness']==true?"Prüflauf":r['paced']==true?"60 Hz":"Ohne Takt"} | ${r['variant']??'-'} | ${r['committed']} Ticks | ${r['status']=='THERMAL_PARTIAL_NOT_EVALUATED'?'':r['valid']==false?shortError(r['fault']):'p95 ${(r['timing'] as Map)['p95']} ms'}')]))
 ])));
}
