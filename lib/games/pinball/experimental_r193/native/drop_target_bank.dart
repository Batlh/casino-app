import 'dart:math' as m;

import 'spatial.dart';
import 'plunger.dart';
import 'unified_mechanisms.dart';
import 'mechanic_control.dart';
import 'timeline_r62.dart';

/// Synthetic virtual pinball lab values, not manufacturer specifications.
class DropDrive extends PinballPlunger {
  bool _raise = true;
  bool get raisingCommand => _raise;
  final double coilForce, drag;
  DropDrive(V base, {double stroke = 32, this.coilForce = 6000, this.drag = 15})
    : super(
        origin: base,
        axis: const V(0, 0, 1),
        mass: .2,
        radius: .01,
        min: 0,
        max: stroke,
        equilibrium: 0,
        spring: 0,
        damping: 0,
        restitution: 0,
        q: stroke,
      ) {
    if (!coilForce.isFinite || coilForce <= 0 || !drag.isFinite || drag <= 0)
      throw ArgumentError('drive');
  }
  @override
  void accelerate(double dt) {
    speed += ((_raise ? coilForce : -coilForce) - drag * speed) / mass * dt;
    clampStop();
    if (!speed.isFinite) throw StateError('drop target speed');
  }

  bool get down => q == min && speed == 0;
  bool get up => q == max && speed == 0;
}

List<Triangle> targetBox(String id, {double halfWidth = 12}) {
  final fs = <Triangle>[];
  void quad(String s, V a, V b, V c, V d) {
    fs.add(Triangle('$id:$s:a', a, b, c, 0, friction: 0, partId: id));
    fs.add(Triangle('$id:$s:b', a, c, d, 0, friction: 0, partId: id));
  }

  V p(double x, double y, double z) => V(x, y, z);
  final a = p(-1, -halfWidth, -30),
      b = p(-1, halfWidth, -30),
      c = p(1, halfWidth, -2),
      d = p(1, -halfWidth, -2);
  final e = p(1, -halfWidth, -30),
      f = p(1, halfWidth, -30),
      g = p(3, halfWidth, -2),
      h = p(3, -halfWidth, -2);
  quad('front', a, b, c, d);
  quad('back', e, h, g, f);
  quad('top', d, c, g, h);
  quad('bottom', a, e, f, b);
  quad('left', a, d, h, e);
  quad('right', b, f, g, c);
  return fs;
}

enum DropPhase { up, lowering, down, raising }

class DropTarget {
  final String id;
  final DropDrive drive;
  final CoupledMeshRail rail;
  bool _latched = false;
  bool get latched => _latched;
  DropPhase _phase = DropPhase.up;
  DropPhase get phase => _phase;
  late final V _minimum, _maximum;
  DropTarget._(this.id, this.drive, this.rail) {
    final points = rail.shape.surfaces.expand((f) => [f.a, f.b, f.c]).toList();
    final radius = rail.shape.radius,
        lo = drive.origin,
        hi = lo + drive.axis * drive.max;
    _minimum = V(
      points.map((p) => p.x).reduce(m.min) + lo.x - radius,
      points.map((p) => p.y).reduce(m.min) + lo.y - radius,
      points.map((p) => p.z).reduce(m.min) + lo.z - radius,
    );
    _maximum = V(
      points.map((p) => p.x).reduce(m.max) + hi.x + radius,
      points.map((p) => p.y).reduce(m.max) + hi.y + radius,
      points.map((p) => p.z).reduce(m.max) + hi.z + radius,
    );
  }
  factory DropTarget(
    String id,
    V base,
    double radius, {
    double halfWidth = 12,
    double coilForce = 6000,
    double drag = 15,
  }) {
    if (id.isEmpty ||
        id.contains(':') ||
        radius <= 0 ||
        !radius.isFinite ||
        halfWidth <= 0 ||
        !halfWidth.isFinite)
      throw ArgumentError('target');
    final drive = DropDrive(base, coilForce: coilForce, drag: drag);
    return DropTarget._(
      id,
      drive,
      CoupledMeshRail(
        Scene(radius, targetBox(id, halfWidth: halfWidth)),
        drive,
      ),
    );
  }

  /// Conservative swept-volume interlock: bounds of whole target travel
  /// inflated by one ball radius compared with ball segment AABB. False
  /// positives defer reset, never remove or relocate a ball.
  bool blocked(Ball ball, V predicted) {
    final min = _minimum, max = _maximum;
    bool overlaps(double a, double b, double c, double d) =>
        m.min(a, b) <= d && m.max(a, b) >= c;
    return overlaps(ball.p.x, predicted.x, min.x, max.x) &&
        overlaps(ball.p.y, predicted.y, min.y, max.y) &&
        overlaps(ball.p.z, predicted.z, min.z, max.z);
  }
}

