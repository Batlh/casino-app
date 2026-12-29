import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labor/anzeige/table.dart';
import 'package:labor/anzeige/display.dart';
void main(){
 testWidgets('B3 raster cache: static geometry once per pixel size/theme, zero re-recording during frames',(tester)async{
  final g=TableGeometry(File('assets/reference_geometry.json').readAsStringSync());final cache=TableRasterCache(g);
  await tester.runAsync(()async{
   final image=await cache.prepare(const Size(300,377.5),2,true);
   expect(image.width,600);expect(image.height,755);expect(g.rasterBuilds,1);
   expect(identical(image,await cache.prepare(const Size(300,377.5),2,true)),true);
   for(int i=0;i<60;i++){
    final recorder=ui.PictureRecorder();TablePainter(image,null,i%2==0,i).paint(Canvas(recorder),const Size(300,377.5));recorder.endRecording().dispose();
   }
   expect(g.rasterBuilds,1);
   await cache.prepare(const Size(300,377.5),2,false);expect(g.rasterBuilds,2);
   await cache.prepare(const Size(300,377.5),1,true);expect(g.rasterBuilds,3);
  });
  cache.dispose();
 });
 test('R6 preview 50 ms only; official 33.3 ms immutable',(){
  expect(()=>DisplaySession(fancy:false,record:true,lagUs:50000),throwsArgumentError);
  final s=DisplaySession(fancy:false,record:false,lagUs:50000);s.sampleSyntheticFrame(100000,1);
  expect(s.frames.shownUs,isEmpty);expect(s.lagUs,50000);s.dispose();
  final official=DisplaySession(fancy:false,record:true);official.sampleSyntheticFrame(100000,1);
  expect(official.frames.shownSimUs.single,66700);official.dispose();
 });
}
