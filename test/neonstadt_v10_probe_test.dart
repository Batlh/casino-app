// Probelauf Neonstadt V10 (Laufplan P2 R03) in der echten Engine.
// Alle Zeilen mit „V10|“ sind das Prüfprotokoll; die Erwartungen stehen jeweils am Ende eines Tests.
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/pinball/neonstadt_v10.dart';
import 'package:gluckspfennig/games/pinball/pinball_layout.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';

const dt = 1 / 120;
const spec = neonstadtV10Table;

/// Ziele: Name und Mitte (aus dem Laufplan).
const targetNames = {
  'L1': Pt(1.830, 7.200),
  'L2': Pt(2.235, 7.371),
  'L3': Pt(2.641, 7.543),
  'R1': Pt(7.420, 7.200),
  'R2': Pt(7.015, 7.371),
  'R3': Pt(6.609, 7.543),
};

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

/// Rampen-ID → Kürzel aus dem Laufplan.
const rampCode = {'links': 'L_A', 'links_innen': 'L_B', 'rechts_innen': 'R_B', 'rechts': 'R_A'};

/// Welcher Flipper welches Teil treffen soll (shot_origin im Laufplan).
const fromRight = {'L_A', 'L_B', 'L1', 'L2', 'L3'};
const fromLeft = {'R_A', 'R_B', 'R1', 'R2', 'R3'};

String f2(double v) => v.toStringAsFixed(2);

/// Gleicher Tisch ohne die zehn Rampenstützen (die einzigen unsichtbaren Wände).
TableSpec withoutSupports() => TableSpec(
      id: spec.id,
      name: spec.name,
      blurb: spec.blurb,
      theme: spec.theme,
      walls: [for (final w in spec.walls) if (w.visible) w],
      flippers: spec.flippers,
      bumpers: spec.bumpers,
      slings: spec.slings,
      lanes: spec.lanes,
      targets: spec.targets,
      saucers: spec.saucers,
      ramps: spec.ramps,
      missions: spec.missions,
      locksForMultiball: 99,
    );

TableSpec withCore(double ex, double ey) => TableSpec(
      id: spec.id,
      name: spec.name,
      blurb: spec.blurb,
      theme: spec.theme,
      walls: spec.walls,
      flippers: spec.flippers,
      bumpers: spec.bumpers,
      slings: spec.slings,
      lanes: spec.lanes,
      targets: spec.targets,
      saucers: [SaucerSpec('core', spec.saucers.first.x, spec.saucers.first.y, ex, ey, lock: true)],
      ramps: spec.ramps,
      missions: spec.missions,
      locksForMultiball: 99,
    );

/// Verfolgt eine Kugel nach einem Flipperschuss bis zum ersten zählenden Ereignis.
/// Ergebnis: Rampenkürzel, Zielname, CORE, AUS (Abfluss) oder NICHTS (zurück zu den Flippern ohne Treffer).
String follow(PinballTable t, double seconds, {double pressAt = 0, double hold = 0.4, required bool left, double start = 0}) {
  var time = start;
  var pressed = false;
  var released = false;
  var wentUp = false;
  for (var i = 0; i < seconds / dt; i++) {
    if (!pressed && time >= pressAt) {
      t.press(left: left, down: true);
      pressed = true;
    }
    if (pressed && !released && time >= pressAt + hold) {
      t.press(left: left, down: false);
      released = true;
    }
    t.step(dt);
    time += dt;
    final b = t.balls.isEmpty ? null : t.balls.first;
    if (b?.ramp != null) return rampCode[b!.ramp!.spec.id] ?? b.ramp!.spec.id;
    for (final e in t.events) {
      if (e.kind == PinballEventKind.saucer) return 'CORE';
      if (e.kind == PinballEventKind.target) return targetAt(e.x, e.y);
    }
    t.events.clear();
    final p = t.ball;
    if (p == null || t.ballInLane || (p.x > PinballTable.fieldRight && p.y > 15)) return 'AUS';
    if (p.y > 16.3) return 'AUS';
    if (pressed && p.y < 12.5) wentUp = true;
    final body = b?.body;
    if (wentUp && body != null && p.y > 13.8 && body.linearVelocity.y > 0) return 'NICHTS';
  }
  final p = t.ball;
  return 'LIEGT${p == null ? '' : ' (${f2(p.x)}, ${f2(p.y)})'}';
}

