import 'rule_events.dart';

typedef Owner = (String,int,int);
enum TurnState { initial, playing, pending, ended, ready, reservedRetry, reservedFresh, fault }
class MultiEpochPolicy {
  MultiEpochPolicy(this.windowUs);
  final int? windowUs;
  Owner owner = ('P1',1,1);
  TurnState state = TurnState.initial;
  int? startUs, permitTick;
  int claims=0, retries=0, advances=0, freshLaunches=0, drainCount=0;
  bool spent=false;
  final _seen=<(String,int,int,int)>{};
  Never _reject(String why)=>throw StateError(why);
  void _require(bool ok,String why){if(!ok)_reject(why);}
  void _event(PhysicsEvent e, List<PhysicsEvent> frame, int tick, String id){
    _require(e.id==id && e.tick==tick && frame.any((x)=>identical(x,e)) && frame.where((x)=>x.id==id).length==1,'not unique committed current event');
    _require(!_seen.contains((e.id,e.tick,e.ordinal,e.micros)),'duplicate event');
  }
  void _remember(PhysicsEvent e)=>_seen.add((e.id,e.tick,e.ordinal,e.micros));
  void initialContact(Owner token, PhysicsEvent e,List<PhysicsEvent> frame,int tick,{required bool qualified}){
    _require(token==owner && state==TurnState.initial && qualified,'invalid initial contact');
    _event(e,frame,tick,'plunger:0'); _remember(e); startUs=e.micros;state=TurnState.playing;
  }
  void drain(Owner token,PhysicsEvent e,List<PhysicsEvent> frame,List<PhysicsEvent> history,int tick){
    _require(token==owner && state==TurnState.playing && startUs!=null,'invalid drain owner/state');
    _event(e,frame,tick,'drain');_require(history.length==drainCount+1 && identical(history.last,e) && e.micros>=startUs!,'non-current drain');
    _remember(e);drainCount++;final elapsed=e.micros-startUs!;
    if(!spent&&windowUs!=null&&elapsed<=windowUs!){claims++;state=TurnState.pending;}else{state=TurnState.ended;}
  }
  void advance(Owner token,Owner next,{required bool currentSeat}){
    _require(token==owner && state==TurnState.ended && currentSeat && next.$3==owner.$3+1 && next.$1.isNotEmpty && next.$2>0&&(next.$1!=owner.$1||next.$2!=owner.$2),'invalid advance');
    owner=next;advances++;spent=false;startUs=null;state=TurnState.ready;
  }
  void reserve(Owner token,int tick,{required bool currentSeat,required bool capacity,required bool explicitCommand,required void Function() permit,required void Function() launch}){
    _require(token==owner && (state==TurnState.pending||state==TurnState.ready) && currentSeat && capacity && explicitCommand,'invalid reserve');
    final retry=state==TurnState.pending;
    try{permit();launch();}catch(_){state=TurnState.fault;rethrow;}
    permitTick=tick;state=retry?TurnState.reservedRetry:TurnState.reservedFresh;
  }
  void contact(Owner token,PhysicsEvent e,List<PhysicsEvent> frame,int tick,{required void Function() arm}){
    _require(token==owner && (state==TurnState.reservedRetry||state==TurnState.reservedFresh) && permitTick!=null && tick>permitTick! && !frame.any((x)=>x.id=='drain'),'invalid contact');
    _event(e,frame,tick,'plunger:0');final retry=state==TurnState.reservedRetry;
    try{arm();}catch(_){state=TurnState.fault;rethrow;}
    _remember(e);permitTick=null;if(retry){spent=true;retries++;}else{startUs=e.micros;freshLaunches++;}state=TurnState.playing;
  }
  Map<String,Object?> snapshot()=>{'owner':owner.toString(),'state':state.name,'claims':claims,'retries':retries,'advances':advances,'freshLaunches':freshLaunches,'drains':drainCount,'startUs':startUs,'permitTick':permitTick,'spent':spent};
}
