/// R209c6 isolated, read-only shooter ownership observer. No Ball, actuator,
/// world or mutable frame references; only immutable value snapshots. B is
/// the fixture's distinct queued-return body; multi-drain and BallSave absent.
enum ShooterState { awaitingSeat, inSeat, inLane, outside, drained, fault }
class HeadContact {
 final int tick,micros;
 const HeadContact(this.tick,this.micros);
 Map<String,int> json()=>{'tick':tick,'micros':micros};
}
class ShooterFrame {
 final int tick;
 final double time,seatError,ballSpeed,headQ,headSpeed,u,gateAngle,gateRest,gateSpeed;
 final Set<String> sensors;
 final Map<String,int> drains;
 final List<HeadContact> headContacts;
 final bool worldFailed,releaseCommand;
 ShooterFrame({required this.tick,required this.time,required this.seatError,required this.ballSpeed,
 required this.headQ,required this.headSpeed,required this.u,required this.gateAngle,required this.gateRest,required this.gateSpeed,
 required Iterable<String> sensors,required Iterable<HeadContact> headContacts,Map<String,int> drains=const {},
 this.worldFailed=false,this.releaseCommand=false}):sensors=Set.unmodifiable(sensors),headContacts=List.unmodifiable(headContacts),drains=Map.unmodifiable(drains);
}
class P3OwnershipObserver {
 final String shooterId,returnId;
 P3OwnershipObserver({this.shooterId='A-shooter',this.returnId='B-route',int startTick=0,double startTime=0,Map<String,int> knownDrains=const {}}){
  if(shooterId.isEmpty||returnId.isEmpty||shooterId==returnId)throw ArgumentError('stable distinct IDs');
  if(startTick<0||!startTime.isFinite||startTime<0||(startTick==0&&startTime!=0)||knownDrains.keys.any((x)=>x!=shooterId&&x!=returnId))throw ArgumentError('invalid observer origin');
  if(startTick>0&&!knownDrains.containsKey(shooterId))throw StateError('new return observer lacks known drain');
  _tick=startTick;_time=startTime;_knownDrains.addAll(knownDrains);
 }
 ShooterState _state=ShooterState.awaitingSeat;
 int _tick=0,_seatStreak=0;
 double _time=0;
 final _seenLips=<String,int>{},_seatTicks=<int>[],_releases=<Map<String,Object>>[];
 final _knownDrains=<String,int>{};
 HeadContact? _first,_provisional,_finalStart;
 int? _exitTick;
 String? _fault;
 ShooterState get state=>_state;
 int get lastTick=>_tick;
 bool get failed=>_fault!=null;
 int get seatStreak=>_seatStreak;
 bool get seatQualified=>_seatStreak>=250&&_seenLips.length==2;
 Map<String,int> get lipWitnesses=>Map.unmodifiable(_seenLips);
 List<int> get seatTicks=>List.unmodifiable(_seatTicks);
 List<Map<String,Object>> get releases=>List.unmodifiable(_releases.map(Map<String,Object>.unmodifiable));
 HeadContact? get firstContact=>_first;
 HeadContact? get provisionalStart=>_provisional;
 HeadContact? get finalStart=>_finalStart;
 int? get exitTick=>_exitTick;
 String returnBlocker(String id){
  if(failed)return 'world-fault';
  if(id!=returnId)return 'unknown-return-id';
  return _state==ShooterState.outside||_state==ShooterState.drained?'no-physical-return-controller':'shooter-reserved';
 }
 Never _stop(String reason){_fault??=reason;_state=ShooterState.fault;throw StateError(reason);}
 void consume(ShooterFrame f){
  if(failed)_stop('observer already failed');
  if(f.worldFailed)_stop('world fault');
  if(f.tick!=_tick+1)_stop('duplicate or skipped tick');
  if(![f.time,f.seatError,f.ballSpeed,f.headQ,f.headSpeed,f.u,f.gateAngle,f.gateRest,f.gateSpeed].every((v)=>v.isFinite)||f.time<_time||f.seatError<0||f.ballSpeed<0)_stop('invalid committed values');
  if(f.drains.keys.any((id)=>id!=shooterId&&id!=returnId))_stop('unknown drain identity');
  if(f.releaseCommand)_releases.add({'tick':f.tick,'qualifiedBefore':seatQualified,'stateBefore':_state.name});
  int priorMicros=(_time*1e6).round();
  for(final h in f.headContacts){
   if(h.tick!=f.tick||h.micros<priorMicros||h.micros>(f.time*1e6).round())_stop('invalid head event time');
   priorMicros=h.micros;
   if(_state==ShooterState.outside||_state==ShooterState.drained)_stop('head contact after committed exit');
   _first??=h;_provisional=h;_state=ShooterState.inLane;
  }
  for(final id in f.drains.keys){
   final before=_knownDrains[id]??0,after=f.drains[id]!;
   if(after==before)continue;
   if(after!=before+1)_stop('drain count discontinuity');
   if(id==shooterId){
    if(_state!=ShooterState.outside)_stop('shooter drain before actual committed exit');
    _state=ShooterState.drained;
   }
   _knownDrains[id]=after;
  }
  final minus=f.sensors.contains('mesh:shooter:seat-lip:-1.0'),plus=f.sensors.contains('mesh:shooter:seat-lip:1.0');
  if(_state!=ShooterState.outside&&_state!=ShooterState.drained&&f.seatError<.02&&f.ballSpeed<10&&f.headQ==0&&f.headSpeed==0&&f.sensors.contains('mesh:aperture:lane:rear')&&(minus||plus)){
   _seatStreak++;
   if(minus)_seenLips.putIfAbsent('mesh:shooter:seat-lip:-1.0',()=>f.tick);
   if(plus)_seenLips.putIfAbsent('mesh:shooter:seat-lip:1.0',()=>f.tick);
  }else{_seatStreak=0;_seenLips.clear();}
  if(seatQualified&&_state!=ShooterState.inSeat){
   _state=ShooterState.inSeat;_seatTicks.add(f.tick);_provisional=null;
  }
  if(_state==ShooterState.inLane&&f.u>=62&&f.gateAngle==f.gateRest&&f.gateSpeed==0){
   if(_provisional==null)_stop('exit lacks physical head contact');
   _finalStart=_provisional;_exitTick=f.tick;_state=ShooterState.outside;
  }
  _tick=f.tick;_time=f.time;
 }
}
