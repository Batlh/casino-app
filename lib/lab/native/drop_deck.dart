import 'dart:math' as m;

import 'spatial.dart';
import 'upper_join_r53.dart';
import 'drop_target_bank.dart';
import 'unified_mechanisms.dart';
import 'timeline_cycle_r76.dart';

/// Physical drive law identical to R71 DropDrive; command exposed only to the
/// R76 controller, because previous isolated DropBank owns a different table.
class DeckDropDrive extends DropDrive {
  bool raiseCommand = true;
  DeckDropDrive(V base) : super(base);
  @override
  void accelerate(double dt) {
    speed +=
        ((raiseCommand ? coilForce : -coilForce) - drag * speed) / mass * dt;
    clampStop();
    if (!speed.isFinite) throw StateError('drop target speed');
  }
}

class DeckTarget {
  final String id;
  final DeckDropDrive drive;
  final CoupledMeshRail rail;
  final double minX, maxX, minY, maxY;
  bool latched = false;
  DropPhase phase = DropPhase.up;
  DeckTarget._(
    this.id,
    this.drive,
    this.rail,
    this.minX,
    this.maxX,
    this.minY,
    this.maxY,
  );
  factory DeckTarget(
    JoinedUpper l,
    String id,
    double x,
    double y, {
    required bool towardY,
    double halfWidth = 8,
  }) {
    // Original slanted 12-triangle finite geometry. Rotate +/-90 degree
    // in the horizontal plane for the observed deck track. Vertical stroke unchanged.
    V map(V p) => towardY ? V(p.y, -p.x, p.z) : p;
    final d = DeckDropDrive(V(x, y, l.deckZ(x)));
    final fs = [
      for (final t in targetBox(id, halfWidth: halfWidth))
        Triangle(
          t.id,
          map(t.a),
          map(t.b),
          map(t.c),
          t.rebound,
          friction: t.friction,
          partId: t.partId,
        ),
    ];
    final r = CoupledMeshRail(Scene(10, fs), d);
    return DeckTarget._(
      id,
      d,
      r,
      towardY ? x - halfWidth - 1 : x - 2,
      towardY ? x + halfWidth + 1 : x + 4,
      towardY ? y - 4 : y - halfWidth - 1,
      towardY ? y + 2 : y + halfWidth + 1,
    );
  }
  bool blocked(Ball b, V predicted) {
    final ps = rail.shape.surfaces.expand((f) => [f.a, f.b, f.c]);
    final lo = drive.origin,
        hi = lo + drive.axis * drive.max,
        r = rail.shape.radius;
    bool intersects(double a, double b, double c, double d) =>
        m.min(a, b) <= d && m.max(a, b) >= c;
    return intersects(
          b.p.x,
          predicted.x,
          ps.map((p) => p.x).reduce(m.min) + lo.x - r,
          ps.map((p) => p.x).reduce(m.max) + hi.x + r,
        ) &&
        intersects(
          b.p.y,
          predicted.y,
          ps.map((p) => p.y).reduce(m.min) + lo.y - r,
          ps.map((p) => p.y).reduce(m.max) + hi.y + r,
        ) &&
        intersects(
          b.p.z,
          predicted.z,
          ps.map((p) => p.z).reduce(m.min) + lo.z - r,
          ps.map((p) => p.z).reduce(m.max) + hi.z + r,
        );
  }
}

