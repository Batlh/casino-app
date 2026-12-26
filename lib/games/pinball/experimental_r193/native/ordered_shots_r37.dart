import 'dart:math' as math;

import 'spatial.dart';
import 'timeline_mechanisms.dart';

/// Standalone laboratory rule adapter; no changes to physics or production rules.
/// Distances are millimetres and ticks are committed 1 ms physics ticks.
/// Scores, thresholds and windows are laboratory policy, not manufacturer data.
class ShotPolicy {
  static const entry = 145.0, middle = 100.0, exit = 49.0;
  final int maxAge, stallAge, rampPoints, bankPoints;
  ShotPolicy({
    this.maxAge = 250,
    this.stallAge = 50,
    this.rampPoints = 1000,
    this.bankPoints = 500,
  }) {
    if (maxAge < 3 || stallAge < 1 || rampPoints <= 0 || bankPoints <= 0) {
      throw ArgumentError('invalid lab policy');
    }
  }
  double expectedCenterZ(double x) {
    final slope = math.tan(10 * math.pi / 180);
    return (150 - x.clamp(50.0, 150.0)) * slope +
        (x >= 50 ? 10 * math.sqrt(1 + slope * slope) : 10);
  }

  bool corridor(V p) =>
      p.y.abs() <= 110 && (p.z - expectedCenterZ(p.x)).abs() <= 3;
  bool crosses(V from, V to, double plane) {
    if (!(from.x >= plane && to.x < plane)) return false;
    final u = (plane - from.x) / (to.x - from.x);
    return corridor(from + (to - from) * u);
  }
}

/// Synthetic callers supply evidence explicitly. Physical callers should use
/// PhysicalShotObserver, which binds the actual Ball reference and derives it.
class ShotSample {
  final String ballId;
  final int tick;
  final V position;
  final bool bankImpact, bankClear, drain;
  const ShotSample(
    this.ballId,
    this.tick,
    this.position, {
    this.bankImpact = false,
    this.bankClear = true,
    this.drain = false,
  });
}

class ShotAward {
  final String ballId, kind;
  final int tick, points;
  const ShotAward(this.ballId, this.kind, this.tick, this.points);
  List<Object> toJson() => [ballId, kind, tick, points];
}

class _BallState {
  int tick = 0;
  V previous;
  bool active = true, bankLatched = false;
  int? entryTick, progressTick;
  bool middleSeen = false;
  double? progressX;
  _BallState(this.previous);
  void cancel() {
    entryTick = progressTick = null;
    progressX = null;
    middleSeen = false;
  }
}

/// Pure rule view of owned ball identities, committed samples, and awards.
/// No synthetic replacement or transfer to a supposed trough: a drain merely
/// retires that identity. A separate, real inventory system is still required.
class OrderedShotLedger {
  final ShotPolicy policy;
  final Map<String, _BallState> _balls = {};
  final List<ShotAward> _awards = [];
  OrderedShotLedger([ShotPolicy? policy]) : policy = policy ?? ShotPolicy();
  int get count => _balls.length;
  int get active => _balls.values.where((b) => b.active).length;
  int get drained => count - active;
  int get score => _awards.fold(0, (v, a) => v + a.points);
  List<ShotAward> get awards => List.unmodifiable(_awards);

  void serve(String id, V initial) {
    if (id.isEmpty || !initial.finite || _balls.containsKey(id)) {
      throw StateError('invalid or previously used ball identity');
    }
    _balls[id] = _BallState(initial);
  }

