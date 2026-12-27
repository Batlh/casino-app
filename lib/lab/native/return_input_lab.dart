import 'dart:math' as m;

import 'connected_lab.dart';
import 'timeline_mechanisms.dart';
import 'mechanic_control.dart';
import 'hinge.dart';
import 'plunger.dart';
import 'moving_geometry_gate.dart';

/// Synthetic player input on the simulated hinge only. No ball access.
class InputWindowControl extends MechanicControl {
  final int startMs, endMs;
  InputWindowControl(this.startMs, this.endMs)
    : super([
        PulseBinding(
          sensor: 'mesh:pop-switch',
          mechanism: 0,
          linear: true,
          duration: .03,
          cooldown: .2,
          force: 1800,
        ),
      ]) {
    if (startMs < 0 || endMs < startMs || endMs > 1500)
      throw ArgumentError('input window');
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
    hinges.single.energized = ms >= startMs && ms < endMs;
  }
}

class ReturnInputLab {
  final ConnectedLab lab;
  final double travel, drive;
  ReturnInputLab({this.travel = .18, this.drive = 300000})
    : lab = ConnectedLab.build(const ConnectedInput()) {
    if (!travel.isFinite ||
        travel <= 0 ||
        travel > .7 ||
        !drive.isFinite ||
        drive < 0 ||
        drive > 3000000)
      throw ArgumentError('synthetic input bounds');
  }
  TimelineMechanismTable raw({int startMs = 525, int endMs = 535}) {
    final base = lab.raw(), old = base.hinges.single;
    final hinge = Flipper(
      pivot: old.pivot,
      length: old.length,
      radius: old.radius,
      inertia: old.inertia,
      restAngle: m.pi / 2,
      maxAngle: m.pi / 2 + travel,
      direction: 1,
      spring: old.spring,
      damping: old.damping,
      drive: drive,
      friction: old.friction,
      rebound: old.rebound,
    );
    return TimelineMechanismTable(
      base.scene,
      base.ball,
      InputWindowControl(startMs, endMs),
      rails: base.rails,
      hinges: [hinge],
      drain: base.drain,
    );
  }

  MovingGeometryReport gate() =>
      validateMovingTimelineGeometry(raw(), lab.routes);
  TimelineMechanismTable admit({int startMs = 525, int endMs = 535}) {
    if (!gate().accepted) throw StateError('geometry rejected');
    return raw(startMs: startMs, endMs: endMs);
  }
}
