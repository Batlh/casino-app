import 'spatial.dart';
import 'lane_lab.dart';
import 'timeline_r62.dart';
import 'mechanic_control.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'unified_mechanisms.dart';

/// Virtual pinball one-shot kickback under the side lane. No access to ball
/// state: real switches arm one finite-time coil pulse on the rail only.
class KickbackControl extends MechanicControl {
  final PinballPlunger drive;
  final double pulse, force;
  bool _armed;
  bool get armed => _armed;
  double _clock = 0, _lastSwitch = -double.infinity;
  double _start = double.infinity, _end = -double.infinity;
  double? get firstTrigger => _triggers.isEmpty ? null : _triggers.first;
  final List<double> _triggers = [];
  List<double> get triggers => List.unmodifiable(_triggers);
  int switchFrames = 0, resets = 0;
  double work = 0;
  KickbackControl(
    this.drive, {
    required bool armed,
    this.pulse = .22,
    this.force = 4000,
  }) : _armed = armed,
       super(const []) {
    if (!pulse.isFinite ||
        pulse <= 0 ||
        pulse > .3 ||
        !force.isFinite ||
        force <= 0)
      throw ArgumentError('invalid virtual pulse');
  }
  bool get settled => drive.q.abs() < 1e-9 && drive.speed.abs() < 1e-9;
  bool get resetReady =>
      !_armed && settled && _clock >= _end && _clock - _lastSwitch > .025;

  /// Re-arm only after real retraction and switch release; no reset of ball.
  void reset() {
    if (!resetReady) throw StateError('kickback reset interlock');
    _armed = true;
    resets++;
  }

  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    if (linear.length != 1 || !identical(linear.single, drive)) {
      throw StateError('wrong kickback actuator');
    }
    super.beginTick(time, dt, hinges, linear);
    _clock = time;
    if (time >= _start && time < _end) {
      final pre = drive.speed;
      drive.speed += force / drive.mass * dt;
      drive.clampStop();
      // The external coil work in this discrete velocity update, before
      // passive spring/damper and collision. No ball writes.
      work += .5 * drive.mass * (drive.speed * drive.speed - pre * pre);
    }
  }

  @override
  void observe(String sensor, double actualTime) {
    super.observe(sensor, actualTime);
    if (sensor != 'mesh:kick-switch') return;
    switchFrames++;
    _lastSwitch = actualTime;
    if (!_armed) return;
    _armed = false;
    _start = actualTime;
    _end = actualTime + pulse;
    _triggers.add(actualTime);
  }
}

/// Standalone R32 outlane specimen using R62 finite rail/contact solver.
/// Coordinates are virtual toy-game units. Geometry stays present from tick 0.
class KickbackLab {
  final int side;
  final bool returnExtension;
  final double maxTravel, pulse, force;
  final LaneLab lane;
  KickbackLab({
    this.side = 1,
    this.returnExtension = false,
    this.maxTravel = 110,
    this.pulse = .22,
    this.force = 4000,
  }) : lane = LaneLab(side: side) {
    if (!maxTravel.isFinite || maxTravel <= 0 || maxTravel > 110)
      throw ArgumentError('kickback travel');
  }
  static const double restX = 310;
  static const double triggerStart = 130, triggerEnd = 166;
  static const double faceBottom = -12.8, faceTop = 20;

  Scene get scene {
    final f = lane.scene.surfaces
        .where((t) => t.partId != 'outlane-deck')
        .toList();
    void quad(
      String id,
      V a,
      V b,
      V c,
      V d,
      double restitution, {
      double friction = 0,
    }) {
      f.add(
        Triangle('$id-a', a, b, c, restitution, friction: friction, partId: id),
      );
      f.add(
        Triangle('$id-b', a, c, d, restitution, friction: friction, partId: id),
      );
    }

    for (final (id, from, to) in [
      ('kick-approach', 0.0, triggerStart),
      ('kick-switch', triggerStart, triggerEnd),
      ('kick-exit', triggerEnd, 240.0),
    ]) {
      quad(
        id,
        lane.p(from, 0, 0),
        lane.p(to, 0, 0),
        lane.p(to, 50, 0),
        lane.p(from, 50, 0),
        0,
        friction: .02,
      );
    }
    if (returnExtension) {
      // Real coplanar upstream transfer stub, not a pose/velocity teleport.
      // x < 0 is outside LaneLab.floor's clamped original domain.
      V p(double x, double y, double h) => V(x, side * y, -lane.slope * x + h);
      quad(
        'kick-return-deck',
        p(-60, 0, 0),
        p(0, 0, 0),
        p(0, 50, 0),
        p(-60, 50, 0),
        0,
        friction: .02,
      );
      for (final y in [0.0, 50.0]) {
        quad(
          'kick-return-side:$y',
          p(-60, y, 0),
          p(0, y, 0),
          p(0, y, 35),
          p(-60, y, 35),
          .25,
        );
      }
    } else {
      // Bounded repeat/reset specimen, intentionally separate from exit stub.
      quad(
        'kick-return-wall',
        lane.p(0, 0, 0),
        lane.p(0, 50, 0),
        lane.p(0, 50, 35),
        lane.p(0, 0, 35),
        .15,
      );
    }
    return Scene(10, f);
  }

  CoupledMeshRail rail() {
    final shape = Scene(10, [
      Triangle(
        'kick-face-a',
        V(0, side * 2.0, faceBottom),
        V(0, side * 48.0, faceBottom),
        V(0, side * 48.0, faceTop),
        .32,
        partId: 'kick-face',
        friction: .1,
      ),
      Triangle(
        'kick-face-b',
        V(0, side * 2.0, faceBottom),
        V(0, side * 48.0, faceTop),
        V(0, side * 2.0, faceTop),
        .32,
        partId: 'kick-face',
        friction: .1,
      ),
    ]);
    return CoupledMeshRail(
      shape,
      PinballPlunger(
        origin: const V(restX, 0, 0),
        axis: const V(-1, 0, 0),
        mass: .28,
        radius: 1,
        min: 0,
        max: maxTravel,
        equilibrium: 0,
        spring: 22,
        damping: 4,
        restitution: 0,
        q: 0,
      ),
    );
  }

  TimelineMechanismTableR62 raw({
    bool armed = true,
    bool outlane = true,
    double x = 20,
    double offset = 0,
    double speed = 160,
    double lateral = 0,
  }) {
    if (!x.isFinite ||
        x < 12 ||
        x > 224 ||
        !offset.isFinite ||
        offset.abs() > 14 ||
        !speed.isFinite ||
        speed < 0 ||
        speed > 500 ||
        !lateral.isFinite ||
        lateral.abs() > 100)
      throw ArgumentError('invalid initial lane state');
    final r = rail(), y = (outlane ? 25.0 : -25.0) + offset;
    final base = lane.raw(outlane: outlane);
    return TimelineMechanismTableR62(
      scene,
      Ball(
        lane.p(x, y, lane.ballHeight + .01),
        V(speed, side * lateral, -lane.slope * speed),
      ),
      KickbackControl(r.drive, armed: armed, pulse: pulse, force: force),
      rails: [r],
      hinges: [lane.hinge()],
      drain: base.drain,
    );
  }
}
