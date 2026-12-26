import 'return_input_lab.dart';
import 'spatial.dart';
import 'timeline_mechanisms.dart';
import 'rule_events.dart';
import 'moving_geometry_gate.dart';

/// Virtual table perimeter and return deflector only; original mechanics and
/// initial state retained. Outer low-deck end is an authored drain mouth.
class ContainedLab {
  final ReturnInputLab base = ReturnInputLab(drive: 600000);
  final double bankRebound, bankEndX;
  ContainedLab({this.bankRebound = .85, this.bankEndX = -125}) {
    if (!bankEndX.isFinite ||
        bankEndX < -150 ||
        bankEndX > -100 ||
        !bankRebound.isFinite ||
        bankRebound < 0 ||
        bankRebound > 1) {
      throw ArgumentError('invalid bank geometry');
    }
  }
  TimelineMechanismTable raw({
    int startMs = 505,
    int endMs = 525,
    bool drainApproach = false,
    double drainY = 0,
  }) {
    final t = base.raw(startMs: startMs, endMs: endMs), h = base.lab.height;
    final faces = <Triangle>[...t.scene.surfaces];
    void wall(String id, V a, V b, double e, {double height = 40}) {
      final top = V(0, 0, height);
      faces.addAll([
        Triangle('$id-a', a, b, b + top, e, partId: id),
        Triangle('$id-b', a, b + top, a + top, e, partId: id),
      ]);
    }

    wall('upper-bank', V(-180, 40, h), V(bankEndX, -120, h), bankRebound);
    wall('upper-west', V(-180, -120, h), V(-180, 120, h), .35);
    for (final y in [-120.0, 120.0]) {
      final id = y < 0 ? 'south' : 'north';
      wall('upper-$id', V(-180, y, h), V(50, y, h), .5);
      wall('ramp-$id', V(50, y, h), V(150, y, 0), .5);
      wall('lower-$id', V(150, y, 0), V(330, y, 0), .5);
    }
    // A 70 mm physical mouth, 50 mm center clearance after ball radius.
    // Floor ends at x330; lateral guides extend over the open drop.
    wall('end-south', const V(330, -120, 0), const V(330, -35, 0), .35);
    wall('end-north', const V(330, 35, 0), const V(330, 120, 0), .35);
    for (final y in [-35.0, 35.0]) {
      wall('drain-guide-$y', V(330, y, -30), V(450, y, -30), .2, height: 70);
    }
    if (!drainY.isFinite || drainY.abs() > 100)
      throw ArgumentError('drain launch');
    final ball = drainApproach
        ? Ball(V(300, drainY, 10), const V(250, 0, 0))
        : t.ball;
    return TimelineMechanismTable(
      Scene(10, faces),
      ball,
      t.control,
      rails: t.rails,
      hinges: t.hinges,
      drain: DrainGate(330, 450, -25, 25, -20),
    );
  }

  MovingGeometryReport gate() =>
      validateMovingTimelineGeometry(raw(), base.lab.routes);
}
