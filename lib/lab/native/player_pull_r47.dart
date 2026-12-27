import 'launch_layout_r45.dart';
import 'two_input_r46.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'spatial.dart';
import 'timeline_mechanisms.dart';

/// Player input affects only the virtual pinball spring's constrained drive.
/// No position or speed reassignment of the ball.
class PlayerPlunger extends PinballPlunger {
  double pullForce = 0;
  PlayerPlunger(PinballPlunger p)
    : super(
        origin: p.origin,
        axis: p.axis,
        mass: p.mass,
        radius: p.radius,
        min: p.min,
        max: p.max,
        equilibrium: p.equilibrium,
        spring: p.spring,
        damping: p.damping,
        restitution: p.restitution,
        q: p.equilibrium,
      );
  @override
  void accelerate(double dt) {
    speed +=
        (-spring * (q - equilibrium) - damping * speed - pullForce) / mass * dt;
    clampStop();
    if (!speed.isFinite) throw StateError('invalid player plunger');
  }
}

class PlayerPullInput extends TwoLaunchInput {
  final int pull, release;
  final double strength;
  PlayerPullInput(
    int side,
    int first,
    int second,
    this.pull,
    this.release,
    this.strength,
  ) : super(side, first, second) {
    if (pull < 0 || release < pull || !strength.isFinite || strength < 0)
      throw ArgumentError('input');
  }
  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    super.beginTick(time, dt, hinges, linear);
    final tick = (time * 1000).round();
    (linear.first as PlayerPlunger).pullForce = tick >= pull && tick < release
        ? strength
        : 0;
  }
}

TimelineMechanismTable playerTable({
  int side = 1,
  int first = 100000,
  int second = 100020,
  int pull = 0,
  int release = 60,
  double strength = 1200,
}) {
  final t = launchTable(side: side), p = PlayerPlunger(t.plungers.single);
  final b = Ball(t.ball.p + p.axis * 1.5, const V(0, 0, 0), mass: t.ball.mass);
  return TimelineMechanismTable(
    t.scene,
    b,
    PlayerPullInput(side, first, second, pull, release, strength),
    rails: t.rails,
    hinges: t.hinges,
    plungers: [p],
    gravity: t.gravity,
    drain: t.drain,
  );
}
