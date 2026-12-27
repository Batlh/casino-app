import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';
import 'rule_events.dart';
import 'hinge_ccd_candidate_r38.dart';

class LeverEdge {
  final double time, angle;
  final int direction;
  final bool closed;
  const LeverEdge(this.time, this.angle, this.direction, this.closed);
  Map<String, Object> json() => {
    'time_s': time,
    'angle': angle,
    'direction': direction,
    'closed': closed,
  };
}

/// Bidirectional finite-inertia rollover lever, local y=down, z=transverse.
/// Mechanical angle is physically driven only by the existing CCD impulse.
class RolloverLever extends Flipper {
  static const home = -m.pi / 2, close = .30, open = .08;
  final List<LeverEdge> edges = [];
  double _clock = 0;
  bool closed = false;
  int _direction = 0;
  RolloverLever({
    V pivot = const V(0, 42, 0),
    double spring = 5,
    double damping = .5,
  }) : super(
         pivot: pivot,
         length: 8,
         radius: 1,
         inertia: .05,
         restAngle: -m.pi,
         maxAngle: 0,
         spring: spring,
         damping: damping,
         drive: 0,
         rebound: .1,
       ) {
    angle = home;
  }
  @override
  void accelerate(double dt) {
    omega =
        (omega - spring * (angle - home) / inertia * dt) /
        (1 + damping / inertia * dt);
    if (angle <= restAngle && omega < 0 || angle >= maxAngle && omega > 0)
      omega = 0;
  }

  @override
  void advance(double dt) {
    final a = angle - home, w = omega;
    super.advance(dt);
    final b = angle - home;
    if (w != 0) {
      if (closed) {
        final mark = _direction * open;
        if ((_direction > 0 && a > mark && b <= mark) ||
            (_direction < 0 && a < mark && b >= mark)) {
          edges.add(
            LeverEdge(_clock + (mark - a) / w, home + mark, _direction, false),
          );
          closed = false;
        }
      }
      if (!closed) {
        final sign = w > 0 ? 1 : -1;
        final mark = sign * close;
        if ((sign > 0 && a < mark && b >= mark) ||
            (sign < 0 && a > mark && b <= mark)) {
          edges.add(
            LeverEdge(_clock + (mark - a) / w, home + mark, sign, true),
          );
          closed = true;
          _direction = sign;
        }
      }
    }
    _clock += dt;
  }
}

/// No score from proximity, chatter, or unqualified motion: a real hinge
/// contact is required, closure qualifies once, then open + stable mechanical
/// reset for 20ms, followed by another actual contact, is required.
class MechanicalSwitch {
  final RolloverLever lever;
  final List<Map<String, Object>> events = [];
  int _nextEdge = 0;
  bool _armed = true;
  PhysicsEvent? _contact;
  double _stable = 0;
  final String contactId;
  MechanicalSwitch(this.lever,{this.contactId='hinge:0'});
  void accept(List<PhysicsEvent> frame, double time, double dt) {
    final hits = frame.where((e) => e.id == contactId).toList();
    int i = 0;
    void hit(PhysicsEvent e) {
      if (_armed) _contact = e;
    }

    while (_nextEdge < lever.edges.length) {
      final edge = lever.edges[_nextEdge++];
      while (i < hits.length && hits[i].time <= edge.time + 1e-9) {
        hit(hits[i++]);
      }
      if (edge.closed &&
          _armed &&
          _contact != null &&
          edge.time - _contact!.time <= .12) {
        events.add({
          'kind': 'mechanical-close',
          'time_s': edge.time,
          'direction': edge.direction,
          'contact_tick': _contact!.tick,
          'contact_time_s': _contact!.time,
        });
        _armed = false;
        _contact = null;
        _stable = 0;
      }
    }
    while (i < hits.length) {
      hit(hits[i++]);
    }
    if (_armed && _contact != null && time - _contact!.time > .12)
      _contact = null;
    if (!_armed) {
      if (!lever.closed &&
          (lever.angle - RolloverLever.home).abs() < .05 &&
          lever.omega.abs() < .10) {
        _stable += dt;
      } else {
        _stable = 0;
      }
      if (_stable >= .020 - 1e-10) {
        _armed = true;
        events.add({'kind': 'mechanical-reset', 'time_s': time});
      }
    }
  }
}


// Right-handed frame rotating about world +Y, unpowered R71 mechanics.
class DeckRollover extends RolloverLever {
  DeckRollover({required V pivot}):super(pivot:pivot);
  static V toLocal(V p)=>V(p.x,-p.z,p.y);
  static V toWorld(V p)=>V(p.x,p.z,-p.y);
  @override V tipAt(double q)=>pivot+toWorld(V(m.cos(q),m.sin(q),0))*length;
  V tangentAt(V point)=>const V(0,1,0).cross(point-pivot);
  @override V velocityAt(V point)=>tangentAt(point)*omega;

  HingeHit? sweepInLocalFrame(Ball ball,double radius,double dt){
    final f=Flipper(pivot:toLocal(pivot),length:length,radius:this.radius,
      inertia:inertia,restAngle:restAngle,maxAngle:maxAngle,spring:spring,
      damping:damping,drive:0,rebound:rebound);
    f.angle=angle; f.omega=omega;
    final b=Ball(toLocal(ball.p),toLocal(ball.v),mass:ball.mass);
    final hit=sweepCandidateHinge(b,radius,f,dt);
    return hit==null?null:HingeHit(hit.seconds,toWorld(hit.normal),toWorld(hit.point),this);
  }
}
