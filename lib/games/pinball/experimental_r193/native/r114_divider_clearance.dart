import 'dart:convert';
import 'dart:io';
import 'spatial.dart';
import 'upper_join_r53.dart';
import 'joined_three_input_r56.dart';
import 'direct_return_r73e.dart';
import 'kickback_r75_integration.dart';
import 'drop_deck.dart';
import 'r108_windows_left.dart' show cutRollover,rightWallPocket,rightReturnSpill;

void main() {
  final l=JoinedUpper(entryX:15);
  final old=joinedThree(l,release:2000,first:4567,second:100000,thirdSide:1,third:9500);
  final layout=DirectReturn(l,wide:190,bank:0,throat:30);
  final k=R75KickbackLayout();
  final targets=[DeckTarget(l,'drop-A',14,80,towardY:true),DeckTarget(l,'drop-B',42,84,towardY:false,halfWidth:8)];
  final deck=cutRollover(l,cutDeck(l,old.scene.surfaces,targets),-100,91);
  final geometry=rightWallPocket(l,rightReturnSpill(l,k.faces(layout.aperture.cut(deck))),19);
  final faces=geometry.where((f)=>f.partId=='lower:right-divider').toList();
  if(faces.length!=2 || faces.any((f)=>[f.a,f.b,f.c].any((p)=>p.y!=85))) throw StateError('wrong faces');
  Map<String,Object> nearest(V p,int tick) {
    final pairs=faces.map((f)=>(f,f.closest(p))).toList()
      ..sort((a,b)=>(a.$2-p).length.compareTo((b.$2-p).length));
    final (f,q)=pairs.first;
    return {'tick':tick,'center':p.list,'nearest':q.list,'face':f.id,'clearance_mm':(q-p).length-10};
  }
  List<dynamic> read(String r)=>jsonDecode(File('$r-dense-contacts.json').readAsStringSync()) as List<dynamic>;
  Map<String,Object> closest(List<dynamic> rows) {
    final r=rows.map((r)=>nearest(V.read(r['p']),r['tick'] as int)).toList()
      ..sort((a,b)=>(a['clearance_mm'] as double).compareTo(b['clearance_mm'] as double));
    return r.first;
  }
  final r112=read('R112'), r113=read('R113');
  if(r112.length!=26||r113.length!=303)throw StateError('input rows');
  final hits=r112.expand((r)=>r['contacts'] as List<dynamic>).where((c)=>c[0]=='mesh:lower:right-divider').toList();
  final controls=r113.expand((r)=>r['contacts'] as List<dynamic>).where((c)=>c[0]=='mesh:lower:right-divider').length;
  if(hits.length!=1||controls!=0)throw StateError('unexpected hits');
  final c=hits.single as List<dynamic>;
  final impact=nearest(V.read(c.sublist(4,7)),c[1] as int);
  final miss=closest(r113);
  if((impact['clearance_mm'] as double).abs()>.01 || (miss['clearance_mm'] as double)<=0)throw StateError('unexpected geometry');
  print(JsonEncoder.withIndent('  ').convert({
    'faces':faces.map((f)=>{'id':f.id,'triangle_mm':[f.a.list,f.b.list,f.c.list]}).toList(),
    'radius_mm':10,'R112_reported_impact':impact,'R112_minimum_sample':closest(r112),'R113_minimum_sample':miss,
    'R113_contact_events_in_measured_window':controls,
    'scope':'Native recorded events and 1 ms frame samples; no solver step, slope or geometry change.'
  }));
}