class DropBank {
  final List<DropTarget> targets;
  final TimelineMechanismTableR62 table;
  final int hitPoints, bankPoints;
  int _score = 0,
      _completions = 0,
      _resets = 0,
      _blockedRequests = 0,
      _abortedResets = 0;
  bool _complete = false, _resetting = false;
  int get score => _score;
  int get completions => _completions;
  int get resets => _resets;
  int get blockedRequests => _blockedRequests;
  int get abortedResets => _abortedResets;
  bool get complete => _complete;
  bool get resetting => _resetting;
  final List<Map<String, Object>> _events = [];
  List<Map<String, Object>> get events => List.unmodifiable(_events);
  final List<int> _hits;
  List<int> get hits => List.unmodifiable(_hits);

  DropBank._(this.targets, this.table, this.hitPoints, this.bankPoints)
    : _hits = List.filled(targets.length, 0);
  factory DropBank(
    Scene scene,
    Ball ball,
    List<DropTarget> targets, {
    V gravity = const V(0, 0, -9810),
    int hitPoints = 100,
    int bankPoints = 500,
  }) {
    if (targets.isEmpty ||
        targets.length > 10 ||
        targets.map((t) => t.id).toSet().length != targets.length ||
        targets.any((t) => !t.drive.up || t.latched) ||
        hitPoints <= 0 ||
        bankPoints <= 0)
      throw ArgumentError('drop bank');
    final immutable = List<DropTarget>.unmodifiable(targets);
    final table = TimelineMechanismTableR62(
      scene,
      ball,
      MechanicControl([]),
      rails: immutable.map((t) => t.rail).toList(),
      gravity: gravity,
    );
    return DropBank._(immutable, table, hitPoints, bankPoints);
  }
  void _event(
    String kind, {
    String? id,
    int? tick,
    double? time,
    List<double>? position,
  }) {
    _events.add(
      Map.unmodifiable({
        'kind': kind,
        'tick': tick ?? table.tick,
        'time': time ?? table.time,
        'position': List<double>.unmodifiable(position ?? table.ball.p.list),
        'score': score,
        if (id != null) 'target': id,
      }),
    );
  }

  bool _obstructed(V predicted) =>
      targets.any((t) => t.blocked(table.ball, predicted));

  /// All targets must have physically reached down stops first.
  bool requestReset() {
    if (table.failed ||
        _resetting ||
        !_complete ||
        targets.any((t) => !t.drive.down))
      return false;
    if (_obstructed(table.ball.p)) {
      _blockedRequests++;
      _event('reset-blocked');
      return false;
    }
    _resetting = true;
    for (final t in targets) {
      t._phase = DropPhase.raising;
      t.drive._raise = true;
    }
    _event('reset-start');
    return true;
  }

  void _abort() {
    _resetting = false;
    _abortedResets++;
    for (final t in targets) {
      t.drive._raise = false;
      t._phase = DropPhase.lowering;
    }
    _event('reset-aborted');
  }

  void step(double dt) {
    if (table.failed) throw StateError('drop bank table failed');
    if (!dt.isFinite || dt <= 0 || dt > .002) throw ArgumentError('tick');
    if (_resetting &&
        _obstructed(table.ball.p + (table.ball.v + table.gravity * dt) * dt))
      _abort();
    table.step(dt); // only committed physical CCD contacts can affect score
    for (final e in table.lastFrame) {
      for (var i = 0; i < targets.length; i++) {
        final t = targets[i];
        if (e.id != 'rail:$i:${t.id}') continue;
        if (_resetting) {
          _abort();
          continue;
        }
        if (t._phase != DropPhase.up || t._latched) continue;
        t._latched = true;
        t._phase = DropPhase.lowering;
        t.drive._raise = false;
        _score += hitPoints;
        _hits[i]++;
        _event(
          'hit',
          id: t.id,
          tick: e.tick,
          time: e.time,
          position: e.position.list,
        );
      }
    }
    for (final t in targets) {
      if (t._phase == DropPhase.lowering && t.drive.down) {
        t._phase = DropPhase.down;
        _event('down', id: t.id);
      }
    }
    if (!_complete && targets.every((t) => t.latched && t.drive.down)) {
      _complete = true;
      _completions++;
      _score += bankPoints;
      _event('bank-complete');
    }
    if (_resetting && targets.every((t) => t.drive.up)) {
      // Atomic re-arm only after every actual rail reached the upper stop,
      // and a terminal clearance check prohibits re-arm touching the ball.
      if (_obstructed(table.ball.p)) {
        _abort();
        return;
      }
      _resetting = false;
      _complete = false;
      _resets++;
      for (final t in targets) {
        t._latched = false;
        t._phase = DropPhase.up;
      }
      _event('reset-complete');
    }
  }
}
