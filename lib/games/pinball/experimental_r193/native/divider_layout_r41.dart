import 'integrated_lab.dart';
import 'mirrored_lab.dart';
import 'multi_integrated_lab.dart';
import 'spatial.dart';
import 'timeline_mechanisms.dart';

// Symmetric shortening of the existing divider; leaves both hinges and deck intact.
TimelineMechanismTable dividerRelief(
  IntegratedLab l, {
  required double endX,
  int side = 0,
  int first = 720,
  int? second,
  int? laneY,
  int? selected,
}) {
  if (!endX.isFinite || endX < 250 || endX > 390 || side < 0 || side > 1)
    throw ArgumentError('geometry');
  final sel = selected ?? side;
  final t = laneY != null
      ? l.raw(
          laneY: laneY.toDouble(),
          selected: sel,
          start: first,
          end: first + 20,
        )
      : side == 0
      ? mirrored(l, selected: sel, start: first, end: first + 20)
      : l.raw(selected: sel, start: first, end: first + 20);
  final f = <Triangle>[];
  for (final tri in t.scene.surfaces) {
    if (!tri.partId.endsWith('-divider')) {
      f.add(tri);
      continue;
    }
    if (tri.id.endsWith('-b')) continue;
    final y = tri.a.y,
        a = V(150, y, 0),
        b = V(endX, y, -l.lower.slope * (endX - 150)),
        c = b + const V(0, 0, 35),
        d = a + const V(0, 0, 35);
    f.add(
      Triangle(
        tri.id,
        a,
        b,
        c,
        tri.rebound,
        partId: tri.partId,
        friction: tri.friction,
      ),
    );
    f.add(
      Triangle(
        tri.id.replaceFirst(RegExp(r'-a$'), '-b'),
        a,
        c,
        d,
        tri.rebound,
        partId: tri.partId,
        friction: tri.friction,
      ),
    );
  }
  return TimelineMechanismTable(
    Scene(t.scene.radius, f),
    t.ball,
    second == null
        ? t.control
        : MultiIntegratedInput(
            sel,
            first,
            first + 20,
            1 - side,
            second,
            second + 20,
          ),
    rails: t.rails,
    hinges: t.hinges,
    plungers: t.plungers,
    gravity: t.gravity,
    drain: t.drain,
  );
}
