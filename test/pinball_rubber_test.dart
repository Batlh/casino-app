// Versuch Gummidämpfung (nur Testzweig): A/B über PinballTable.rubberMode 0/1/2
// auf allen 9 Bestandstischen und Neonstadt V10 (Kontrolle R05B-K). Protokollzeilen „GU|“.
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/pinball/neonstadt_v10.dart';
import 'package:gluckspfennig/games/pinball/pinball_layout.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';
import 'package:gluckspfennig/games/pinball/pinball_tables.dart';

const dt = 1 / 120;
const modes = {0: 'aus', 1: 'Gummi-Restitution', 2: 'Restitution+Reibung'};
const rampCode = {'links': 'L_A', 'links_innen': 'L_B', 'rechts_innen': 'R_B', 'rechts': 'R_A'};
const targetNames = {
  'L1': Pt(1.830, 7.200),
  'L2': Pt(2.235, 7.371),
  'L3': Pt(2.641, 7.543),
  'R1': Pt(7.420, 7.200),
  'R2': Pt(7.015, 7.371),
  'R3': Pt(6.609, 7.543),
};

String f2(double v) => v.toStringAsFixed(2);

String targetAt(double x, double y) {
  var best = '?';
  var bd = 1e9;
  targetNames.forEach((k, p) {
    final d = (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y);
    if (d < bd) {
      bd = d;
      best = k;
    }
  });
  return best;
}

TableSpec neon() {
  const base = neonstadtV10Table;
  final (pockets, bRamps) = neonV10BVariants['R05B-K']!;
  return TableSpec(
    id: base.id,
    name: base.name,
    blurb: base.blurb,
    theme: base.theme,
    walls: [for (final w in base.walls) if (!neonV10R04BPockets.contains(w)) w, ...pockets],
    flippers: base.flippers,
    bumpers: base.bumpers,
    slings: base.slings,
    lanes: base.lanes,
    targets: base.targets,
    saucers: base.saucers,
    ramps: [for (final r in base.ramps) bRamps.firstWhere((x) => x.id == r.id, orElse: () => r)],
    missions: base.missions,
    locksForMultiball: 99,
  );
}

/// Kugel ruhend in den Halt des angehobenen Flippers legen (für alle Modi gleich).
PinballTable cradle(TableSpec spec, int flipper, {int seed = 1}) {
  final t = PinballTable(rng: Random(seed), spec: spec);
  final f = spec.flippers[flipper];
  final sgn = f.left ? 1.0 : -1.0;
  final ux = sgn * cos(f.up), uy = sin(f.up);
  // Oberseite: Normale nach oben (y negativ)
  var nx = -uy, ny = ux;
  if (ny > 0) {
    nx = -nx;
    ny = -ny;
  }
  const along = 0.3;
  final x = f.pivot.x + ux * along + nx * (0.2 - 0.13 * along / f.length + 0.23);
  final y = f.pivot.y + uy * along + ny * (0.2 - 0.13 * along / f.length + 0.23);
  t.press(left: f.left, down: true);
  for (var i = 0; i < 12; i++) {
    t.step(dt);
  }
  t.debugPlaceBall(x, y, 0, 0);
  return t;
}

/// Ruhen lassen (Flipper oben), loslassen, nach [delay] drücken; Ergebnis und Abfluggeschwindigkeit.
(String, double, double) cradleShot(TableSpec spec, int flipper, double delay, {bool classify = false}) {
  final t = cradle(spec, flipper);
  final f = spec.flippers[flipper];
  for (var i = 0; i < 1.0 / dt; i++) {
    t.step(dt);
    t.events.clear();
  }
  final p0 = t.ball;
  if (p0 == null || t.ballInLane) return ('nicht gehalten', 0, 0);
  final restAlong = (p0.x - f.pivot.x) * (f.left ? 1 : -1);
  t.press(left: f.left, down: false);
  var time = 0.0;
  var pressed = false, released = false;
  var vmax = 0.0;
  var wentUp = false;
  for (var i = 0; i < (delay + 4) / dt; i++) {
    if (!pressed && time >= delay) {
      t.press(left: f.left, down: true);
      pressed = true;
    }
    if (pressed && !released && time >= delay + 0.35) {
      t.press(left: f.left, down: false);
      released = true;
    }
    t.step(dt);
    time += dt;
    final b = t.balls.first;
    final evs = [...t.events];
    t.events.clear();
    if (b.ramp != null) return (rampCode[b.ramp!.spec.id] ?? 'Rampe', vmax, restAlong);
    final v = b.body?.linearVelocity;
    if (pressed && v != null && time - delay < 0.25) vmax = max(vmax, v.length);
    if (!classify) {
      if (pressed && time - delay > 0.3) return ('', vmax, restAlong);
      continue;
    }
    for (final e in evs) {
      if (e.kind == PinballEventKind.saucer) return ('CORE', vmax, restAlong);
      if (e.kind == PinballEventKind.target) return (targetAt(e.x, e.y), vmax, restAlong);
    }
    final p = t.ball;
    if (p == null || t.ballInLane || p.y > 16.3) return ('AUS', vmax, restAlong);
    if (pressed && p.y < 12.5) wentUp = true;
    if (wentUp && v != null && p.y > 13.8 && v.y > 0) return ('NICHTS', vmax, restAlong);
  }
  return ('NICHTS', vmax, restAlong);
}