/// Kugel oben in die Rücklaufgasse setzen (wie eine Rampenausfahrt, 3 WE/s die Gasse hinab).
PinballTable inlaneFeed(bool left, {double speed = 3, double along = 0, int seed = 1, TableSpec? table}) {
  final t = PinballTable(rng: Random(seed), spec: table ?? spec);
  const lx = 1.15, ly = 11.4, ex = 2.994462, ey = 15.19;
  const len = 4.215;
  const ux = (ex - lx) / len, uy = (ey - ly) / len;
  final x0 = left ? lx + ux * along : 9.25 - lx - ux * along;
  final y0 = ly + uy * along;
  t.debugPlaceBall(x0, y0, (left ? ux : -ux) * speed, uy * speed);
  return t;
}

void report(String title, Map<String, double> windows, double total) {
  final parts = windows.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  print('V10|$title|${parts.map((e) => '${e.key} ${(e.value * 1000).round()} ms').join(', ')}|gesamt ${(total * 1000).round()} ms');
}

void trace(String title, PinballTable t, double seconds, {double? pressAt, bool left = true}) {
  final out = <String>[];
  var time = 0.0;
  for (var i = 0; i < seconds / dt; i++) {
    if (pressAt != null && (time - pressAt).abs() < dt / 2) t.press(left: left, down: true);
    if (pressAt != null && (time - pressAt - 0.4).abs() < dt / 2) t.press(left: left, down: false);
    t.step(dt);
    time += dt;
    final kinds = t.events.map((e) => e.kind.name).toSet();
    t.events.clear();
    if (i % 6 == 0 || kinds.isNotEmpty) {
      final p = t.ball;
      final b = t.balls.isEmpty ? null : t.balls.first;
      final v = b?.body?.linearVelocity;
      final fl = t.flippers.map((f) => f.angle.toStringAsFixed(2)).join('/');
      out.add('${time.toStringAsFixed(2)} ${p == null ? '-' : '(${f2(p.x)},${f2(p.y)})'} v ${v == null ? '-' : '(${f2(v.x)},${f2(v.y)})'} fl $fl ${kinds.join(',')}${t.ballInLane ? ' BAHN' : ''}');
    }
  }
  print('V10|Spur $title: ${out.join(' | ')}');
}

