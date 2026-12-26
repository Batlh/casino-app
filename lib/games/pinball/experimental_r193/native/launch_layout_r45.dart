import 'integrated_lab.dart';
import 'grade_layout_r44.dart';
import 'spatial.dart';
import 'plunger.dart';
import 'timeline_mechanisms.dart';
import 'mechanic_control.dart';
import 'hinge.dart';

class LaunchInput extends MechanicControl {
  final int side, first;
  LaunchInput(this.side, this.first)
    : super([
        PulseBinding(
          sensor: 'mesh:pop-switch',
          mechanism: 1,
          linear: true,
          duration: .03,
          cooldown: .2,
          force: 1800,
        ),
      ]);
  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    super.beginTick(time, dt, hinges, linear);
    final tick = (time * 1000).round();
    for (var i = 0; i < hinges.length; i++) {
      hinges[i].energized = i == side && tick >= first && tick < first + 20;
    }
  }
}

TimelineMechanismTable launchTable({
  int side = 1,
  int first = 0,
  int selected = -1,
  double spring = 500,
}) {
  final g = GradedUpper(IntegratedLab(drive: 3000000, travel: .35), 2);
  final t = g.raw(side: side, selected: -1);
  final sign = side == 0 ? -1.0 : 1.0;
  final axis = g.rotate(V(-24, -8 * sign, 0).unit);
  final b = Ball(
    g.upperPoint(V(24, 8 * sign, g.height + 10)),
    const V(0, 0, 0),
    mass: t.ball.mass,
  );
  final p = PinballPlunger(
    origin: b.p - axis * 12.6,
    axis: axis,
    mass: .08,
    radius: 2,
    min: 0,
    max: 2,
    equilibrium: 2,
    spring: spring,
    damping: .03,
    restitution: .5,
    q: 0,
  );
  return TimelineMechanismTable(
    t.scene,
    b,
    LaunchInput(selected, first),
    rails: t.rails,
    hinges: t.hinges,
    plungers: [p],
    gravity: t.gravity,
    drain: t.drain,
  );
}
