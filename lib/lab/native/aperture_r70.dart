import 'dart:math' as m;

import 'spatial.dart';
import 'upper_join_r53.dart';
import 'unload_r64.dart';
import 'mechanic_control.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'unified_mechanisms.dart';

/// Isolated candidate for physically lifting a ball through a lane-forward
/// aperture. The moving platform IS the original lane floor once flush.
class ApertureLayout {
  final JoinedUpper lab;
  final bool blocked, missingPlate;
  ApertureLayout(this.lab, {this.blocked = false, this.missingPlate = false});
  static const double u0 = 11, u1 = 42, half = 13, eps = .001, stroke = 26;
  V mapped(double u, double y) => lab.map(lab.lane.point(u, y, 0));
  V toLane(V p) {
    final d = p - lab.target, c = m.cos(lab.theta), s = m.sin(lab.theta);
    return lab.lane.local(
      lab.origin + V(c * d.x + s * d.y, -s * d.x + c * d.y, d.z),
    );
  }

  List<Triangle> cut(List<Triangle> old) {
    final part = 'shooter:curve-floor:0';
    final src = old.where((f) => f.partId == part).toList();
    if (src.length != 2)
      throw StateError('expected original straight floor pair');
    if (blocked) return [...old];
    final result = old.where((f) => f.partId != part).toList();
    void rect(String id, double a, double b, double lo, double hi) {
      UnloadLayout.quad(
        result,
        id,
        mapped(a, lo),
        mapped(b, lo),
        mapped(b, hi),
        mapped(a, hi),
        mu: .3,
      );
    }

    rect('aperture:lane:rear', -10, u0, -15, 15);
    rect('aperture:lane:front', u1, 50, -15, 15);
    rect('aperture:lane:left', u0, u1, -15, -half);
    rect('aperture:lane:right', u0, u1, half, 15);
    return result;
  }

  List<Triangle> shaft() {
    final fs = <Triangle>[];
    final corners = [
      mapped(u0, -half),
      mapped(u1, -half),
      mapped(u1, half),
      mapped(u0, half),
    ];
    const down = V(0, 0, -stroke);
    for (int i = 0; i < 4; i++) {
      final a = corners[i], b = corners[(i + 1) % 4];
      UnloadLayout.quad(
        fs,
        'aperture:shaft:$i',
        a + down,
        b + down,
        b,
        a,
        mu: 0,
      );
    }
    return fs;
  }

  List<Triangle> plate() {
    final fs = <Triangle>[];
    if (!missingPlate)
      UnloadLayout.quad(
        fs,
        'aperture:platform',
        mapped(u0 + eps, -half + eps),
        mapped(u1 - eps, -half + eps),
        mapped(u1 - eps, half - eps),
        mapped(u0 + eps, half - eps),
        mu: .3,
      );
    // Keep a pair of small side flange faces outside the center; for a true
    // missing-plate control there is simply no supporting face under the ball.
    if (fs.isEmpty)
      UnloadLayout.quad(
        fs,
        'aperture:missing-marker',
        mapped(u0 + eps, -half + eps),
        mapped(u0 + .01, -half + eps),
        mapped(u0 + .01, -half + .01),
        mapped(u0 + eps, -half + .01),
        mu: 0,
      );
    return fs;
  }

  CoupledMeshRail lift() => CoupledMeshRail(
    Scene(10, plate()),
    PinballPlunger(
      origin: const V(0, 0, -stroke),
      axis: const V(0, 0, 1),
      mass: .5,
      radius: 1,
      min: 0,
      max: stroke,
      equilibrium: 0,
      spring: 0,
      damping: 60,
      restitution: 0,
      q: 0,
    ),
  );

  /// True world XY projected clearance of a vertical sphere sweep: compare
  /// local center while its projected x changes with z.  No claim of guide
  /// clearance solely from horizontal coordinates.
  bool inside(V p, {double margin = 0}) {
    final a = mapped(u0, 0), b = mapped(u1, 0), d = b - a;
    final f = V(d.x, d.y, 0).unit, side = V(-f.y, f.x, 0);
    final longitudinal = (p - a).dot(f),
        width = d.dot(f),
        lateral = (p - a).dot(side);
    return longitudinal > 10 + margin &&
        width - longitudinal > 10 + margin &&
        lateral.abs() + 10 < half - margin;
  }
}

class ApertureControl extends MechanicControl {
  final PinballPlunger lift;
  final bool blocked;
  int requests = 0, ticks = 0;
  ApertureControl(this.lift, {this.blocked = false}) : super([]);
  void arm() {
    if (requests != 0) throw StateError('duplicate');
    requests++;
  }

  @override
  void beginTick(
    double t,
    double dt,
    List<Flipper> hs,
    List<PinballPlunger> ls,
  ) {
    if (!identical(ls.last, lift)) throw StateError('wrong aperture lift');
    if (requests == 1) ticks++;
    // Obstruction is retained as actual floor; a qualification gate holds the
    // actuator rather than trying to force through an intact lane.
    final f = requests != 1 || blocked || ticks <= 250
        ? -1000.0
        : lift.q > lift.max - .5
        ? 1000.0
        : 2400.0 * ((ticks - 250) / 500).clamp(.2, 1.0);
    lift.speed += f * dt / lift.mass;
    lift.clampStop();
  }
}
