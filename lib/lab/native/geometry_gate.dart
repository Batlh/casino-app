import 'dart:math' as m;

import 'spatial.dart';

/// Straight rectangular aperture at a measured cross section, in millimetres.
/// Clearance margin applies on each side. This does not certify reachability.
class Aperture {
  final double width, height, radius, margin;
  Aperture(this.width, this.height, this.radius, {this.margin = 0}) {
    if (![width, height, radius, margin].every((v) => v.isFinite) ||
        width <= 0 ||
        height <= 0 ||
        radius <= 0 ||
        margin < 0) {
      throw ArgumentError('invalid aperture');
    }
    if (halfWidth < 0 || halfHeight < 0)
      throw FormatException('ball cannot pass aperture');
  }
  double get halfWidth => width / 2 - radius - margin;
  double get halfHeight => height / 2 - radius - margin;
  bool containsCenter(double lateral, double vertical) =>
      lateral.isFinite &&
      vertical.isFinite &&
      lateral.abs() <= halfWidth &&
      vertical.abs() <= halfHeight;
}

/// Conservative certificate for a ball centre's straight segment versus a
/// stationary triangle mesh, using Lipschitz distance bounds. Returns false
/// for both overlap and unresolved clearance (never silently accepts either).
bool certifyStraightClearance(
  V start,
  V end,
  List<Triangle> surfaces,
  double radius, {
  double margin = 0,
  int maxDepth = 20,
  int maxNodes = 100000,
}) {
  if (!start.finite ||
      !end.finite ||
      !radius.isFinite ||
      radius <= 0 ||
      !margin.isFinite ||
      margin < 0 ||
      maxDepth < 0 ||
      maxDepth > 30 ||
      maxNodes < 1 ||
      maxNodes > 1000000 ||
      surfaces.any((t) => t.velocity.length != 0))
    throw ArgumentError('invalid clearance query');
  final need = radius + margin;
  if (!need.isFinite) throw ArgumentError('overflow');
  var nodes = 0;
  bool check(Triangle t, V a, V b, int depth) {
    if (++nodes > maxNodes) return false;
    final midpoint = (a + b) * .5;
    final distance = (midpoint - t.closest(midpoint)).length;
    final bound = (b - a).length * .5;
    if (!distance.isFinite || !bound.isFinite) return false;
    // Every point within half-length of midpoint; distance is 1-Lipschitz.
    final roundoff =
        1e-10 *
        m.max(
          1.0,
          m.max(
            midpoint.length,
            m.max(t.a.length, m.max(t.b.length, t.c.length)),
          ),
        );
    if (distance - bound >= need + roundoff) return true;
    if (distance < need || depth == maxDepth) return false;
    return check(t, a, midpoint, depth + 1) && check(t, midpoint, b, depth + 1);
  }

  for (final t in surfaces) {
    if (!check(t, start, end, 0)) return false;
  }
  return true;
}

/// Exact ideal SI homogeneous ball parameters, not measured material friction.
class BallReference {
  static const diameterMm = 1.0625 * 25.4;
  static const radiusMm = diameterMm / 2;
  static const massKg = .080;
  static const gMm = 9806.65;
  static double get inertiaKgM2 =>
      .4 * massKg * (radiusMm / 1000) * (radiusMm / 1000);
  static double slidingAcceleration(double degrees) =>
      gMm * m.sin(degrees * m.pi / 180);
  static double rollingAcceleration(double degrees) =>
      slidingAcceleration(degrees) * 5 / 7;
}
