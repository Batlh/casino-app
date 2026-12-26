import 'spatial.dart';

/// Immutable contact/terminal event accepted by a completed physics tick.
/// Timestamp is actual simulation time, ordinal disambiguates simultaneous
/// events, and id is stable semantic collider part rather than triangle index.
class PhysicsEvent {
  final String id;
  final int tick, ordinal;
  final double time;
  final V position;
  PhysicsEvent(this.id, this.tick, this.ordinal, this.time, this.position) {
    if (id.isEmpty ||
        tick < 1 ||
        ordinal < 0 ||
        !time.isFinite ||
        time < 0 ||
        !position.finite)
      throw ArgumentError('invalid event');
  }
  int get micros => (time * 1000000).round();
  List<Object> toJson() => [id, tick, ordinal, micros, ...position.list];
}

/// A horizontal noncolliding drain sensor. Actual center must cross the
/// depth DOWNWARD within an explicitly authored rectangular aperture;
/// not a timeout or a position teleport. Aperture is for ball centers.
class DrainGate {
  final double minX, maxX, minY, maxY, z;
  DrainGate(this.minX, this.maxX, this.minY, this.maxY, this.z) {
    if (![minX, maxX, minY, maxY, z].every((v) => v.isFinite) ||
        minX >= maxX ||
        minY >= maxY)
      throw ArgumentError('invalid drain');
  }
  double? crossing(V p, V v, double horizon) {
    if (!p.finite || !v.finite || !horizon.isFinite || horizon < 0)
      throw ArgumentError('invalid crossing query');
    if (v.z >= 0 || p.z <= z) return null;
    final dt = (z - p.z) / v.z;
    if (dt > horizon) return null;
    final q = p + v * dt;
    return q.x >= minX && q.x <= maxX && q.y >= minY && q.y <= maxY ? dt : null;
  }
}
