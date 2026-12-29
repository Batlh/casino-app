import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'anzeige/display.dart';
import 'anzeige/table.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kReleaseMode,kDebugMode,visibleForTesting;
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'asset_hashes.dart';
import 'worker.dart';
const _platform=MethodChannel('io.github.batlh.gluckspfennig.labor/export');
const _appVersion='0.10.1+5';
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
 out['timing']=<String,Object?>{};for(final e in emptyFrameLists.entries){out.putIfAbsent(e.key,()=>e.value);}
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
Uint8List exportPayload(List<Map<String,Object?>> runs,List<Map<String,Object?>> samples)=>
 Uint8List.fromList(utf8.encode(jsonEncode(jsonSafe({
  'appVersion':_appVersion,'platform':Platform.operatingSystem,'platformVersion':Platform.version,
  'releaseMode':kReleaseMode,'buildFlags':_flags,'deviceSamples':samples,'results':runs,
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
const measurementOrders=[['Z0','Z1','Z2'],['Z1','Z2','Z0'],['Z2','Z0','Z1']];
const emptyFrameLists=<String,Object?>{'shownUs':<int>[],'shownSimUs':<int>[],'held':<bool>[],'buildUs':<int>[],'rasterUs':<int>[],'vsyncUs':<int>[],'shownFrameNumbers':<int>[],'timingFrameNumbers':<int>[]};
class LaborScreen extends StatefulWidget{
 const LaborScreen({super.key,this.testFailedRun,this.testExportSink});
 @visibleForTesting final Map<String,Object?>? testFailedRun;
 @visibleForTesting final Future<String?> Function(Uint8List)? testExportSink;
 @override State<LaborScreen> createState()=>_LaborScreenState();
}
class _LaborScreenState extends State<LaborScreen> with WidgetsBindingObserver,TickerProviderStateMixin{
 V6Port? port;Map<String,String>? inputs;bool busy=false,abort=false,hasBaseline=false;
 StopReason? requestedStop;String viewVariant='Z1';DisplaySession? display;TableGeometry? geometry;TableRasterCache? tableCache;ui.Image? displayImage;Size tableViewport=Size.zero;bool viewing=false;int viewLagUs=33300;
 String status='Bereit. Keine Produktdaten.';int ticks=0,debt=0,lastObservedTick=0;
 final runs=<Map<String,Object?>>[];
 final deviceSamples=<Map<String,Object?>>[];
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);}
 @override void didChangeAppLifecycleState(AppLifecycleState s){if(s!=AppLifecycleState.resumed&&busy){abort=true;requestedStop=StopReason.lifecycle;keepOn(false).catchError((Object _){});}}
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);abort=true;requestedStop=StopReason.lifecycle;if(!busy){port?.close();port=null;}keepOn(false).catchError((Object _){});display?.stopTicker();tableCache?.dispose();super.dispose();}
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
 Future<void> start({bool view=false})async{
  if(busy)return;
  setState((){busy=true;viewing=view;abort=false;requestedStop=null;ticks=0;debt=0;lastObservedTick=0;status='Prüfe Assets und starte Worker';if(!view){runs.clear();deviceSamples.clear();hasBaseline=false;}});
  try{
   await keepOn(true);
   if(_flutterTest&&widget.testFailedRun!=null)storeFailure(widget.testFailedRun!);
   inputs??=await loadInputs();
   geometry??=TableGeometry(inputs!['reference_geometry.json']!);
   tableCache??=TableRasterCache(geometry!);
   if(!view||port==null){await port?.close();port=V6Port();hasBaseline=false;await port!.start();}
   final initial=await readDevice();
   if(!view){thermalGuard(initial,starting:true);deviceSamples.add(initial);}
   int priorProgress=-100,lastCommitted=0;int previousDrainUs=0;
   Stopwatch? thermalClock;
   Future<Map<String,Object?>> one(bool correct,bool paced,String variant)async{
    priorProgress=-100;lastCommitted=0;
    final visual=variant=='Z1'||variant=='Z2';
    final hzBefore=mounted?View.of(context).display.refreshRate:null;
    if(visual){
     // The controls and viewport have settled before static raster preparation.
     try{await WidgetsBinding.instance.endOfFrame.timeout(const Duration(seconds:1));}catch(e){if(requestedStop!=null)throw RouteCancelled(requestedStop!,0);rethrow;}
     if(requestedStop!=null)throw RouteCancelled(requestedStop!,0);
     if(!mounted)throw StateError('display no longer mounted');
     final cached=await tableCache!.prepare(tableViewport,View.of(context).devicePixelRatio,Theme.of(context).brightness==Brightness.dark);
     if(!mounted)throw StateError('display no longer mounted');
     if(requestedStop!=null)throw RouteCancelled(requestedStop!,0);
     displayImage=cached;
    }
    final session=visual?DisplaySession(fancy:variant=='Z2',record:!view,lagUs:view?viewLagUs:33300):null;
    if(mounted)setState(()=>display=session);
    Map<String,Object?> r;RouteCancelled? cancellation;double? hzAfter;
    try{
     r=await executeRoute(port!,assets:inputs!,windows:Platform.isWindows,correctness:correct,paced:paced,variant:variant,
      stopReason:()=>requestedStopReason(requestedStop,thermalClock!=null&&thermalClock.elapsed>=const Duration(minutes:5)),
      onClock:(clock){if(mounted)session?.start(clock,this);},
      onState:(t,ready,values)=>session?.frames.add(t,ready,values),
      onProgress:(t,d){lastCommitted=t;lastObservedTick=t;if(mounted&&!visual&&(t-priorProgress>=100)){priorProgress=t;setState((){ticks=t;debt=d;});}});
    }on RouteCancelled catch(e){cancellation=e;r=Map<String,Object?>.of(e.observed);}
    finally{
     hzAfter=mounted?View.of(context).display.refreshRate:null;
     if(session!=null){final drain=Stopwatch()..start();await session.finish();previousDrainUs=drain.elapsedMicroseconds;if(mounted)setState(()=>display=null);session.dispose();}else{previousDrainUs=0;}
    }
    r.addAll(session?.export??emptyFrameLists);
    r['refreshHz']=[hzBefore,hzAfter];
    if(cancellation!=null)throw RouteCancelled(cancellation.reason,cancellation.committed,r);
    r['round']=null;r['thermalRoute']=null;
    if(r['status']!='PASS_P4'){if(view)throw StateError(r['status'].toString());storeFailure(r);}
    if(requestedStop!=null)throw RouteCancelled(requestedStop!,lastCommitted);
    if(!view){try{final sample=await readDevice();deviceSamples.add(sample);thermalGuard(sample);r['deviceStatus']=sample;}catch(e){storeFailure({...r,'status':'STOP_DEVICE','originalStatus':r['status']},fault:e.toString());}}
    return view?r:acceptedRun(r);
   }
   if(!hasBaseline){final check=await one(true,false,'CHECK');if(!view)runs.add(check);hasBaseline=true;}
   if(view){
    while(requestedStop==null){
     if(mounted)setState(()=>status='Nur anschauen: '+viewVariant);
     await one(false,true,viewVariant);
    }
   }else{
    for(final (i,order) in measurementOrders.indexed){
     for(final variant in order){
      if(mounted)setState(()=>status='Runde ${i+1}/3: $variant (5 s Pause)');
      final spent=previousDrainUs;final pause=Stopwatch()..start();await Future<void>.delayed(Duration(microseconds:5000000-spent>0?5000000-spent:0));pause.stop();
      final run=await one(false,true,variant);run['round']=i+1;run['pauseBeforeUs']=pause.elapsedMicroseconds+spent;runs.add(run);
     }
    }
    final clock=Stopwatch()..start();thermalClock=clock;int count=0;
    while(clock.elapsed<const Duration(minutes:5)){
     if(mounted)setState(()=>status='Dauerlauf Z2: Route ${count+1}');
     try{
      final run=await one(false,true,'Z2');run['thermalWallUs']=clock.elapsedMicroseconds;run['thermalRoute']=++count;runs.add(run);
     }on RouteCancelled catch(e){
      if(isPlannedCutoff(e,requestedStop)){
       runs.add({...emptyFrameLists,...e.observed,'status':'THERMAL_PARTIAL_NOT_EVALUATED','variant':'Z2','correctness':false,'paced':true,'committed':e.committed,'thermalWallUs':clock.elapsedMicroseconds,'thermalRoute':count+1,'timing':{},'valid':false,'evaluated':false});break;
      }
      rethrow;
     }
    }
    thermalClock=null;deviceSamples.add(await readDevice());
   }
   if(mounted)setState(()=>status='Messung fertig, bitte exportieren');
  }catch(e){
   if(!view&&e is! _StoredFailure){runs.add(failedRecord({if(e is RouteCancelled)...e.observed,'status':e is RouteCancelled?'STOP_CANCELLED_${e.reason.name.toUpperCase()}':'STOP_TRANSPORT','committed':lastObservedTick},fault:e.toString()));}
   if(mounted)setState(()=>status=view&&e is RouteCancelled?'Ansicht beendet':'STOP/UNGÜLTIG: ${e is _StoredFailure?e.summary:'Tick $lastObservedTick: ${shortError(e)}'}');
   await port?.close();port=null;hasBaseline=false;
  }
  finally{
   if(!mounted){await port?.close();port=null;}
   try{await keepOn(false);}catch(e){if(mounted)setState(()=>status='WARNUNG: Bildschirmfreigabe fehlgeschlagen: ${shortError(e)}');}
   if(mounted)setState((){busy=false;viewing=false;});
  }
 }
 Future<void> export()async{
  if(busy||runs.isEmpty)return;
  try{final payload=exportPayload(runs,deviceSamples);String? uri;if(_flutterTest&&widget.testExportSink!=null){uri=await widget.testExportSink!(payload);}else if(Platform.isAndroid){uri=await _platform.invokeMethod<String>('save',payload);}else if(Platform.isWindows){final root=await Directory.systemTemp.createTemp('V6-Labor-Export-');final file=File(root.path+'/V6-Labor-Messwerte.json');await file.writeAsBytes(payload,flush:true);uri=file.path;}else{throw UnsupportedError('Export platform');}if(mounted)setState(()=>status=uri==null?'Export abgebrochen':'Export gespeichert: '+uri);}catch(e){if(mounted)setState(()=>status='Exportfehler: $e');}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Glückspfennig - V6 Labor')),body:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  const Text('Zwei-Kugel-Messroute, keine spielbare App. Nominale 60-Hz-Physikzeit ist keine Display-FPS-Messung.'),
  if(Platform.isWindows)const Text('Windows: Fokuswechsel oder Klick in ein anderes Fenster kann den Lauf abbrechen.'),
  const SizedBox(height:12),Text(status,key:const Key('status')),Text('Ticks: $ticks | Tickschuld: $debt',key:const Key('progress')),
  const SizedBox(height:8),Wrap(spacing:8,children:[
   ElevatedButton(key:const Key('start'),onPressed:busy?null:()=>start(),child:const Text('Messung starten')),
   DropdownButton<String>(value:viewVariant,items:[for(final v in ['Z1','Z2'])DropdownMenuItem(value:v,child:Text(v))],onChanged:busy?null:(v){if(v!=null)setState(()=>viewVariant=v);}),
   DropdownButton<int>(key:const Key('viewLag'),value:viewLagUs,items:const [DropdownMenuItem(value:33300,child:Text('Ansicht: Abstand 33 ms')),DropdownMenuItem(value:50000,child:Text('Ansicht: Abstand 50 ms'))],onChanged:busy?null:(v){if(v!=null)setState(()=>viewLagUs=v);}),
   ElevatedButton(key:const Key('view'),onPressed:busy?null:()=>start(view:true),child:const Text('Nur anschauen')),
   ElevatedButton(key:const Key('cancel'),onPressed:busy?()=>setState((){abort=true;requestedStop=StopReason.manual;}):null,child:const Text('Abbrechen')),
   ElevatedButton(key:const Key('export'),onPressed:busy||runs.isEmpty?null:export,child:const Text('JSON exportieren'))]),
  Expanded(child:LayoutBuilder(builder:(context,constraints){
   tableViewport=constraints.biggest;
   return display!=null?RepaintBoundary(child:CustomPaint(painter:LiveTablePainter(displayImage!,display!),size:Size.infinite)):
    ListView(children:[for(final r in runs)Text('${r['status']=='THERMAL_PARTIAL_NOT_EVALUATED'?'Teilroute nicht gewertet':r['valid']==false?'UNGÜLTIG: ${r['status']}':r['correctness']==true?"Prüflauf":r['paced']==true?"60 Hz":"Ohne Takt"} | ${r['variant']??'-'} | ${r['committed']} Ticks | ${r['status']=='THERMAL_PARTIAL_NOT_EVALUATED'?'':r['valid']==false?shortError(r['fault']):'p95 ${(r['timing'] as Map)['p95']} ms'}')]);
  }))

 ])));
}
