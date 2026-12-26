import 'integrated_lab.dart';
import 'timeline_mechanisms.dart';
import 'spatial.dart';

TimelineMechanismTable mirrored(
  IntegratedLab l, {
  int selected = -1,
  int start = 0,
  int end = 0,
}) {
  final t = l.raw(selected: selected, start: start, end: end);
  final b = t.ball;
  return TimelineMechanismTable(
    t.scene,
    Ball(
      V(b.p.x, -b.p.y, b.p.z),
      V(b.v.x, -b.v.y, b.v.z),
      omega: V(-b.omega.x, b.omega.y, -b.omega.z),
      mass: b.mass,
    ),
    t.control,
    rails: t.rails,
    hinges: t.hinges,
    plungers: t.plungers,
    gravity: t.gravity,
    drain: t.drain,
  );
}