void main() {
  tearDown(() => PinballTable.rubberMode = 0);

  test('Gummi: Hänger, raus, Abfluss je Tisch und Modus (240 Starts)', () {
    final tables = [...pinballTables, neon()];
    for (final mode in modes.keys) {
      PinballTable.rubberMode = mode;
      for (final spec in tables) {
        var stuck = 0, escaped = 0, drains = 0, events = 0, ramps = 0;
        for (var trial = 0; trial < 240; trial++) {
          final rng = Random(trial);
          final t = PinballTable(rng: rng, spec: spec);
          t.charge = 0.2 + rng.nextDouble() * 0.8;
          t.launch();
          final m = trial % 3;
          var hold = 0.0, left = true, slow = 0.0;
          for (var i = 0; i < 12 / dt && !t.gameOver; i++) {
            final p = t.ball;
            if (p == null) break;
            if (m != 0 && p.y > 14.2 && p.x > 2.2 && p.x < 7.0 && hold <= 0) {
              hold = m == 1 ? 0.14 : 0.3;
              left = p.x < 4.625;
            }
            hold -= dt;
            t.leftPressed = hold > 0 && left;
            t.rightPressed = hold > 0 && !left;
            t.step(dt);
            for (final e in t.events) {
              events++;
              if (e.kind == PinballEventKind.ramp) ramps++;
            }
            t.events.clear();
            if (t.ballInLane) {
              drains++;
              break;
            }
            for (final b in t.balls) {
              final bp = b.pos;
              if (b.body != null && (bp.x < -0.1 || bp.x > PinballTable.width + 0.1 || bp.y < -0.1)) escaped++;
            }
            final body = t.balls.first.body;
            if (body != null && t.ballSpeed < 0.25 && !t.leftPressed && !t.rightPressed && body.position.x < PinballTable.fieldRight) {
              slow += dt;
            } else {
              slow = 0;
            }
            if (slow > 1.5) {
              stuck++;
              break;
            }
          }
        }
        print('GU|Lauf|${modes[mode]}|${spec.id}|Hänger $stuck|raus $escaped|verloren $drains|Ereignisse $events|Rampen $ramps');
      }
    }
  });

  test('Gummi: Schusskraft aus dem Halt je Tisch und Modus', () {
    final tables = [...pinballTables, neon()];
    for (final mode in modes.keys) {
      PinballTable.rubberMode = mode;
      for (final spec in tables) {
        final parts = <String>[];
        for (var fi = 0; fi < spec.flippers.length; fi++) {
          final speeds = <double>[];
          var notHeld = 0;
          var rest = 0.0;
          for (final d in [0.05, 0.10, 0.15, 0.20, 0.25, 0.30]) {
            final (r, v, a) = cradleShot(spec, fi, d);
            if (r == 'nicht gehalten') {
              notHeld++;
            } else {
              speeds.add(v);
              rest = a;
            }
          }
          final double mean = speeds.isEmpty ? 0.0 : speeds.reduce((a, b) => a + b) / speeds.length;
          parts.add('F$fi Ruhe bei ${f2(rest)} vor Achse, Abflug Ø ${f2(mean)} max ${f2(speeds.isEmpty ? 0.0 : speeds.reduce(max))}${notHeld > 0 ? ', $notHeld nicht gehalten' : ''}');
        }
        print('GU|Kraft|${modes[mode]}|${spec.id}|${parts.join(' | ')}');
      }
    }
  });

  test('Gummi: Neonstadt Halten aus der Rücklaufgasse und Schussfenster aus dem Halt', () {
    final spec = neon();
    for (final mode in modes.keys) {
      PinballTable.rubberMode = mode;
      // Halten (40 je Seite, wie im Probelauf)
      for (final left in [true, false]) {
        var held = 0;
        for (var k = 0; k < 40; k++) {
          final rng = Random(700 + k);
          final t = PinballTable(rng: Random(k), spec: spec);
          const lx = 1.15, ly = 11.4, ex = 2.994462, ey = 15.19, len = 4.215;
          const ux = (ex - lx) / len, uy = (ey - ly) / len;
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          t.debugPlaceBall(left ? lx + ux * along : 9.25 - lx - ux * along, ly + uy * along, (left ? ux : -ux) * speed, uy * speed);
          t.press(left: left, down: true);
          var ok = false;
          for (var i = 0; i < 4 / dt; i++) {
            t.step(dt);
            t.events.clear();
            final p = t.ball;
            if (p == null || t.ballInLane || p.y > 16.0) break;
            if (i > 3 / dt && t.ballSpeed < 0.3) {
              ok = true;
              break;
            }
          }
          if (ok) held++;
        }
        print('GU|Halten|${modes[mode]}|${left ? 'L' : 'R'}|$held von 40');
      }
      // Schussfenster aus dem Halt: loslassen, nach d drücken (0–0,6 s, 5 ms)
      for (var fi = 0; fi < 2; fi++) {
        final win = <String, int>{};
        final longest = <String, int>{};
        var last = '';
        var run = 0;
        for (var k = 0; k <= 120; k++) {
          final (r, _, _) = cradleShot(spec, fi, k * 0.005, classify: true);
          win[r] = (win[r] ?? 0) + 1;
          run = r == last ? run + 1 : 1;
          last = r;
          longest[r] = max(longest[r] ?? 0, run);
        }
        final e = win.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        print('GU|Haltschuss|${modes[mode]}|${fi == 0 ? 'L' : 'R'}|${e.map((x) => '${x.key} ${x.value * 5} ms (längstes ${longest[x.key]! * 5})').join(', ')}');
      }
    }
  });
}
