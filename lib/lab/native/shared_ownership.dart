import 'shared_r193_pair.dart';
import 'spatial.dart';
import 'player_pull_r47.dart';

/// Bounded ownership/qualification observer. It can only consume successful
/// ticks from its one bound shared world, and never writes a Ball or actuator.
/// Return actuator and re-serve are deliberately NOT implemented.
class SharedOwnership {
 final SharedR193Pair world;
 final V seat;
 final PlayerPlunger plunger;
 final int? windowUs;
 String? _seatOwner;
 final String initialOwner;
 int _lastTick=0,_seatStreak=0;
 int? _releaseTick;
 bool _failed=false;
 final _launchUs=<String,int>{};
 final _seenDrains=<String,BodyDrain>{};
 final _routeQueued=<String>{},_saveEligible=<String>{};
 SharedOwnership(this.world,this.seat,this.plunger,this.initialOwner,{this.windowUs}){
   if(world.tick!=0||world.failed||!world.bodies.any((x)=>x.id==initialOwner)||!identical(world.plungers.single,plunger)||!seat.finite||windowUs!=null&&windowUs!<0)throw ArgumentError('invalid ownership origin');
   _seatOwner=initialOwner;
 }
 int get seatStreak=>_seatStreak;
 String? get seatOwner=>_seatOwner;
 Map<String,int> get launchUs=>Map.unmodifiable(_launchUs);
 Set<String> get saveEligible=>Set.unmodifiable(_saveEligible);
 Set<String> get routeQueued=>Set.unmodifiable(_routeQueued);
 bool get failed=>_failed||world.failed;
 bool get seatQualified=>!failed&&_seatStreak>=250&&_seatOwner!=null;

 void accept(){
   if(failed||world.tick!=_lastTick+1)throw StateError('uncommitted, duplicate or skipped frame');
   final id=_seatOwner;
   if(id!=null&&_releaseTick==null){
     final b=world.bodies.singleWhere((b)=>b.id==id).ball;
     final sensors=world.lastEvents.expand((e)=>e.sensors.entries).where((s)=>s.key.$1==id&&s.key.$2.isEmpty).map((s)=>s.value).toSet();
     final current=(b.p-seat).length<.02&&b.v.length<10&&plunger.q==0&&plunger.speed==0&&
       sensors.contains('mesh:aperture:lane:rear')&&sensors.contains('mesh:shooter:seat-lip:-1.0')&&sensors.contains('mesh:shooter:seat-lip:1.0');
     _seatStreak=current?_seatStreak+1:0;
   }
   if(id!=null&&_releaseTick!=null){
     final hits=world.lastEvents.where((e)=>e.entering.any((k)=>k.$1==id&&k.$2.isEmpty&&e.sensors[k]=='plunger:0')).toList();
     if(hits.isNotEmpty){
       if(world.drains.containsKey(id)||world.tick<=_releaseTick!||_launchUs.containsKey(id))throw StateError('invalid initial launch contact');
       _launchUs[id]=(hits.first.time*1000000).round();_seatOwner=null;_seatStreak=0;
     }
   }
   for(final d in world.drains.values){
     if(_seenDrains.containsKey(d.id)) {
       if(!identical(_seenDrains[d.id],d))throw StateError('changed drain witness');
       continue;
     }
     if(d.tick!=world.tick||!world.bodies.any((x)=>x.id==d.id))throw StateError('not current drain');
     _seenDrains[d.id]=d;_routeQueued.add(d.id);
     final start=_launchUs[d.id],elapsed=(d.time*1000000).round()-(start??0);
     if(start!=null&&windowUs!=null&&elapsed>=0&&elapsed<=windowUs!)_saveEligible.add(d.id);
   }
   _lastTick=world.tick;
 }
 void authorizeInitialRelease(String id){
   if(id!=initialOwner||id!=_seatOwner||!seatQualified||_releaseTick!=null||world.tick!=_lastTick)throw StateError('unqualified initial release');
   _releaseTick=_lastTick;
 }
 String returnBlocker(String id){
   if(failed)return 'world-fault';
   if(!_routeQueued.contains(id))return 'no-committed-drain';
   if(_seatOwner!=null)return 'shooter-reserved';
   return 'no-physical-return-controller';
 }
 void latchFault(){if(!world.failed)throw StateError('world not failed');_failed=true;}
 Map<String,Object?> snapshot()=>{'lastTick':_lastTick,'seatOwner':_seatOwner,'seatStreak':_seatStreak,'seatQualified':seatQualified,'releaseTick':_releaseTick,'launchUs':Map<String,int>.of(_launchUs),'drains':[for(final d in _seenDrains.values)d.json()],'routeQueued':_routeQueued.toList(),'saveEligible':_saveEligible.toList(),'fault':failed};
}
