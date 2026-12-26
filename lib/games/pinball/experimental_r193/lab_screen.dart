import 'dart:async';
import 'dart:collection';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'worker.dart';

/// Explicitly separate debug lab; no wallet, prefs, migration or release logic.
class R193LabApp extends StatefulWidget {
  final SessionPort Function()? portFactory;
  final bool autoTick;
  const R193LabApp({super.key,this.portFactory,this.autoTick=true});
  @override State<R193LabApp> createState()=>_R193LabAppState();
}
class _R193LabAppState extends State<R193LabApp> {
  late final SessionPort _port=(widget.portFactory??IsolateSessionPort.new)();
  @override
  Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false,
    theme:ThemeData.dark(useMaterial3:true),
    home:R193LabScreen(port:_port,autoTick:widget.autoTick),
  );
}
class R193LabScreen extends StatefulWidget {
  final SessionPort port;
  final bool autoTick;
  const R193LabScreen({super.key,required this.port,required this.autoTick});
  @override
  State<R193LabScreen> createState()=>_R193LabScreenState();
}
class _R193LabScreenState extends State<R193LabScreen> with WidgetsBindingObserver {
  World? frame;
  List? geometry;
  bool busy=true, paused=false;
  String? failure;
  Timer? timer;
  final focus=FocusNode();
  final keys=<LogicalKeyboardKey>{};
  final pointers=<int,int>{};
  final requests=Queue<(bool,bool,bool)>();
  (bool,bool,bool) last=(false,false,false);
  bool _started=false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }
  Future<void> _init() async {
    try {
      final w=await widget.port.start();
      if(!mounted)return;
      setState((){frame=w;geometry=w['geometry'] as List;busy=false;});
      if(widget.autoTick)timer=Timer.periodic(const Duration(milliseconds:16),(_){
        if(!paused&&(!busy)&&(_started||requests.isNotEmpty))unawaited(_step());
      });
    } catch(e) {
      if(mounted)setState(()=>failure=e.toString());
    }
  }
  void _changed() {
    final now=(keys.contains(LogicalKeyboardKey.arrowLeft)||pointers.containsValue(0),
       keys.contains(LogicalKeyboardKey.arrowRight)||pointers.containsValue(1),
       keys.contains(LogicalKeyboardKey.space)||pointers.containsValue(2));
    if(now==last)return;
    last=now;
    if(requests.length>=64) {
      setState(()=>failure='Too many queued controls; lab stopped.');
      timer?.cancel(); return;
    }
    requests.add(now);
    if(now.$3)_started=true;
    setState((){});
  }
  KeyEventResult _key(FocusNode _,KeyEvent e) {
    if(![LogicalKeyboardKey.arrowLeft,LogicalKeyboardKey.arrowRight,
       LogicalKeyboardKey.space].contains(e.logicalKey))return KeyEventResult.ignored;
    if(e is KeyDownEvent)keys.add(e.logicalKey);
    if(e is KeyUpEvent)keys.remove(e.logicalKey);
    _changed();return KeyEventResult.handled;
  }
  void _releaseAll() {
    keys.clear();pointers.clear();_changed();
  }
  void _pauseAndNeutralize() {
    keys.clear();pointers.clear();requests.clear();last=(false,false,false);
    requests.add(last);
    if(mounted)setState(()=>paused=true);
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if(state!=AppLifecycleState.resumed)_pauseAndNeutralize();
  }
  Future<void> _step() async {
    if(busy||frame==null||failure!=null||frame!['terminal']==true||paused)return;
    setState(()=>busy=true);
    try {
      final buttons=requests.isEmpty?last:requests.removeFirst();
      final w=await widget.port.step(buttons,widget.autoTick?16:8);
      if(!mounted)return;
      setState((){frame=w;busy=false;});
      if(w['terminal']==true)timer?.cancel();
    } catch(e) {
      if(mounted)setState((){failure=e.toString();busy=false;});
    }
  }
  @override
  void dispose(){
    WidgetsBinding.instance.removeObserver(this);timer?.cancel();focus.dispose();widget.port.close();super.dispose();
  }
  Widget hold(int side,String label,Key key)=>Listener(
    key:key,
    onPointerDown:(p){pointers[p.pointer]=side;_changed();},
    onPointerUp:(p){pointers.remove(p.pointer);_changed();},
    onPointerCancel:(p){pointers.remove(p.pointer);_changed();},
    child:Container(
      padding:const EdgeInsets.all(14),
      decoration:BoxDecoration(
        borderRadius:BorderRadius.circular(8),
        color:(side==0?last.$1:side==1?last.$2:last.$3)
          ?Colors.teal:Colors.blueGrey.shade800,
      ),child:Text(label,style:const TextStyle(fontSize:16)),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final w=frame;
    return Scaffold(
      appBar:AppBar(title:const Text('Glückspfennig · R193 Physiklabor (Test)')),
      body:Focus(
        autofocus:true,
        focusNode:focus,
        onKeyEvent:_key,
        onFocusChange:(v){if(!v)_releaseAll();},
        child:Column(children:[
          if(failure!=null)Text(failure!),if(w==null)const Text('Physikworker startet…'),
          if(w!=null)...[
            Text('Simulation: '+w['tick'].toString()+' ms · '+(busy?'Solver arbeitet':'bereit')+
              ' · Laborpunkte: '+w['score'].toString(),key:const Key('committed-time')),
            Text('3D-Kugel: '+w['ball'].toString(),key:const Key('ball-world')),
            Text('Plungerkontakt: '+(w['contactTick']?.toString()??'–')+
              ' · '+(w['fault']?.toString()??(w['drained']==true?'Ablauf, Test beendet':'Einzelkugel / kein Geld'))),
            const Text('Zeit läuft in 1-ms-Physikschritten; noch keine Echtzeitfreigabe.'),
            Expanded(child:CustomPaint(
              key:const Key('physical-table'),
              painter:LabPainter(geometry!,w),size:Size.infinite,
            )),
            Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
              hold(0,'← Links',const Key('left-control')),
              hold(2,'Space · Ziehen / Loslassen',const Key('pull-control')),
              hold(1,'Rechts →',const Key('right-control')),
            ]),
            Row(mainAxisAlignment:MainAxisAlignment.center,children:[
              TextButton(onPressed:(){if(paused){setState(()=>paused=false);}else{_pauseAndNeutralize();}},
                child:Text(paused?'Weiter':'Pause')),
              if(!widget.autoTick)TextButton(onPressed:busy?null:_step,
                key:const Key('step-eight'),child:const Text('8 Schritte')),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// Direct top view of actual XYZ geometry. Z colors static surfaces; ball
/// position, rail offset and flipper endpoints are from the committed snapshot.
class LabPainter extends CustomPainter {
  final List geometry;
  final World world;
  LabPainter(this.geometry,this.world);
  @override
  void paint(Canvas canvas,Size size) {
    if(size.width<=0||size.height<=0)return;
    double loX=double.infinity,hiX=-double.infinity,loY=double.infinity,hiY=-double.infinity;
    for(final face in geometry){for(final p in (face as List).skip(1)){
      final a=(p as List).cast<num>();
      loX=m.min(loX,a[0].toDouble());hiX=m.max(hiX,a[0].toDouble());
      loY=m.min(loY,a[1].toDouble());hiY=m.max(hiY,a[1].toDouble());
    }}
    final scale=m.min((size.width-16)/(hiY-loY),(size.height-16)/(hiX-loX));
    final ox=(size.width-(hiY-loY)*scale)/2,oy=(size.height-(hiX-loX)*scale)/2;
    Offset xy(Object? p){final a=(p as List).cast<num>();return Offset(ox+(a[1]-loY)*scale,oy+(a[0]-loX)*scale);}
    final fill=Paint()..style=PaintingStyle.fill;
    final outline=Paint()..style=PaintingStyle.stroke..strokeWidth=.45..color=Colors.blueGrey.shade300;
    void tri(List f,bool dynamic) {
      final z=(((f[1] as List)[2] as num)+((f[2] as List)[2] as num)+((f[3] as List)[2] as num))/3;
      fill.color=dynamic?Colors.orange.shade700:Color.lerp(Colors.blueGrey.shade900,Colors.teal.shade400,((z+100)/200).clamp(0,1).toDouble())!;
      final a=xy(f[1]),b=xy(f[2]),c=xy(f[3]);
      final path=Path()..moveTo(a.dx,a.dy)..lineTo(b.dx,b.dy)..lineTo(c.dx,c.dy)..close();
      canvas.drawPath(path,fill);canvas.drawPath(path,outline);
    }
    final sorted=List.of(geometry)..sort((a,b)=>((a[1] as List)[2] as num).compareTo((b[1] as List)[2] as num));
    for(final f in sorted)tri(f as List,false);
    for(final rail in world['rails'] as List){for(final f in rail as List)tri(f as List,true);}
    for(final h in world['hinges'] as List) {
      final f=h as Map;
      final p=Paint()..strokeWidth=2*(f['radius'] as num)*scale..strokeCap=StrokeCap.round
        ..color=(f['energized']==true)?Colors.yellow:Colors.redAccent;
      canvas.drawLine(xy(f['base']),xy(f['tip']),p);
    }
    canvas.drawCircle(xy(world['plunger']),(world['plungerRadius'] as num)*scale,
      Paint()..color=Colors.orangeAccent);
    canvas.drawCircle(xy(world['ball']),(world['radius'] as num)*scale,
      Paint()..color=Colors.white);
    canvas.drawCircle(xy(world['ball']),(world['radius'] as num)*scale,
      Paint()..color=Colors.black..style=PaintingStyle.stroke..strokeWidth=1);
  }
  @override bool shouldRepaint(LabPainter oldDelegate)=>!identical(world,oldDelegate.world);
}