void main() {
  test('V10 Spuren zur Fehlersuche', () {
    trace('Gasse links ohne Druck', inlaneFeed(true), 2.5);
    trace('Gasse links Druck 0,5 s', inlaneFeed(true), 2.5, pressAt: 0.5);
    trace('Gasse links Druck 0,8 s', inlaneFeed(true), 2.5, pressAt: 0.8);
    final h = inlaneFeed(true);
    h.press(left: true, down: true);
    trace('Gasse links, Flipper gehalten', h, 3);
    final t2 = PinballTable(rng: Random(2), spec: spec);
    t2.charge = 0.5;
    t2.launch();
    trace('Abschuss 0.5', t2, 3);
  });

  for (final fixed in [false]) {
  final table = fixed ? withoutSupports() : spec;
  const tag = ' [R04]';
  test('V10 Schussfenster aus dem echten Flipper$tag', () {
    final hit = <String, Set<String>>{'L': {}, 'R': {}};
    for (final left in [true, false]) {
      final side = left ? 'L' : 'R';
      // 1) Kugel rollt die Rücklaufgasse herab, Flipper wird nach pressAt gedrückt
      final win = <String, double>{};
      const step = 0.005;
      for (var d = 0.0; d <= 1.6; d += step) {
        final t = inlaneFeed(left, table: table);
        final r = follow(t, d + 4, pressAt: d, left: left);
        win[r] = (win[r] ?? 0) + step;
        hit[side]!.add(r);
      }
      report('$tag Gasse→$side-Flipper (Druckzeitpunkt 0–1,6 s)', win, 1.6);

      // 2) Kugel liegt im Halt (Flipper oben), Loslassen, nach d erneut drücken
      final win2 = <String, double>{};
      for (var d = 0.0; d <= 0.6; d += step) {
        final t = inlaneFeed(left, table: table);
        t.press(left: left, down: true);
        for (var i = 0; i < 240; i++) {
          t.step(dt);
          t.events.clear();
        }
        t.press(left: left, down: false);
        final r = follow(t, d + 4, pressAt: d, left: left);
        win2[r] = (win2[r] ?? 0) + step;
        hit[side]!.add(r);
      }
      report('$tag Halt→Loslassen→$side-Flipper (0–0,6 s)', win2, 0.6);

      // 3) Gegenprobe mit Zufall: 240 Kugeln, Startpunkt, Tempo und Druckzeit gestreut
      final cnt = <String, int>{};
      for (var k = 0; k < 240; k++) {
        final rng = Random(5000 + k + (left ? 0 : 1000));
        final t = inlaneFeed(left, speed: 1.5 + rng.nextDouble() * 3, along: rng.nextDouble() * 1.2, seed: k, table: table);
        final r = follow(t, 5, pressAt: rng.nextDouble() * 1.4, hold: 0.15 + rng.nextDouble() * 0.4, left: left);
        cnt[r] = (cnt[r] ?? 0) + 1;
        hit[side]!.add(r);
      }
      final parts = cnt.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      print('V10|$tag Zufall 240→$side-Flipper|${parts.map((e) => '${e.key} ${e.value}').join(', ')}');
    }
    final missingRight = fromRight.difference(hit['R']!);
    final missingLeft = fromLeft.difference(hit['L']!);
    print('V10|$tag Fehlend vom rechten Flipper: ${missingRight.isEmpty ? '–' : missingRight.join(' ')}');
    print('V10|$tag Fehlend vom linken Flipper: ${missingLeft.isEmpty ? '–' : missingLeft.join(' ')}');
    print('V10|$tag Kern vom linken: ${hit['L']!.contains('CORE')}, vom rechten: ${hit['R']!.contains('CORE')}');
    expect(missingRight, isEmpty, reason: 'vom rechten Flipper nicht erreichbar');
    expect(missingLeft, isEmpty, reason: 'vom linken Flipper nicht erreichbar');
  });
  }

  test('V10 Halten: Kugel aus der Rücklaufgasse auf gehaltenem Flipper', () {
    var held = 0, n = 0;
    final out = <String>[];
    for (final left in [true, false]) {
      for (var k = 0; k < 40; k++) {
        final rng = Random(700 + k);
        final t = inlaneFeed(left, speed: 1.5 + rng.nextDouble() * 3, along: rng.nextDouble() * 1.2, seed: k);
        t.press(left: left, down: true);
        var lost = false;
        for (var i = 0; i < 4 / dt; i++) {
          t.step(dt);
          t.events.clear();
          final p = t.ball;
          if (p == null || t.ballInLane || p.y > 16.0) {
            lost = true;
            break;
          }
        }
        final p = t.ball;
        final calm = !lost && t.ballSpeed < 0.3;
        n++;
        if (calm) held++;
        if (out.length < 12 && !calm) out.add('${left ? 'L' : 'R'} $k: ${lost ? 'verloren' : 'rollt noch'}${p == null ? '' : ' (${f2(p.x)}, ${f2(p.y)})'}');
        // Loslassen: Kugel muss vom Flipper abrollen (keine Mulde)
        if (calm) {
          t.press(left: left, down: false);
          var gone = false;
          for (var i = 0; i < 3 / dt; i++) {
            t.step(dt);
            t.events.clear();
            final q = t.ball;
            if (q == null || t.ballInLane || q.y > 16.0) {
              gone = true;
              break;
            }
          }
          if (!gone) out.add('${left ? 'L' : 'R'} $k: nach Loslassen liegt sie bei (${f2(t.ball!.x)}, ${f2(t.ball!.y)})');
        }
      }
    }
    print('V10|Halten: $held von $n ruhig im Halt');
    for (final o in out) {
      print('V10|  $o');
    }
    expect(held / n, greaterThanOrEqualTo(0.95));
  });

  test('V10 Kernauswurf ≥ 95 % zum linken Flipper', () {
    String eject(double speed, double deg, {bool verbose = false}) {
      final a = deg * pi / 180;
      final t = PinballTable(rng: Random(1), spec: withCore(-sin(a) * speed, cos(a) * speed));
      t.debugPlaceBall(4.625, 6.34, 0, 0);
      var caught = false;
      var sling = false;
      var bumper = false;
      for (var i = 0; i < 6 / dt; i++) {
        t.step(dt);
        for (final e in t.events) {
          if (e.kind == PinballEventKind.saucer) caught = true;
          if (e.kind == PinballEventKind.sling) sling = true;
          if (e.kind == PinballEventKind.bumper) bumper = true;
        }
        t.events.clear();
        final b = t.balls.first;
        if (b.saucer != null) continue;
        final p = t.ball!;
        if (caught && p.y > 14.9) {
          final ok = !sling && !bumper && p.x > 2.85 && p.x < 4.25;
          return '${ok ? 'OK' : 'DANEBEN'} x ${f2(p.x)}${sling ? ' Schleuder' : ''}${bumper ? ' Pilz' : ''}';
        }
      }
      return caught ? 'HÄNGT' : 'NICHT GEFANGEN';
    }

    final grid = <String>[];
    var ok = 0, n = 0;
    for (final s in [0.9, 0.95, 1.0, 1.05, 1.1]) {
      for (final d in [-2.0, -1.0, 0.0, 1.0, 2.0]) {
        final r = eject(4 * s, 9.5 + d);
        n++;
        if (r.startsWith('OK')) ok++;
        grid.add('${(4 * s).toStringAsFixed(1)}/${(9.5 + d).toStringAsFixed(1)}°: $r');
      }
    }
    print('V10|Kern Raster 25: $ok OK');
    for (final g in grid) {
      print('V10|  $g');
    }
    var ok2 = 0;
    final miss = <String>[];
    for (var k = 0; k < 240; k++) {
      final rng = Random(9000 + k);
      final s = 4 * (0.9 + rng.nextDouble() * 0.2);
      final d = 9.5 + (rng.nextDouble() * 4 - 2);
      final r = eject(s, d);
      if (r.startsWith('OK')) {
        ok2++;
      } else if (miss.length < 12) {
        miss.add('${f2(s)}/${d.toStringAsFixed(1)}°: $r');
      }
    }
    print('V10|Kern Zufall 240 bei 9,5° (R04): $ok2 OK (${(ok2 / 2.4).toStringAsFixed(1)} %)');
    for (final nominal in [9.0, 10.0]) {
      var okN = 0;
      for (var k = 0; k < 240; k++) {
        final rng = Random(9000 + k);
        final r = eject(4 * (0.9 + rng.nextDouble() * 0.2), nominal + (rng.nextDouble() * 4 - 2));
        if (r.startsWith('OK')) okN++;
      }
      print('V10|Kern Zufall 240 bei Nennwinkel ${nominal.toStringAsFixed(1)}°: $okN OK (${(okN / 2.4).toStringAsFixed(1)} %)');
    }
    for (final m in miss) {
      print('V10|  daneben $m');
    }
    expect(ok2 / 240, greaterThanOrEqualTo(0.95));
    expect(ok / n, greaterThanOrEqualTo(0.95));
  });

  test('V10 Skill-Gassen je Abschussstärke und Pendelzeit der Pilze', () {
    final rows = <String>[];
    var maxBumper = 0.0;
    var stuckChannel = 0;
    for (var c = 0.15; c <= 1.0001; c += 0.025) {
      final t = PinballTable(rng: Random(2), spec: spec);
      t.charge = c;
      t.launch();
      String? lane;
      var inBumper = 0.0;
      var longest = 0.0;
      var top = 99.0;
      var still = 0.0;
      var back = false;
      for (var i = 0; i < 8 / dt; i++) {
        t.step(dt);
        for (final e in t.events) {
          if (e.kind == PinballEventKind.lane && lane == null) {
            lane = e.x < 4.3 ? 'G1' : (e.x < 5.0 ? 'G2' : 'G3');
          }
        }
        t.events.clear();
        final p = t.ball;
        if (p == null) break;
        top = min(top, p.y);
        if (t.ballInLane) {
          back = true;
          break;
        }
        final zone = p.y > 2.1 && p.y < 4.5 && p.x > 3.3 && p.x < 5.95;
        inBumper = zone ? inBumper + dt : 0;
        longest = max(longest, inBumper);
        if (p.y < 0.75 && p.x > 3.6 && t.ballSpeed < 0.3) {
          still += dt;
        } else {
          still = 0;
        }
        if (still > 1.5) {
          stuckChannel++;
          lane ??= 'HÄNGT im Kanal';
          break;
        }
      }
      maxBumper = max(maxBumper, longest);
      rows.add('${c.toStringAsFixed(3)}: ${lane ?? (back ? 'zurück in die Bahn' : 'keine Gasse')}, höchster Punkt y ${f2(top)}, Pilze ${f2(longest)} s');
    }
    print('V10|Skill-Gassen (Stärke: Ergebnis)');
    for (final r in rows) {
      print('V10|  $r');
    }
    print('V10|Längste Pilzzeit beim Abschuss: ${f2(maxBumper)} s');
    final notG3 = rows.where((r) => !r.contains(': G3')).length;
    print('V10|Stufen ohne G3: $notG3 von ${rows.length}');
    expect(notG3, 0);
    expect(stuckChannel, 0);
    expect(maxBumper, lessThan(2));
  });

  test('V10 schwacher Schuss wird nicht gefangen, starker schon', () {
    final out = <String>[];
    var bad = 0;
    for (final r in spec.ramps) {
      final mx = (r.a.x + r.b.x) / 2, my = (r.a.y + r.b.y) / 2;
      final d = sqrt(r.dx * r.dx + r.dy * r.dy);
      final ux = r.dx / d, uy = r.dy / d;
      for (final speed in [3.0, 4.5, 9.0]) {
        // 0,3 vor der Mündung, so dass die Kugel mit etwa diesem Tempo ankommt
        final t = PinballTable(rng: Random(3), spec: spec);
        t.debugPlaceBall(mx - ux * 0.3, my - uy * 0.3, ux * speed, uy * speed);
        var captured = false;
        var stuck = false;
        var still = 0.0;
        for (var i = 0; i < 4 / dt; i++) {
          t.step(dt);
          t.events.clear();
          if (t.balls.first.ramp != null) {
            captured = true;
            break;
          }
          final p = t.ball;
          if (p == null) break;
          still = t.ballSpeed < 0.25 ? still + dt : 0;
          if (still > 1.5) {
            stuck = true;
            break;
          }
        }
        final want = speed > 6;
        if (captured != want || stuck) bad++;
        out.add('${rampCode[r.id]} ${speed.toStringAsFixed(1)} WE/s: ${captured ? 'gefangen' : (stuck ? 'HÄNGT' : 'rollt zurück')}');
      }
    }
    for (final o in out) {
      print('V10|  $o');
    }
    expect(bad, 0);
  });

  for (final variant in [0]) {
  final spec = variant == 0 ? neonstadtV10Table : withoutSupports();
  final tag = const [' R04'][variant];
  test('V10 240 + 240 Starts ohne Hänger, Ausgassen und Ziele$tag', () {
    final stuck = <String>[];
    final escaped = <String>[];
    final counts = <String, int>{};
    final places = <String, int>{};
    var drains = 0, outlanes = 0, maxBumper = 0.0, longBumper = 0;
    for (final seeds in [List.generate(240, (i) => i), List.generate(240, (i) => 1000 + i)]) {
      for (final trial in seeds) {
        final rng = Random(trial);
        final t = PinballTable(rng: rng, spec: spec);
        t.charge = 0.2 + rng.nextDouble() * 0.8;
        t.launch();
        if (trial.isOdd) {
          for (var i = 0; i < 30; i++) {
            t.step(dt);
          }
          var x = 0.0, y = 0.0;
          do {
            x = 1.2 + rng.nextDouble() * 6.8;
            y = 5 + rng.nextDouble() * 4;
          } while ((x - 4.625) * (x - 4.625) + (y - 5.62) * (y - 5.62) < 0.8 * 0.8);
          t.debugPlaceBall(x, y, (rng.nextDouble() - 0.5) * 6, 0);
        }
        final mode = trial % 3;
        var hold = 0.0;
        var left = true;
        var slow = 0.0;
        var inBumper = 0.0;
        var lastX = 0.0;
        for (var i = 0; i < 12 / dt && !t.gameOver; i++) {
          final p = t.ball;
          if (p == null) break;
          if (mode != 0 && p.y > 14.2 && p.x > 2.2 && p.x < 7.0 && hold <= 0) {
            hold = mode == 1 ? 0.14 : 0.3;
            left = p.x < 4.625;
          }
          hold -= dt;
          t.leftPressed = hold > 0 && left;
          t.rightPressed = hold > 0 && !left;
          t.step(dt);
          for (final e in t.events) {
            final k = switch (e.kind) {
              PinballEventKind.ramp => 'Rampe ${e.text}',
              PinballEventKind.target => 'Ziel ${targetAt(e.x, e.y)}',
              PinballEventKind.saucer => 'Kern',
              PinballEventKind.lane => 'Gasse',
              _ => null,
            };
            if (k != null) counts[k] = (counts[k] ?? 0) + 1;
          }
          t.events.clear();
          if (t.ballInLane) {
            drains++;
            // Ausgasse: verloren links von 2,0 oder rechts von 7,25 auf Höhe 13–15
            if (lastX < 1.9 || lastX > 7.35) outlanes++;
            break;
          }
          final q = t.ball;
          if (q != null && q.y > 12.8 && q.y < 14.5) lastX = q.x;
          for (final b in t.balls) {
            final bp = b.pos;
            if (b.body != null && (bp.x < -0.1 || bp.x > PinballTable.width + 0.1 || bp.y < -0.1)) {
              escaped.add('Versuch $trial: (${f2(bp.x)}, ${f2(bp.y)})');
            }
          }
          if (q != null) {
            final zone = q.y > 2.1 && q.y < 4.5 && q.x > 3.3 && q.x < 5.95;
            inBumper = zone ? inBumper + dt : 0;
            if (inBumper > maxBumper) maxBumper = inBumper;
            if (inBumper > 2 && inBumper - dt <= 2) longBumper++;
          }
          final first = t.balls.isEmpty ? null : t.balls.first;
          final body = first?.body;
          if (body != null && t.ballSpeed < 0.25 && !t.leftPressed && !t.rightPressed && body.position.x < PinballTable.fieldRight) {
            slow += dt;
          } else {
            slow = 0;
          }
          if (slow > 1.5) {
            stuck.add('Versuch $trial Modus $mode: (${f2(p.x)}, ${f2(p.y)})');
            final key = '(${(p.x * 2).round() / 2}, ${(p.y * 2).round() / 2})';
            places[key] = (places[key] ?? 0) + 1;
            break;
          }
        }
      }
    }
    final parts = counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    print('V10|480 Starts$tag: verloren $drains (davon Ausgasse $outlanes), hängen ${stuck.length}, raus ${escaped.length}');
    print('V10|Hängerstellen$tag: ${places.entries.map((e) => '${e.key} ×${e.value}').join(', ')}');
    print('V10|Pilze: längste ${f2(maxBumper)} s, über 2 s: $longBumper');
    print('V10|Treffer: ${parts.map((e) => '${e.key} ${e.value}').join(', ')}');
    for (final s in [...stuck.take(20), ...escaped.take(10)]) {
      print('V10|  $s');
    }
    expect(escaped, isEmpty);
    expect(stuck, isEmpty);
  });
  }
}
