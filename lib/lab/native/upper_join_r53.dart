import 'dart:math' as m;

import 'curve_resolution_r51.dart';
import 'grade_layout_r44.dart';
import 'integrated_lab.dart';
import 'spatial.dart';
import 'timeline_mechanisms.dart';
import 'player_pull_r47.dart';
import 'plunger.dart';
import 'hinge.dart';
import 'mechanic_control.dart';
import 'table_geometry_gate.dart';

/// One virtual ball, one event clock, external shooter lane to upper deck.
class JoinedUpper {
  final lane = ResolvedCurve(spacing: 10, bend: .005);
  final g = GradedUpper(IntegratedLab(drive: 3000000, travel: .35), 2);
  final double entryX, bridgeLength;
  JoinedUpper({this.entryX = -45, this.bridgeLength = 30});
  V get origin => lane.point(220, 0, 0);
  V get cross => lane.point(220, 15, 0) - lane.point(220, -15, 0);
  double get theta => -m.atan2(cross.y, cross.x);
  V rotate(V p) => V(
    m.cos(theta) * p.x - m.sin(theta) * p.y,
    m.sin(theta) * p.x + m.cos(theta) * p.y,
    p.z,
  );
  double deckZ(double x) => g.height + g.grade * (50 - x);
  V get target =>
      V(entryX, 120 + bridgeLength, deckZ(entryX) + bridgeLength * .04);
  V map(V p) => target + rotate(p - origin);
  V endpoint(double lateral, double height) =>
      map(lane.point(220, lateral, height));
  double get left => m.min(endpoint(-15, 0).x, endpoint(15, 0).x);
  double get right => m.max(endpoint(-15, 0).x, endpoint(15, 0).x);
  V seam(double x, double h) => V(x, 120, deckZ(x) + h);
  List<Triangle> faces(TimelineMechanismTable t) {
    final fs = <Triangle>[];
    void quad(String id, V a, V b, V c, V d, double e, double mu) {
      fs.add(Triangle('$id-a', a, b, c, e, friction: mu, partId: id));
      fs.add(Triangle('$id-b', a, c, d, e, friction: mu, partId: id));
    }

    for (final f in t.scene.surfaces) {
      if (f.partId == 'upper-north' || f.partId == 'high') continue;
      fs.add(f);
    }
    // Replace only the upper north wall opening and triangulate the same deck
    // plane so the connector and deck have a literally shared seam.
    for (final (a, b, i) in [
      (-180.0, left, 0),
      (left, right, 1),
      (right, 50.0, 2),
    ]) {
      quad(
        'high',
        V(a, -120, deckZ(a)),
        V(b, -120, deckZ(b)),
        seam(b, 0),
        seam(a, 0),
        0,
        .02,
      );
      // Unique triangle IDs even though support partId high is retained.
      final n = fs.length;
      for (var j = n - 2; j < n; j++) {
        final f = fs[j];
        fs[j] = Triangle(
          'high:$i:$j',
          f.a,
          f.b,
          f.c,
          f.rebound,
          friction: f.friction,
          partId: 'high',
        );
      }
      if (i != 1)
        quad(
          'upper-north:$i',
          seam(a, 0),
          seam(b, 0),
          seam(b, 40),
          seam(a, 40),
          .5,
          0,
        );
    }
    for (final f in lane.faces)
      fs.add(
        Triangle(
          'shooter:${f.id}',
          map(f.a),
          map(f.b),
          map(f.c),
          f.rebound,
          friction: f.friction,
          partId: 'shooter:${f.partId}',
        ),
      );
    final a = endpoint(-15, 0), b = endpoint(15, 0);
    quad('join-floor', a, seam(a.x, 0), seam(b.x, 0), b, 0, .3);
    for (final y in [-15.0, 15.0]) {
      final p = endpoint(y, 0), q = seam(p.x, 0);
      quad(
        'join-wall:$y',
        p,
        q,
        q + const V(0, 0, 25),
        endpoint(y, 25),
        .2,
        .1,
      );
    }
    return fs;
  }

  TimelineMechanismTable raw({
    int release = 2000,
    double spawnX = 20,
    double spawnY = 0,
    int selected = -1,
    int first = 100000,
  }) {
    final t = g.raw(selected: -1),
        s = lane.raw(release: release, spawnX: spawnX, spawnY: spawnY),
        old = s.plungers.single;
    final p = PlayerPlunger(
      PinballPlunger(
        origin: map(old.origin),
        axis: rotate(old.axis),
        mass: old.mass,
        radius: old.radius,
        min: old.min,
        max: old.max,
        equilibrium: old.equilibrium,
        spring: old.spring,
        damping: old.damping,
        restitution: old.restitution,
        q: old.q,
      ),
    );
    return TimelineMechanismTable(
      Scene(10, faces(t)),
      Ball(map(s.ball.p), rotate(s.ball.v), mass: s.ball.mass),
      JoinedInput(release, selected, first),
      rails: t.rails,
      hinges: t.hinges,
      plungers: [p],
      gravity: t.gravity,
      drain: t.drain,
    );
  }

  List<RouteContract> get routes {
    final all = <RouteContract>[...g.routes];
    for (final r in lane.routes)
      all.add(
        RouteContract(
          'shooter:${r.id}',
          r.centers.map(map).toList(),
          [
            for (final parts in r.supportParts)
              parts.map((p) => 'shooter:$p').toSet(),
          ],
          maxGrade: r.maxGrade,
          maxTurn: r.maxTurn,
          ramp: r.ramp,
        ),
      );
    final h = const V(0, 0, 10.12);
    final mid = (endpoint(-15, 0) + seam(endpoint(15, 0).x, 0)) * .5 + h;
    all.add(
      RouteContract(
        'connector',
        [
          map(lane.point(200, 0, 0)) + h,
          map(lane.point(210, 0, 0)) + h,
          target + h,
          mid,
          seam(entryX, 10.12),
          V(entryX, 100, deckZ(entryX) + 10.12),
        ],
        [
          {
            'shooter:curve-floor:15',
            'shooter:curve-floor:16',
            'shooter:curve-floor:17',
          },
          {'shooter:curve-floor:16', 'shooter:curve-floor:17', 'join-floor'},
          {'shooter:curve-floor:17', 'join-floor', 'high'},
          {'join-floor', 'high'},
          {'join-floor', 'high'},
        ],
      ),
    );
    return all;
  }
}

class JoinedInput extends MechanicControl {
  final int release, selected, first;
  JoinedInput(this.release, this.selected, this.first)
    : super([
        PulseBinding(
          sensor: 'mesh:pop-switch',
          mechanism: 1,
          linear: true,
          duration: .03,
          cooldown: .2,
          force: 1800,
        ),
      ]);
  @override
  void beginTick(
    double time,
    double dt,
    List<Flipper> hinges,
    List<PinballPlunger> linear,
  ) {
    super.beginTick(time, dt, hinges, linear);
    final tick = (time * 1000).round();
    (linear.first as PlayerPlunger).pullForce = tick < release ? 2500 : 0;
    for (var i = 0; i < hinges.length; i++) {
      hinges[i].energized = i == selected && tick >= first && tick < first + 20;
    }
  }
}
