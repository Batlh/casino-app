import 'spatial.dart';
import 'hinge.dart';
import 'geometry_gate.dart';

/// Certifies the entire physical capsule swept by the actual revolute-joint
/// geometry against stationary triangles, not merely its two endpoint poses.
/// Every centreline point at angle q is at most L*|q-mid| away from its
/// same radial coordinate at mid. Inflate the radius by that upper bound,
/// then use the conservative R10 straight-clearance certificate. Recursively
/// split unresolved angle intervals. False means blocked OR not certified.
bool certifyFlipperSweep(
  Flipper f,
  List<Triangle> surfaces, {
  double margin = 0,
  int maxAngleDepth = 14,
  int maxPoseChecks = 4096,
  int maxSegmentNodes = 4096,
}) {
  if (!margin.isFinite ||
      margin < 0 ||
      maxAngleDepth < 0 ||
      maxAngleDepth > 24 ||
      maxPoseChecks < 1 ||
      maxPoseChecks > 100000 ||
      maxSegmentNodes < 1 ||
      maxSegmentNodes > 1000000 ||
      surfaces.any((t) => t.velocity.length != 0))
    throw ArgumentError('invalid sweep query');
  var checks = 0;
  bool recurse(double lo, double hi, int depth) {
    if (++checks > maxPoseChecks) return false;
    final half = (hi - lo) * .5, mid = lo + half;
    if (!half.isFinite || !mid.isFinite) return false;
    final tip = f.tipAt(mid);
    final motion = f.length * half;
    if (!tip.finite || !motion.isFinite) return false;
    if (certifyStraightClearance(
      f.pivot,
      tip,
      surfaces,
      f.radius + motion,
      margin: margin,
      maxNodes: maxSegmentNodes,
    ))
      return true;
    // A blocked midpoint is sufficient to fail the certificate; an unresolved
    // midpoint is also rejected conservatively rather than accepting it.
    if (!certifyStraightClearance(
      f.pivot,
      tip,
      surfaces,
      f.radius,
      margin: margin,
      maxNodes: maxSegmentNodes,
    ))
      return false;
    if (depth == maxAngleDepth || mid == lo || mid == hi) return false;
    return recurse(lo, mid, depth + 1) && recurse(mid, hi, depth + 1);
  }

  return recurse(f.restAngle, f.maxAngle, 0);
}

/// A supplied polyline is a candidate geometrical route only. Sharp turns,
/// dynamics, gravity, and contact-qualified endpoint support are not inferred.
bool certifyPolylineClearance(
  List<V> centers,
  List<Triangle> surfaces,
  double radius, {
  double margin = 0,
}) {
  if (centers.length < 2 || centers.any((p) => !p.finite))
    throw ArgumentError('invalid route');
  for (int i = 1; i < centers.length; i++) {
    if (!certifyStraightClearance(
      centers[i - 1],
      centers[i],
      surfaces,
      radius,
      margin: margin,
    ))
      return false;
  }
  return true;
}