  void accept(ShotSample s) {
    final b = _balls[s.ballId];
    // Validate before mutation. A duplicate/out-of-order/missing committed
    // sample cannot refresh a timer, award points, or change inventory.
    if (b == null ||
        !b.active ||
        s.tick != b.tick + 1 ||
        !s.position.finite ||
        (s.drain && s.bankImpact)) {
      throw StateError('invalid committed sample');
    }
    final from = b.previous, to = s.position;
    b.tick = s.tick;
    b.previous = to;
    if (s.drain) {
      b.cancel();
      b.active = false;
      return;
    }
    // A large discontinuity is not evidence of a traversed plane. Fail closed
    // for the shot; still let the direct physical bank impact be considered.
    final contiguous = (to - from).length <= 10;
    if (b.entryTick != null) {
      if (!contiguous ||
          to.x > from.x + .01 ||
          s.tick - b.entryTick! > policy.maxAge ||
          !policy.corridor(to) ||
          s.tick - b.progressTick! > policy.stallAge) {
        b.cancel();
      } else {
        // One millimetre of net upstream progress re-arms the progress timer.
        if (to.x <= b.progressX! - 1) {
          b.progressX = to.x;
          b.progressTick = s.tick;
        }
      }
    }
    if (contiguous && policy.crosses(from, to, ShotPolicy.entry)) {
      b.cancel();
      b.entryTick = b.progressTick = s.tick;
      b.progressX = to.x;
    }
    if (b.entryTick != null && policy.crosses(from, to, ShotPolicy.middle)) {
      b.middleSeen = true;
    }
    if (b.entryTick != null && policy.crosses(from, to, ShotPolicy.exit)) {
      if (b.middleSeen) {
        _awards.add(
          ShotAward(s.ballId, 'ordered-ramp', s.tick, policy.rampPoints),
        );
      }
      b.cancel();
    }

    // A contact episode is latched across ticks, not just a fixed time
    // cooldown. The next award is permitted only after a proven separation.
    if (s.bankImpact && !b.bankLatched && contiguous) {
      _awards.add(
        ShotAward(s.ballId, 'bank-episode', s.tick, policy.bankPoints),
      );
      b.bankLatched = true;
    } else if (s.bankImpact) {
      b.bankLatched = true;
    }
    // A frame containing many impacts can cause at most one award. Clear at
    // end of frame permits a genuinely distinct later contact.
    if (s.bankClear) b.bankLatched = false;
  }
}

/// Real R36/R34/R31 single-ball observer. It steps the existing physics,
/// consumes only accepted frame events, and never writes ball pose/forces.
/// Ball center clearing every bank triangle by >0.25 mm beyond the radius
/// is evidence of release at the sampled boundary (conservative for intra-tick
/// separation/reentry). No claimed sensor switch installed in physical table.
class PhysicalShotObserver {
  final TimelineMechanismTable table;
  final OrderedShotLedger ledger;
  final String id;
  final Ball _ball;
  final List<Triangle> _bank;
  PhysicalShotObserver(this.table, this.ledger, this.id)
    : _ball = table.ball,
      _bank = table.scene.surfaces
          .where((s) => s.partId == 'upper-bank')
          .toList() {
    if (table.tick != 0 || table.failed || table.drained || _bank.isEmpty) {
      throw StateError('fresh supported lab required');
    }
    ledger.serve(id, table.ball.p);
  }
  void step() {
    if (!identical(_ball, table.ball) || table.failed || table.drained) {
      throw StateError('ball or table terminal');
    }
    // Throwing step publishes no sample, hence no award from a failed tick.
    table.step(.001);
    if (!identical(_ball, table.ball) ||
        table.failed ||
        !table.ball.p.finite ||
        !table.ball.v.finite ||
        !table.ball.omega.finite ||
        table.maxImpactEnergyGain >= 1e-7) {
      throw StateError('invalid physics continuity');
    }
    final events = table.lastFrame;
    for (var i = 0; i < events.length; i++) {
      if (events[i].tick != table.tick ||
          events[i].ordinal != i ||
          (i > 0 && events[i].time < events[i - 1].time)) {
        throw StateError('invalid physics event frame');
      }
    }
    final drain = events.where((e) => e.id == 'drain').toList();
    if (drain.length != (table.drained ? 1 : 0) ||
        (drain.isNotEmpty && !identical(events.last, drain.single))) {
      throw StateError('inconsistent drain evidence');
    }
    final p = _ball.p;
    if (!table.drained &&
        (p.x < -180 ||
            p.x > 520 ||
            p.y.abs() > 135 ||
            (table.drain != null && p.z < table.drain!.z))) {
      throw StateError('out of lab bounds');
    }
    ledger.accept(
      ShotSample(
        id,
        table.tick,
        p,
        bankImpact: events.any((e) => e.id == 'mesh:upper-bank'),
        bankClear: _bank.every(
          (f) => (p - f.closest(p)).length > table.scene.radius + .25,
        ),
        drain: table.drained,
      ),
    );
  }
}
