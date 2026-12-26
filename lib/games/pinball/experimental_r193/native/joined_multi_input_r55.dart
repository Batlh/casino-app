import 'upper_join_r53.dart';
import 'timeline_mechanisms.dart';
import 'hinge.dart';
import 'plunger.dart';

/// Add a distinct second player button pulse without modifying the scene,
/// solver, ball or score policy. All timings are committed event-clock ticks.
class TwoJoinedInput extends JoinedInput {
  final int second;
  TwoJoinedInput(int release, int first, this.second)
    : super(release, 0, first);
  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    super.beginTick(time, dt, hinges, linear);
    final tick = (time * 1000).round();
    hinges[1].energized = tick >= second && tick < second + 20;
  }
}

TimelineMechanismTable joinedMulti(
  JoinedUpper layout, {
  required int release,
  required int first,
  required int second,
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
    TwoJoinedInput(release, first, second),
    rails: t.rails,
    hinges: t.hinges,
    plungers: t.plungers,
    gravity: t.gravity,
    drain: t.drain,
  );
}
