import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart';
import 'frames.dart';
import 'table.dart';

class DisplaySession extends ChangeNotifier {
  final RouteFrames frames=RouteFrames();
  final bool fancy,record;
  final int lagUs;
  final buildUs=<int>[],rasterUs=<int>[],vsyncUs=<int>[];
  Ticker? _ticker;
  final shownFrameNumbers=<int>[],timingFrameNumbers=<int>[];
  final _shownIds=<int>{};
  bool _active=false;
  int count=0;
  Float64List? get position=>frames.displayed;
  DisplaySession({required this.fancy,required this.record,this.lagUs=33300}){if(record&&lagUs!=33300)throw ArgumentError('Official measurement lag is fixed');}
  void start(Stopwatch clock,TickerProvider vsync){
    _active=true;
    if(record)SchedulerBinding.instance.addTimingsCallback(_timings);
    _ticker=vsync.createTicker((_) {
      if(!_active)return;
      _frame(clock.elapsedMicroseconds,ui.PlatformDispatcher.instance.frameData.frameNumber);
    })..start();
  }
  void _frame(int now,int id){
    if(record){shownFrameNumbers.add(id);_shownIds.add(id);}
    frames.frame(now,lagUs:lagUs,record:record);
    count++;notifyListeners();
  }
  @visibleForTesting
  void sampleSyntheticFrame(int now,int id)=>_frame(now,id);
  @visibleForTesting
  void sampleSyntheticTimings(List<ui.FrameTiming> rows)=>_timings(rows);
  void _timings(List<ui.FrameTiming> rows) {
    for(final r in rows) {
      final v=r.timestampInMicroseconds(ui.FramePhase.vsyncStart);
      if(_shownIds.contains(r.frameNumber)&&!timingFrameNumbers.contains(r.frameNumber)){
        timingFrameNumbers.add(r.frameNumber);
        buildUs.add(r.buildDuration.inMicroseconds);rasterUs.add(r.rasterDuration.inMicroseconds);vsyncUs.add(v);
      }
    }
  }
  void stopTicker(){_active=false;_ticker?.dispose();_ticker=null;}
  Future<void> finish()async{
    stopTicker();
    if(record){
      await Future<void>.delayed(const Duration(milliseconds:1500));
      SchedulerBinding.instance.removeTimingsCallback(_timings);
    }
  }
  Map<String,Object?> get export=>{'shownUs':frames.shownUs,'shownSimUs':frames.shownSimUs,'held':frames.held,'buildUs':buildUs,'rasterUs':rasterUs,'vsyncUs':vsyncUs,'shownFrameNumbers':shownFrameNumbers,'timingFrameNumbers':timingFrameNumbers};
}
class LiveTablePainter extends CustomPainter {
  final ui.Image table;
  final DisplaySession session;
  LiveTablePainter(this.table,this.session):super(repaint:session);
  @override void paint(Canvas canvas,Size size)=>TablePainter(table,session.position,session.fancy,session.count).paint(canvas,size);
  @override bool shouldRepaint(LiveTablePainter old)=>old.table!=table||old.session!=session;
}
