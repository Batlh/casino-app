import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class TableGeometry {
  final List<List<double>> below=[],floor=[],walls=[],bumper=[];
  TableGeometry(String json) {
    final raw=jsonDecode(json) as Map;
    final labels=raw['labels'] as List, values=raw['values'] as List;
    int offset=0;
    for(final item in labels){
      final label=item as String;
      if(label.startsWith('scene:')){offset++;continue;}
      if(!label.startsWith('face:'))break;
      final f=List<double>.generate(17,(j)=>(values[offset+j] as num).toDouble());
      offset+=17;
      if(label.startsWith('face:1:pop-ring-')){bumper.add(f);}
      else if(math.max(math.max(f[2],f[5]),f[8])< -55){below.add(f);}
      else if(label.startsWith('face:0:')){(f[11].abs()>.5?floor:walls).add(f);}
    }
  }
  static Offset xy(double x,double y)=>Offset(y+195,x+195);
  int rasterBuilds=0;
  ui.Picture picture(bool dark){
    rasterBuilds++;
    final r=ui.PictureRecorder(),c=Canvas(r);
    c.drawRect(const Rect.fromLTWH(0,0,600,755),Paint()..color=(dark?const Color(0xff171b22):const Color(0xffe6edf2)));
    Path path(List<double> f)=>Path()..moveTo(f[1]+195,f[0]+195)..lineTo(f[4]+195,f[3]+195)..lineTo(f[7]+195,f[6]+195)..close();
    Path mesh(List<List<double>> fs){final p=Path();for(final f in fs)p.addPath(path(f),Offset.zero);return p;}
    c.drawPath(mesh(below),Paint()..color=const Color(0xff222630)..isAntiAlias=false);
    c.drawPath(mesh(floor),Paint()..color=(dark?const Color(0xff37546a):const Color(0xffa4bacd))..isAntiAlias=false);
    for(final f in walls)c.drawPath(path(f),Paint()..color=(dark?const Color(0xff88a2b3):const Color(0xff33485a))..style=PaintingStyle.stroke..strokeWidth=1.6);
    if(bumper.isNotEmpty){
      final xs=[for(final f in bumper)for(final i in [0,3,6])f[i]],ys=[for(final f in bumper)for(final i in [1,4,7])f[i]];
      final bounds=Rect.fromLTRB(ys.reduce(math.min)+195,xs.reduce(math.min)+195,ys.reduce(math.max)+195,xs.reduce(math.max)+195);
      c.drawOval(bounds,Paint()..color=const Color(0xffb64256));c.drawOval(bounds,Paint()..color=const Color(0xffdfb5c0)..strokeWidth=1.5..style=PaintingStyle.stroke);
    }
    return r.endRecording();
  }
}
/// Cache the actual pixels, not a recording of drawing operations. Prepared
/// before the worker clock starts; a frame never calls geometry.picture().
class TableRasterCache {
  final TableGeometry geometry;
  final _images=<String,ui.Image>{};
  bool _disposed=false;
  TableRasterCache(this.geometry);
  Future<ui.Image> prepare(Size viewport,double dpr,bool dark) async {
    if(_disposed)throw StateError('table cache disposed');
    final scale=math.min(viewport.width/600,viewport.height/755)*dpr;
    if(!scale.isFinite||scale<=0)throw StateError('invalid table viewport');
    final w=math.max(1,(600*scale).round()),h=math.max(1,(755*scale).round());
    final key='$w/$h/$dark';
    final cached=_images[key];if(cached!=null)return cached;
    final geometryPicture=geometry.picture(dark);
    final recorder=ui.PictureRecorder(),canvas=Canvas(recorder);
    canvas.scale(w/600,h/755);canvas.drawPicture(geometryPicture);
    final picture=recorder.endRecording();
    try { final image=await picture.toImage(w,h);if(_disposed){image.dispose();throw StateError('table cache disposed');}_images[key]=image;return image; }
    finally { picture.dispose();geometryPicture.dispose(); }
  }
  void dispose(){_disposed=true;for(final x in _images.values){x.dispose();}_images.clear();}
}
class TablePainter extends CustomPainter {
  final ui.Image table;
  final Float64List? state;
  final bool fancy;
  final int frame;
  TablePainter(this.table,this.state,this.fancy,this.frame);
  @override void paint(Canvas canvas,Size size){
    final scale=math.min(size.width/600,size.height/755);
    canvas.save();canvas.translate((size.width-600*scale)/2,(size.height-755*scale)/2);canvas.scale(scale);
    canvas.clipRect(const Rect.fromLTWH(0,0,600,755));canvas.drawImageRect(table,Rect.fromLTWH(0,0,table.width.toDouble(),table.height.toDouble()),const Rect.fromLTWH(0,0,600,755),Paint());
    final s=state;
    if(fancy){
      for(int i=0;i<24;i++){
        final p=Offset(110+(i%6)*34,80+(i~/6)*45);
        final lit=(frame~/12+i)%3!=0;
        canvas.drawCircle(p,6,Paint()..color=lit?const Color(0xffffb74d):const Color(0xff344052));
      }
      for(int i=0;i<60;i++){
        final p=Offset(110+(i%10)*20,365+(i~/10)*25);
        canvas.drawCircle(p,2,Paint()..color=((frame+i)%6==0?const Color(0xfffcf6ad):const Color(0xff637c96)));
      }
    }
    if(s!=null){
      void lever(double y,int index,int d){
        final a=TableGeometry.xy(340,y),b=TableGeometry.xy(340+55*math.cos(d*s[index]),y+55*math.sin(d*s[index]));
        canvas.drawLine(a,b,Paint()..color=const Color(0xffeb836e)..strokeWidth=14..strokeCap=StrokeCap.round);
      }
      lever(-75,29,1);lever(75,31,-1);
      void ball(int i,Color color){
        final p=TableGeometry.xy(s[i],s[i+1]);
        if(s[i+2]< -55){
          for(int k=0;k<8;k++)canvas.drawArc(Rect.fromCircle(center:p,radius:10),k*math.pi/4,math.pi/8,false,Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=2);
        }else{
          if(fancy)canvas.drawCircle(p+const Offset(3,5),10,Paint()..color=const Color(0x66000000)..maskFilter=const MaskFilter.blur(BlurStyle.normal,3));
          final paint=Paint()..color=color;
          if(fancy)paint.shader=ui.Gradient.radial(p-const Offset(3,3),13,[Colors.white,color,const Color(0xff555a65)],[0,.52,1]);
          canvas.drawCircle(p,10,paint);
        }
      }
      ball(23,const Color(0xffeeeeee));ball(26,const Color(0xffffcf49));
    }
    if(fancy){
      final t=TextPainter(text:TextSpan(text:'${frame % 100000}',style:const TextStyle(color:Colors.white,fontSize:18,backgroundColor:Color(0xff283344))),textDirection:TextDirection.ltr)..layout();
      t.paint(canvas,const Offset(12,12));
    }
    canvas.restore();
  }
  @override bool shouldRepaint(TablePainter old)=>true;
}
