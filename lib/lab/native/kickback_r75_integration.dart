import 'spatial.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'mechanic_control.dart';
import 'unified_mechanisms.dart';
import 'outlane_kickback.dart';

/// R75 actual right outlane; reuse proven finite module geometry shifted by
/// the exact original lower deck transform and outlane lateral translation.
/// Floor split is coplanar; left side, original rails, drains untouched.
class R75KickbackLayout {
  final double switchStart, switchEnd, restX, maxTravel, force, pulse;
  R75KickbackLayout({
    this.switchStart = 320,
    this.switchEnd = 360,
    this.restX = 460,
    this.maxTravel = 110,
    this.force = 4000,
    this.pulse = .22,
  });
  static const dx = 150.0, dy = 85.0;
  List<Triangle> faces(List<Triangle> old) {
    final selected = old
        .where((t) => t.partId == 'lower:right-outlane')
        .toList();
    if (selected.length != 2)
      throw StateError('expected R75 right outlane floor');
    final a = selected.first;
    // Recover exact existing original floor plane, rather than use a new tilt.
    double z(double x) =>
        a.a.z + (a.b.z - a.a.z) * (x - a.a.x) / (a.b.x - a.a.x);
    final result = old.where((t) => t.partId != 'lower:right-outlane').toList();
    for (final (id, from, to) in [
      ('lower:right-outlane', 150.0, switchStart),
      ('kick-switch', switchStart, switchEnd),
      ('lower:right-outlane', switchEnd, 390.0),
    ]) {
      final k = V(from, 85, z(from)),
          l = V(to, 85, z(to)),
          m = V(to, 135, z(to)),
          n = V(from, 135, z(from));
      result.add(
        Triangle(
          'r75kick:$id:$from:a',
          k,
          l,
          m,
          a.rebound,
          partId: id,
          friction: a.friction,
        ),
      );
      result.add(
        Triangle(
          'r75kick:$id:$from:b',
          k,
          m,
          n,
          a.rebound,
          partId: id,
          friction: a.friction,
        ),
      );
    }
    return result;
  }

  CoupledMeshRail rail() {
    final src = KickbackLab(
          maxTravel: maxTravel,
          pulse: pulse,
          force: force,
        ).rail(),
        d = src.drive;
    final f = src.shape.surfaces;
    V move(V v) => v + const V(0, dy, 0);
    return CoupledMeshRail(
      Scene(src.shape.radius, [
        for (final t in f)
          Triangle(
            t.id,
            move(t.a),
            move(t.b),
            move(t.c),
            t.rebound,
            partId: t.partId,
            friction: t.friction,
          ),
      ]),
      PinballPlunger(
        origin: V(restX, 0, d.origin.z),
        axis: d.axis,
        mass: d.mass,
        radius: d.radius,
        min: d.min,
        max: d.max,
        equilibrium: d.equilibrium,
        spring: d.spring,
        damping: d.damping,
        restitution: d.restitution,
        q: d.q,
      ),
    );
  }
}

/// Delegates original R75 control and exact R71 one-shot controller. No ball
/// state exposure. Acts only on appended finite rail.
class R75KickbackControl extends MechanicControl {
  final MechanicControl original;
  final KickbackControl kick;
  R75KickbackControl(this.original, this.kick) : super(const []);
  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    if (!identical(linear.last, kick.drive)) throw StateError('kickback index');
    super.beginTick(time, dt, hinges, linear);
    original.beginTick(time, dt, hinges, linear.sublist(0, linear.length - 1));
    kick.beginTick(time, dt, const [], [linear.last]);
  }

  @override
  void observe(String sensor, double time) {
    original.observe(sensor, time);
    kick.observe(sensor, time);
  }
}
