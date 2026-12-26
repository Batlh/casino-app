import 'dart:math' as m;

import 'spatial.dart';
import 'hinge.dart';

/// Observational switch event from the real motion of a constrained rotor.
/// No ball reference: this mechanism receives momentum only through the
/// existing unified table's hinge contact Jacobian.
class PivotEvent {
  final String kind;
  final double time, angle, omega;
  final int direction;
  const PivotEvent(
    this.kind,
    this.time,
    this.angle,
    this.omega,
    this.direction,
  );
  Map<String, Object> toJson() => {
    'kind': kind,
    'time_s': time,
    'angle_rad': angle,
    'omega_rad_s': omega,
    'direction': direction,
  };
}

/// This laboratory coordinate frame is x = travel, y = down, z = transverse.
/// Rotating the fixture into table coordinates leaves the axis horizontal.
/// A finite-inertia single-arm capsule approximates a spinner paddle (not
/// a wide artwork mesh). The unwrapped rotor follows the unified CCD clock.
/// The inherited very-distant endpoints are a numerical-domain guard, not
/// physical stops; intended tests remain orders of magnitude inside them.
class FreeSpinner extends Flipper {
  static const home = m.pi / 2;
  static const period = 2 * m.pi;
  final List<PivotEvent> _events = [];
  List<PivotEvent> get events => List.unmodifiable(_events);
  double _clock = 0;
  FreeSpinner({double inertia = 3, double damping = .03})
    : super(
        pivot: const V(0, 0, 0),
        length: 30,
        radius: 2,
        inertia: inertia,
        restAngle: -1e8,
        maxAngle: 1e8,
        spring: 0,
        damping: damping,
        drive: 0,
        rebound: .1,
      ) {
    angle = home;
  }
  @override
  void accelerate(double dt) {
    // Implicit viscous drag is dissipative for every positive timestep.
    omega /= 1 + damping * dt / inertia;
  }

  @override
  void advance(double dt) {
    final a = angle, w = omega;
    super.advance(dt);
    final b = angle;
    if (w != 0) {
      // Half-open crossings: exclude the departure endpoint, include arrival.
      // Thus a rotor initialized on the switch cannot score for standing still.
      final direction = w > 0 ? 1 : -1;
      var k = direction > 0
          ? ((a - home) / period).floor() + 1
          : ((a - home) / period).ceil() - 1;
      while (true) {
        final mark = home + k * period;
        if (direction > 0 ? mark > b : mark < b) break;
        if (direction > 0 ? mark > a : mark < a) {
          _events.add(
            PivotEvent(
              'spinner-revolution-switch',
              _clock + (mark - a) / w,
              mark,
              w,
              direction,
            ),
          );
        }
        k += direction;
      }
    }
    _clock += dt;
  }
}

/// One-way gate: the arm hangs down at rest and opens only toward +x.
/// Reverse impulse is constrained by the real lower mechanical stop.
/// Spring/damping return the arm; no side-of-ball conditional or velocity edit.
class OneWayGate extends Flipper {
  static const closed = -m.pi / 2;
  static const open = 0.0;
  static const switchAngle = -m.pi / 4;
  final List<PivotEvent> _events = [];
  List<PivotEvent> get events => List.unmodifiable(_events);
  double _clock = 0;
  OneWayGate({double inertia = 3, double spring = 100, double damping = 2})
    : super(
        pivot: const V(0, 0, 0),
        length: 30,
        radius: 2,
        inertia: inertia,
        restAngle: closed,
        maxAngle: open,
        spring: spring,
        damping: damping,
        drive: 0,
        rebound: .2,
        direction: -1,
      );
  @override
  void advance(double dt) {
    final a = angle, w = omega;
    super.advance(dt);
    final b = angle;
    if (a < switchAngle && b >= switchAngle && w > 0) {
      _events.add(
        PivotEvent(
          'gate-open-switch',
          _clock + (switchAngle - a) / w,
          switchAngle,
          w,
          1,
        ),
      );
    }
    if (a > switchAngle && b <= switchAngle && w < 0) {
      _events.add(
        PivotEvent(
          'gate-close-switch',
          _clock + (switchAngle - a) / w,
          switchAngle,
          w,
          -1,
        ),
      );
    }
    _clock += dt;
  }
}
