import 'hinge.dart';
import 'plunger.dart';

/// Virtual pinball switch/coil pulse only. It never accesses or modifies the
/// ball; it commands only the simulated mechanism on the next fixed tick.
class PulseBinding {
  final String sensor;
  final int mechanism;
  final bool linear;
  final double delay, duration, cooldown, force;
  PulseBinding({
    required this.sensor,
    required this.mechanism,
    this.linear = false,
    this.delay = 0,
    required this.duration,
    required this.cooldown,
    this.force = 0,
  }) {
    if (sensor.isEmpty ||
        mechanism < 0 ||
        ![delay, duration, cooldown, force].every((v) => v.isFinite) ||
        delay < 0 ||
        duration <= 0 ||
        cooldown < delay + duration ||
        force < 0 ||
        !linear && force != 0)
      throw ArgumentError('invalid virtual coil binding');
  }
}

class _Pulse {
  final PulseBinding binding;
  double start = double.infinity, end = -double.infinity, next = 0;
  int activations = 0;
  _Pulse(this.binding);
}

class MechanicControl {
  final List<_Pulse> _pulses;
  Set<String> _previous = {}, _seen = {};
  double _time = 0;
  MechanicControl(List<PulseBinding> bindings)
    : _pulses = bindings.map(_Pulse.new).toList() {
    final keys = <String>{};
    for (final b in bindings) {
      if (!keys.add('${b.linear}:${b.mechanism}'))
        throw ArgumentError('duplicate actuator binding');
    }
  }
  List<int> get activations =>
      List.unmodifiable(_pulses.map((p) => p.activations));
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    if (!time.isFinite ||
        time < _time - 1e-10 ||
        !dt.isFinite ||
        dt <= 0 ||
        dt > .002)
      throw ArgumentError('invalid control clock');
    _time = time;
    _previous = _seen;
    _seen = {};
    for (final p in _pulses) {
      final b = p.binding, active = time >= p.start && time < p.end;
      if (b.linear) {
        if (b.mechanism >= linear.length)
          throw ArgumentError('missing linear actuator');
        if (active) {
          final q = linear[b.mechanism];
          q.speed += b.force / q.mass * dt;
          q.clampStop();
        }
      } else {
        if (b.mechanism >= hinges.length)
          throw ArgumentError('missing hinge actuator');
        hinges[b.mechanism].energized = active;
      }
    }
  }

  void observe(String sensor, double actualTime) {
    if (!actualTime.isFinite || actualTime < _time - 1e-10)
      throw ArgumentError('invalid sensor clock');
    if (!_seen.add(sensor) || _previous.contains(sensor)) return;
    for (final p in _pulses) {
      final b = p.binding;
      if (b.sensor != sensor || actualTime < p.next) continue;
      p.start = actualTime + b.delay;
      p.end = p.start + b.duration;
      p.next = actualTime + b.cooldown;
      p.activations++;
    }
  }
}
