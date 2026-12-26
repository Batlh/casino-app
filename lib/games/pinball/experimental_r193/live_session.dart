/// Headless, single-ball input bridge for the exact archived R193 geometry.
/// All contacts, ball and actuator positions are produced by the R81 solver.
/// No prerecorded trajectories or old Forge2D types. No automatic re-serve.
library;
import 'dart:math' as m;
import 'native/compact_actual_r73c.dart' show CompactCycleControlR73;
import 'native/direct_return_r73e.dart';
import 'native/drop_deck.dart';
import 'native/drop_target_bank.dart' show DropPhase;
import 'native/hinge.dart';
import 'native/kickback_r75_integration.dart';
import 'native/mechanic_control.dart';
import 'native/mounted_gate.dart';
import 'native/ordered_shots_r37.dart';
import 'native/outlane_kickback.dart';
import 'native/player_pull_r47.dart';
import 'native/plunger.dart';
import 'native/r193_off_candidate.dart'
    show cutRollover, freezeParkedTarget, rightReturnSpill, rightWallPocket;
import 'native/rollover_r81.dart';
import 'native/spatial.dart';
import 'native/timeline_cycle_r81.dart';
import 'native/upper_join_r53.dart';

/// The R193 JoinedInput's pop pulse is retained; no fixture-selected ticks.
class ManualJoinedInput extends MechanicControl {
  bool left = false, right = false, pull = false;
  ManualJoinedInput() : super([
    PulseBinding(sensor:'mesh:pop-switch',mechanism:1,linear:true,
      duration:.03,cooldown:.2,force:1800),
  ]);

  @override
  void beginTick(double time,double dt,List<Flipper> hinges,
      List<PinballPlunger> linear) {
    super.beginTick(time,dt,hinges,linear);
    (linear.first as PlayerPlunger).pullForce = pull ? 2500 : 0;
    for (var i=0;i<hinges.length;i++) {
      hinges[i].energized=(i==0&&left)||(i==1&&right);
    }
  }
}

/// Preserves R193 phase-zero mechanical control and real one-shot kickback.
/// Terminal drain is intentionally a stop in this first bridge: no re-serve
/// command or score/player policy is exposed yet.
class ManualFirstPlayControl extends CompactCycleControlR73 {
  final KickbackControl kick;
  final List<DeckTarget> targets;
  ManualFirstPlayControl(super.old,super.lift,super.gate,super.player,
      this.targets,this.kick);
  @override
  void beginTick(double t,double dt,List<Flipper> hs,List<PinballPlunger> ls) {
    if (phase!=0) throw StateError('R193 bridge only supports first play');
    final n=ls.length-targets.length;
    if(n<1||!identical(ls[n-1],kick.drive)) throw StateError('kick mapping');
    for(var i=0;i<targets.length;i++) {
      if(!identical(ls[n+i],targets[i].drive)) throw StateError('target mapping');
    }
    super.beginTick(t,dt,hs,ls.sublist(0,n-1));
    kick.beginTick(t,dt,const [],[ls[n-1]]);
  }
  @override
  void observe(String sensor,double t) {
    super.observe(sensor,t);
    kick.observe(sensor,t);
  }
}

class R193LiveSession {
  final manual=ManualJoinedInput();
  late final TimelineMechanismTableR81Rollover table;
  late final PlayerPlunger plunger;
  late final MechanicalSwitch mechanicalSwitch;
  late final List<DeckTarget> allTargets;
  late final List<Triangle> bank;
  late final Ball initialBall;
  late final List<List<Object>> geometry;
  final OrderedShotLedger ledger=OrderedShotLedger();
  final eventCounts=<String,int>{};
  final inputCounts=<String,int>{'left':0,'right':0,'pull':0};
  int? contactTick;
  bool terminal=false, active=false;
  String? fault;

