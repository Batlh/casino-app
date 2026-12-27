import 'mirrored_lab.dart';
import 'integrated_lab.dart';
import 'hinge.dart';
import 'plunger.dart';
import 'timeline_mechanisms.dart';

class MultiIntegratedInput extends IntegratedInput {
  final int secondStart, secondEnd, secondSide;
  MultiIntegratedInput(
    int firstSide,
    int start,
    int end,
    this.secondSide,
    this.secondStart,
    this.secondEnd,
  ) : super(firstSide, start, end) {
    if (secondSide < 0 ||
        secondSide > 1 ||
        secondStart < end ||
        secondEnd <= secondStart)
      throw ArgumentError('second input');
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
    if (tick >= secondStart && tick < secondEnd)
      hinges[secondSide].energized = true;
  }
}

TimelineMechanismTable multi(
  IntegratedLab l, {
  int first = 720,
  int second = 1555,
  int side = 1,
  int duration = 20,
}) {
  final t = mirrored(l);
  return TimelineMechanismTable(
    t.scene,
    t.ball,
    MultiIntegratedInput(0, first, first + 20, side, second, second + duration),
    rails: t.rails,
    hinges: t.hinges,
    plungers: t.plungers,
    gravity: t.gravity,
    drain: t.drain,
  );
}
