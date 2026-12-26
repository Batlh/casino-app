import 'joined_multi_input_r55.dart';
import 'upper_join_r53.dart';
import 'timeline_mechanisms.dart';
import 'hinge.dart';
import 'plunger.dart';

class ThreeJoinedInput extends TwoJoinedInput {
  final int thirdSide, third;
  ThreeJoinedInput(
    int release,
    int first,
    int second,
    this.thirdSide,
    this.third,
  ) : super(release, first, second) {
    if (thirdSide < 0 || thirdSide > 1) throw ArgumentError('third side');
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
    if (tick >= third && tick < third + 20) hinges[thirdSide].energized = true;
  }
}

TimelineMechanismTable joinedThree(
  JoinedUpper layout, {
  required int release,
  required int first,
  required int second,
  required int thirdSide,
  required int third,
  double spawnY = 0,
}) {
  final t = layout.raw(
    release: release,
    spawnY: spawnY,
    selected: 0,
    first: first,
  );
  return TimelineMechanismTable(
    t.scene,
    t.ball,
    ThreeJoinedInput(release, first, second, thirdSide, third),
    rails: t.rails,
    hinges: t.hinges,
    plungers: t.plungers,
    gravity: t.gravity,
    drain: t.drain,
  );
}