  /// Structurally identical initial geometry to R193 mode parkedOn, lever,
  /// y=91, depth=8.5, entry=15.0. Command control replaces fixture timing only.
  R193LiveSession() {
    final l=JoinedUpper(entryX:15.0);
    // raw() has the same constructed scene, ball, rails, plungers and hinges
    // as joinedThree(); its scripted control is never passed to our solver.
    final old=l.raw(release:2000,selected:0,first:4567);
    initialBall=old.ball;
    final layout=DirectReturn(l,wide:190,bank:0,throat:30);
    final laneGate=MountedLaneGate(l,blocked:false);
    final k=R75KickbackLayout(),kr=k.rail();
    final kick=KickbackControl(kr.drive,armed:true);
    allTargets=[DeckTarget(l,'drop-A',14,80,towardY:true),
      DeckTarget(l,'drop-B',42,84,towardY:false,halfWidth:8)];
    for(final x in allTargets) {
      x.drive.q=x.drive.min;
      x.drive.raiseCommand=false;
      x.phase=DropPhase.down;
    }
    final targets=allTargets.take(1).toList();
    final r=layout.mechanism(layout.trayFaces(),top:true),g=layout.gate();
    plunger=old.plungers.single as PlayerPlunger;
    final c=ManualFirstPlayControl(manual,r.drive,g.drive,plunger,targets,kick);
    final originalDeck=cutDeck(l,old.scene.surfaces,allTargets);
    final deck=cutRollover(l,originalDeck,-100,91);
    final lever=DeckRollover(pivot:V(-100,91,l.deckZ(-100)-8.5));
    final scene=Scene(10,[
      ...rightWallPocket(l,rightReturnSpill(l,k.faces(layout.aperture.cut(deck))),19),
      ...layout.route(),...freezeParkedTarget(allTargets.last),
    ]);
    final seat=l.map(l.lane.world(V(m.sqrt(75),0,10)));
    table=TimelineMechanismTableR81Rollover(scene,initialBall,c,
      originalSeat:seat,rails:[...old.rails,r,g,kr,...targets.map((x)=>x.rail)],
      hinges:[...old.hinges,laneGate,lever],plungers:old.plungers,
      gravity:old.gravity,drain:old.drain);
    mechanicalSwitch=MechanicalSwitch(lever,
      contactId:'hinge:'+(old.hinges.length+1).toString());
    bank=scene.surfaces.where((f)=>f.partId=='upper-bank').toList();
    geometry=[
      for(final f in scene.surfaces) [f.partId,f.a.list,f.b.list,f.c.list],
    ];
  }
  void setControls({required bool left,required bool right,required bool pull}) {
    if(terminal) return;
    if(pull) active=true;
    manual.left=left;manual.right=right;manual.pull=pull;
  }
  /// Stop simulation before initial deliberate pull command; no auto play.
  void advance(int ticks) {
    if(ticks<1||ticks>32) throw ArgumentError('bounded 1..32 committed ticks');
    if(!active||terminal)return;
    for(var i=0;i<ticks;i++){
      try {
        table.step(.001);
        mechanicalSwitch.accept(table.lastFrame,table.time,.001);
        if(!identical(initialBall,table.ball)||!identical(plunger,table.plungers.single))
          throw StateError('physical identity changed');
        if(allTargets.any((x)=>!x.drive.down||x.drive.raiseCommand||x.latched))
          throw StateError('parked target violated');
        for(final e in table.lastFrame) {
          eventCounts.update(e.id,(n)=>n+1,ifAbsent:()=>1);
        }
        if(manual.left)inputCounts['left']=inputCounts['left']!+1;
        if(manual.right)inputCounts['right']=inputCounts['right']!+1;
        if(manual.pull)inputCounts['pull']=inputCounts['pull']!+1;
        final ids=table.lastFrame.map((e)=>e.id).toSet();
        final ball=table.ball;
        if(contactTick==null&&ids.contains('plunger:0')) {
          contactTick=table.tick;
          ledger.serve('lab1',ball.p);
        }
        if(contactTick!=null&&table.tick>contactTick!) {
          ledger.accept(ShotSample('lab1',table.tick-contactTick!,
            table.drained?table.drainP!:ball.p,
            bankImpact:!table.drained&&ids.contains('mesh:upper-bank'),
            bankClear:bank.every((f)=>(ball.p-f.closest(ball.p)).length>10.25),
            drain:table.drained));
        }
        if(table.drained) {
          if(!ids.contains('drain'))throw StateError('uncommitted drain');
          terminal=true; break;
        }
        if(!ball.p.finite||ball.p.z< -300)throw StateError('escaped ball');
      } catch(e) {
        fault=e.toString();terminal=true;break;
      }
    }
  }

  /// Sendable immutable snapshot from the physical model (units mm, seconds).
  Map<String,Object?> snapshot({bool includeGeometry=false})=> {
    if(includeGeometry)'geometry':geometry,
    'tick':table.tick,'time':table.time,'ball':table.ball.p.list,
    'velocity':table.ball.v.list,'radius':table.scene.radius,
    'plunger':plunger.center.list,'plungerQ':plunger.q,
    'plungerRadius':plunger.radius,'hinges':[
      for(final h in table.hinges) {
        'base':h.pivot.list,'tip':h.tipAt(h.angle).list,
        'radius':h.radius,'angle':h.angle,'energized':h.energized,
      },
    ],
    'rails':[
      for(final rail in table.rails) [
        for(final f in rail.shape.surfaces)
          [f.partId,(f.a+rail.offset).list,(f.b+rail.offset).list,(f.c+rail.offset).list],
      ],
    ],
    'events':Map<String,int>.of(eventCounts),
    'inputs':Map<String,int>.of(inputCounts),
    'contactTick':contactTick,'score':ledger.score,'drained':table.drained,
    'terminal':terminal,'fault':fault,
  };
}

