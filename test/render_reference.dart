import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:labor/anzeige/table.dart';
void main(){
 testWidgets('A4 reference archived Windows T3 positions through production painter',(tester)async{
  final raw=File('../reference-three-ticks.json');
  if(!raw.existsSync())return;
  final states=jsonDecode(raw.readAsStringSync()) as Map;
  final cache=TableRasterCache(TableGeometry(File('assets/reference_geometry.json').readAsStringSync()));
  final out=Directory('../B2-reference-painter')..createSync();
  await tester.runAsync(()async{
   final table=await cache.prepare(const Size(600,755),1,true);
   for(final e in states.entries){
    final rec=ui.PictureRecorder();
    TablePainter(table,Float64List.fromList(List<double>.from(e.value)),false,int.parse(e.key)).paint(Canvas(rec),const Size(600,755));
    final pic=rec.endRecording();final img=await pic.toImage(600,755);final bytes=await img.toByteData(format:ui.ImageByteFormat.png);
    File('${out.path}/tick-${e.key}.png').writeAsBytesSync(bytes!.buffer.asUint8List());img.dispose();pic.dispose();
   }
  });
  cache.dispose();
 });
}
