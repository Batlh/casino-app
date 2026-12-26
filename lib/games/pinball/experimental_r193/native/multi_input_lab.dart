import 'contained_lab.dart';
import 'mechanic_control.dart';
import 'hinge.dart';
import 'plunger.dart';
import 'timeline_mechanisms.dart';
import 'moving_geometry_gate.dart';

/// Fixed-clock virtual player commands, immutable and independent of ball state.
class InputSpan {
  final int startMs, endMs;
  const InputSpan(this.startMs, this.endMs);
}

class MultiInputControl extends MechanicControl {
  final List<InputSpan> spans;
  MultiInputControl(List<InputSpan> windows)
    : spans = List.unmodifiable(windows),
      super([
        PulseBinding(
          sensor: 'mesh:pop-switch',
          mechanism: 0,
          linear: true,
          duration: .03,
          cooldown: .2,
          force: 1800,
        ),
      ]) {
    int previousEnd = 0;
    for (final w in spans) {
      if (w.startMs < previousEnd || w.endMs <= w.startMs || w.endMs > 10000)
        throw ArgumentError('invalid ordered windows');
      previousEnd = w.endMs;
    }
  }
  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    super.beginTick(time, dt, hinges, linear);
    final ms = (time * 1000).round();
    if ((dt - .001).abs() > 1e-12 || (time * 1000 - ms).abs() > 1e-6)
      throw StateError('requires fixed 1ms clock');
    hinges.single.energized = spans.any((w) => ms >= w.startMs && ms < w.endMs);
  }
}

class MultiInputLab {
  final ContainedLab base;
  MultiInputLab({double bankEndX = -125, double bankRebound = .85})
    : base = ContainedLab(bankEndX: bankEndX, bankRebound: bankRebound);
  TimelineMechanismTable raw(List<InputSpan> spans) {
    final t = base.raw();
    return TimelineMechanismTable(
      t.scene,
      t.ball,
      MultiInputControl(spans),
      rails: t.rails,
      hinges: t.hinges,
      drain: t.drain,
    );
  }

  MovingGeometryReport gate() =>
      validateMovingTimelineGeometry(raw(const []), base.base.lab.routes);
}
