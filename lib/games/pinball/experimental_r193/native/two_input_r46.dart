import 'launch_layout_r45.dart';
import 'hinge.dart';
import 'plunger.dart';
import 'timeline_mechanisms.dart';

class TwoLaunchInput extends LaunchInput {
  final int second;
  TwoLaunchInput(super.side, super.first, this.second);
  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    super.beginTick(time, dt, hinges, linear);
    final tick = (time * 1000).round();
    hinges[1 - side].energized = tick >= second && tick < second + 20;
  }
}

TimelineMechanismTable twoLaunchTable({
  required int side,
  required int first,
  required int second,
}) {
  final t = launchTable(side: side);
  return TimelineMechanismTable(
    t.scene,
    t.ball,
    TwoLaunchInput(side, first, second),
    rails: t.rails,
    hinges: t.hinges,
    plungers: t.plungers,
    gravity: t.gravity,
    drain: t.drain,
  );
}
