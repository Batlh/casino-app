import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labor/asset_hashes.dart';
import 'package:labor/main_pinball_v6_labor.dart' as app;
import 'package:labor/worker.dart';
import 'package:labor/anzeige/table.dart';
import 'package:labor/anzeige/display.dart';

void main(){
 testWidgets('A2-A4 A7 real Windows worker and actual exportPayload, synthetic display clock', (tester)async {
  if(!Platform.isWindows)return;
  final inputs=<String,String>{};
  for(final e in assetHashes.entries){
   final bytes=File('assets/${e.key}').readAsBytesSync();
   expect(sha256.convert(bytes).toString(),e.value);inputs[e.key]=utf8.decode(bytes);
  }
  final proof=Directory('aus/visual-proof')..createSync(recursive:true);
  final geometry=TableGeometry(inputs['reference_geometry.json']!),cache=TableRasterCache(geometry);
  final p=V6Port(); final records=<Map<String,Object?>>[];
  try{
   await tester.runAsync(()async{
    final table=await cache.prepare(const Size(600,755),1,true);
    await p.start();
    for(final v in ['CHECK','Z0','Z1','Z2']){
     final visual=v=='Z1'||v=='Z2';
     final session=visual?DisplaySession(fancy:v=='Z2',record:true):null;
     var nextFrame=0;
     final snapshots=<int,ui.Picture>{};
     final r=await executeRoute(p,assets:inputs,windows:true,correctness:v=='CHECK',paced:v!='CHECK',variant:v,
       onState:(tick,ready,state){
        if(!visual)return;
        // Real worker state and readiness; only the display sampling clock is synthetic.
        while(nextFrame<ready){
          final id=nextFrame~/16667;
          session!.sampleSyntheticFrame(nextFrame,id);
          final pos=session.position;
          // Explicit test-only FrameTiming fixture, independent clock epoch.
          // These are NOT Windows or Samsung timing measurements.
          final t=5000000+nextFrame;
          session.sampleSyntheticTimings([ui.FrameTiming(vsyncStart:t,buildStart:t+100,buildFinish:t+1100,rasterStart:t+1200,rasterFinish:t+2200,rasterFinishWallTime:t+2200,frameNumber:id)]);
          final recorder=ui.PictureRecorder();
          TablePainter(table,pos,v=='Z2',nextFrame~/16667).paint(Canvas(recorder),const Size(600,755));
          recorder.endRecording().dispose();
          nextFrame+=16667;
        }
        session!.frames.add(tick,ready,state);
        if(v=='Z1'&&[3000,5250,10900].contains(tick)){
          final recorder=ui.PictureRecorder();
          TablePainter(table,state,false,tick).paint(Canvas(recorder),const Size(600,755));
          snapshots[tick]=recorder.endRecording();
        }
       });
     expect(r['status'],'PASS_P4');expect(r['committed'],17287);expect(r['deviceEquivalent'],true);expect(r['stateValueCount'],898924);
     if(v=='CHECK')expect(r['digests'],jsonDecode(inputs['reference_digests.json']!));
     r.addAll(session?.export??app.emptyFrameLists);
     r['refreshHz']=[60.0,60.0];
     session?.dispose();
     records.add(app.acceptedRun(r));
     for(final e in snapshots.entries){
      final image=await e.value.toImage(600,755);final bytes=await image.toByteData(format:ui.ImageByteFormat.png);
      File('${proof.path}/tick-${e.key}.png').writeAsBytesSync(bytes!.buffer.asUint8List());image.dispose();e.value.dispose();
     }
     if(v=='Z1')expect(snapshots.keys.toSet(),{3000,5250,10900});
     expect(geometry.rasterBuilds,1);
     print('$v PASS: ${r['committed']} ticks ${r['stateValueCount']} state values');
    }
    File('${proof.path}/A3-test-meta.json').writeAsStringSync(jsonEncode({'worker':'actual Windows worker, exact protected route','display':'synthetic 60Hz clock with production painter and explicit test-only FrameTiming fixtures','notDeviceTiming':true,'rawExport':'unmodified actual app exportPayload'}));
    final raw=app.exportPayload(records,[]);
    File('${proof.path}/A3-app-export-raw.json').writeAsBytesSync(raw,flush:true);
    print('A3 APP EXPORT SHA ${sha256.convert(raw)}');
   });
  }finally{await tester.runAsync(p.close);cache.dispose();}
 },timeout:const Timeout(Duration(minutes:6)));
}