/// Preserve original outer edges exactly; replace only one two-triangle
/// rectangular support strip per target by an eight-triangle ring.
List<Triangle> cutDeck(
  JoinedUpper l,
  List<Triangle> fs,
  List<DeckTarget> targets,
) {
  final replaced = <String>{}, newFaces = <Triangle>[];
  for (final t in targets) {
    final strips = [(-180.0, l.left), (l.left, l.right), (l.right, 50.0)];
    final i = strips.indexWhere(
      (s) => t.minX > s.$1 && t.maxX < s.$2 && t.minY > -120 && t.maxY < 120,
    );
    if (i < 0)
      throw ArgumentError('slot must lie inside one original high strip');
    final old = fs
        .where((f) => f.partId == 'high' && f.id.startsWith('high:$i:'))
        .toList();
    if (old.length != 2 || old.any((f) => !replaced.add(f.id)))
      throw ArgumentError('exact two faces / one target per strip');
    final (xmin, xmax) = strips[i];
    V p(double x, double y) => V(x, y, l.deckZ(x));
    final outer = [p(xmin, -120), p(xmax, -120), p(xmax, 120), p(xmin, 120)];
    final hole = [
      p(t.minX, t.minY),
      p(t.maxX, t.minY),
      p(t.maxX, t.maxY),
      p(t.minX, t.maxY),
    ];
    final r = old.first;
    for (var j = 0; j < 4; j++) {
      final k = (j + 1) % 4;
      newFaces.add(
        Triangle(
          'drop-slot:${t.id}:$j:a',
          outer[j],
          outer[k],
          hole[k],
          r.rebound,
          friction: r.friction,
          partId: 'high',
        ),
      );
      newFaces.add(
        Triangle(
          'drop-slot:${t.id}:$j:b',
          outer[j],
          hole[k],
          hole[j],
          r.rebound,
          friction: r.friction,
          partId: 'high',
        ),
      );
    }
  }
  return [...fs.where((f) => !replaced.contains(f.id)), ...newFaces];
}

class DeckBank {
  final TimelineMechanismTableR76Cycle table;
  final List<DeckTarget> targets;
  final int firstRail;
  int score = 0, completions = 0, resets = 0, blockedRequests = 0, aborts = 0;
  bool complete = false, resetting = false;
  final events = <Map<String, Object>>[];
  DeckBank(this.table, this.targets, this.firstRail);
  void event(String kind, {String? id, int? tick, double? time, V? p}) {
    events.add({
      'kind': kind,
      'tick': tick ?? table.tick,
      'time': time ?? table.time,
      'p': (p ?? table.ball.p).list,
      'score': score,
      if (id != null) 'target': id,
    });
  }

  bool blocked(V p) => targets.any((t) => t.blocked(table.ball, p));
  bool requestReset() {
    if (table.failed ||
        resetting ||
        !complete ||
        targets.any((t) => !t.drive.down))
      return false;
    if (blocked(table.ball.p)) {
      blockedRequests++;
      event('reset-blocked');
      return false;
    }
    resetting = true;
    for (final t in targets) {
      t.phase = DropPhase.raising;
      t.drive.raiseCommand = true;
    }
    event('reset-start');
    return true;
  }

  void abort() {
    resetting = false;
    aborts++;
    for (final t in targets) {
      t.phase = DropPhase.lowering;
      t.drive.raiseCommand = false;
    }
    event('reset-aborted');
  }

  void step(double dt) {
    if (resetting &&
        blocked(table.ball.p + (table.ball.v + table.gravity * dt) * dt))
      abort();
    table.step(dt);
    for (final e in table.lastFrame)
      for (var i = 0; i < targets.length; i++) {
        final t = targets[i];
        if (e.id != 'rail:${firstRail + i}:${t.id}') continue;
        if (resetting) {
          abort();
          continue;
        }
        if (t.phase != DropPhase.up || t.latched) continue;
        t.latched = true;
        t.phase = DropPhase.lowering;
        t.drive.raiseCommand = false;
        score += 100;
        event('hit', id: t.id, tick: e.tick, time: e.time, p: e.position);
      }
    for (final t in targets) {
      if (t.phase == DropPhase.lowering && t.drive.down) {
        t.phase = DropPhase.down;
        event('down', id: t.id);
      }
    }
    if (!complete && targets.every((t) => t.latched && t.drive.down)) {
      complete = true;
      completions++;
      score += 500;
      event('bank-complete');
    }
    if (resetting && targets.every((t) => t.drive.up)) {
      if (blocked(table.ball.p)) {
        abort();
        return;
      }
      resetting = false;
      complete = false;
      resets++;
      for (final t in targets) {
        t.latched = false;
        t.phase = DropPhase.up;
      }
      event('reset-complete');
    }
  }
}
