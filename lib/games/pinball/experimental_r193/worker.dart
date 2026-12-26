import 'dart:async';
import 'dart:isolate';
import 'live_session.dart';

typedef World = Map<String,Object?>;
abstract interface class SessionPort {
  Future<World> start();
  Future<World> step((bool,bool,bool) buttons,int ticks);
  void close();
}

/// Single in-flight request; UI never executes the simulation on main thread.
class IsolateSessionPort implements SessionPort {
  final received=ReceivePort();
  final errors=ReceivePort();
  Isolate? worker;
  SendPort? send;
  Completer<World>? pending;
  bool closed=false;
  bool dead=false;
  @override
  Future<World> start() async {
    if(pending!=null||closed||worker!=null)throw StateError('already started');
    final p=Completer<World>();pending=p;
    received.listen((Object? msg) {
      if(closed)return;
      if(msg is SendPort){send=msg;return;}
      if(msg is Map) {
        final current=pending;pending=null;
        if(current!=null&&!current.isCompleted)
          current.complete(Map<String,Object?>.from(msg));
      }
    });
    errors.listen((Object? error) {
      dead=true;final current=pending;pending=null;
      if(current!=null&&!current.isCompleted)current.completeError(StateError(error.toString()));
    });
    try {
      worker=await Isolate.spawn(_run,received.sendPort,onError:errors.sendPort);
      if(closed)worker?.kill(priority:Isolate.immediate);
    } catch(e) {
      dead=true;pending=null;if(!p.isCompleted)p.completeError(e);
    }
    return p.future;
  }
  @override
  Future<World> step((bool,bool,bool) buttons,int ticks) {
    if(closed||dead||pending!=null||send==null)
      throw StateError('worker unavailable or busy');
    if(ticks<1||ticks>32)throw ArgumentError('ticks');
    final p=Completer<World>();pending=p;
    send!.send([buttons.$1,buttons.$2,buttons.$3,ticks]);
    return p.future;
  }
  @override
  void close() {
    if(closed)return;closed=true;worker?.kill(priority:Isolate.immediate);
    received.close();errors.close();
    final current=pending;pending=null;
    if(current!=null&&!current.isCompleted)current.completeError(StateError('closed'));
  }
  static void _run(SendPort parent) {
    final inbox=ReceivePort();
    final s=R193LiveSession();
    parent.send(inbox.sendPort);parent.send(s.snapshot(includeGeometry:true));
    inbox.listen((Object? raw) {
      final a=raw as List;
      s.setControls(left:a[0] as bool,right:a[1] as bool,pull:a[2] as bool);
      s.advance(a[3] as int);parent.send(s.snapshot());
    });
  }
}

