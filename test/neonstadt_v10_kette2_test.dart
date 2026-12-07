// Neonstadt V10 Kettenversuch Stufe 2 (Cortana R13A_O4_ENGINE_VERSUCH): R19-Messungen für A R13A+O4 (bisherige Engine),
// B R13A+O4 (glatte Kette, PinballTable.debugSmoothChains) und R17A (bisherige Engine, Referenz), zusätzlich alte Saaten Random(700+k).
// Keine neue Geometrie, keine Schwellenänderung. Arme wie R18: R13A+DachO4 (Basis), R18A/B/C, R17A.
// Vorab festgelegt (vor dem ersten Lauf, keine nachträgliche Auswahl):
//  - Saaten: Random(1700+k), k 0–399, je Seite (800 Starts je Arm). Bisher benutzt: Random(700+k), k 0–399
//    (H7/X14/N14/PT) → disjunkt. Startverteilung unverändert: Tempo 1,5 + 3·U, Versatz 1,2·U.
//  - Raster: Tempo 1,25–7,25 in 0,25, Versatz 0,15/0,45/0,75/1,05 (bisher 1,5–7,0 in 0,5 × 0,0/0,6/1,2).
//  - Rampen: Austritt 2,25/2,75/3,25/3,75 (bisher 2,5/3,0/3,5) × Winkel −4/−2/0/+2/+4° × Ort −0,05/0/+0,05 quer.
//  - Echte Flipperschüsse: je Seite die erste neue Saat (k aufsteigend), die in ALLEN Armen bis 4 s hält;
//    Schuss aus dem Halt, Verzögerung 0–1,4 s in 5 ms; fährt die Kugel eine Rampe, läuft dieselbe Kugel weiter
//    (kein Teleport), am Rampenende hält der Spieler den Rückkehrflipper.
//  - Halt: wie bisher (0,5 s < 0,3 WE/s), „H“ = bis 4 s, „h“ = 4–12 s.
//  - P19-Kontakt: Schritte, in denen die Kugel im selben Schritt die beiden an P19 anliegenden Segmente der
//    Außenführung berührt (Seg18 = P18–P19, Seg19 = P19–P20), Summe und längste zusammenhängende Dauer.
// Zeilen: Y19 (Saaten), G19 (Raster), RP19 (Rampenstörungen), SH19 (echte Schüsse), C19 (P19 je Arm).
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:gluckspfennig/games/pinball/pinball_layout.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';

import 'package:gluckspfennig/games/pinball/neonstadt_v10.dart';

import 'neonstadt_v10_r07_test.dart' as r07;

const arms = ['R13A+DachO4', 'R13AKette+DachO4', 'R17A+DachO4'];

const dt = 1 / 120;

/// Kontakt an der Ecke P19 der Außenführung (beide Seiten), schrittweise.
class CornerLog {
  CornerLog(List<WallSpec> guides) {
    for (final left in [true, false]) {
      final target = left ? const Pt(2.789, 14.873) : const Pt(6.461, 14.873);
      for (final g in guides) {
        if (g.bounce != 0.3) continue;
        for (var i = 1; i + 1 < g.points.length; i++) {
          final p = g.points[i];
          if ((p.x - target.x).abs() < 0.02 && (p.y - target.y).abs() < 0.02) {
            seg[left] = ((g.points[i - 1], p), (p, g.points[i + 1]));
          }
        }
      }
      if (seg[left] == null) throw StateError('P19 nicht gefunden (${left ? 'L' : 'R'})');
    }
  }
  final seg = <bool, ((Pt, Pt), (Pt, Pt))>{};
  final touched = <int, Set<String>>{};

  static bool _same(Vector2 v1, Vector2 v2, (Pt, Pt) s) {
    bool eq(Vector2 v, Pt p) => (v.x - p.x).abs() < 1e-4 && (v.y - p.y).abs() < 1e-4;
    return (eq(v1, s.$1) && eq(v2, s.$2)) || (eq(v1, s.$2) && eq(v2, s.$1));
  }

  void onContact(Contact c, int step) {
    final Fixture edge;
    if (c.fixtureA.shape is EdgeShape) {
      edge = c.fixtureA;
    } else if (c.fixtureB.shape is EdgeShape) {
      edge = c.fixtureB;
    } else {
      return;
    }
    final e = edge.shape as EdgeShape;
    for (final left in [true, false]) {
      final (s18, s19) = seg[left]!;
      final side = left ? 'L' : 'R';
      if (_same(e.vertex1, e.vertex2, s18)) (touched[step] ??= {}).add('${side}18');
      if (_same(e.vertex1, e.vertex2, s19)) (touched[step] ??= {}).add('${side}19');
    }
  }

  /// (Schritte, längste zusammenhängende Schrittzahl) je Seite für die laufende Messung; setzt zurück.
  Map<String, (int, int)> take() {
    final out = <String, (int, int)>{};
    for (final side in ['L', 'R']) {
      final both = [for (final e in touched.entries) if (e.value.contains('${side}18') && e.value.contains('${side}19')) e.key]..sort();
      var longest = 0, run = 0, prev = -10;
      for (final s in both) {
        run = s == prev + 1 ? run + 1 : 1;
        prev = s;
        longest = max(longest, run);
      }
      out[side] = (both.length, longest);
    }
    touched.clear();
    return out;
  }
}

CornerLog? corner;

String f3(double? v) => v == null ? '' : v.toStringAsFixed(3);
String f4(double? v) => v == null ? '' : v.toStringAsFixed(4);
String mark(r07.HoldResult r) => r.held && r.heldAt <= 4.0 ? 'H' : r.held ? 'h' : '-';

/// Halt mit P19-Messung (12 s Beobachtung wie X14).
(r07.HoldResult, Map<String, (int, int)>) holdC(PinballTable t, bool left, String name) {
  corner!.take();
  final r = r07.hold(t, left, r07.guidesOf(name), seconds: 12);
  return (r, corner!.take());
}

void main() {
  setUpAll(() {
    PinballTable.debugContact = (t, c, i) {
      r07.current?.onContact(t, c, i);
      final rec = r07.current;
      if (rec != null && corner != null) corner!.onContact(c, (rec.time / dt).round());
    };
    r07.variantsR07['R13AKette+DachO4'] = (neonV10KontrolleGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]);
  });
  tearDownAll(() {
    PinballTable.debugContact = null;
    PinballTable.debugSmoothChains = false;
  });

  test('R19 neue Saaten Random(1700+k), k 0–399 je Seite, 12 s', () {
    for (final name in arms) {
      PinballTable.debugSmoothChains = name.contains('Kette');
      final spec = r07.variant(name);
      corner = CornerLog(r07.guidesOf(name));
      final sum = <String, List<int>>{'L': [0, 0], 'R': [0, 0]};
      for (final left in [true, false]) {
        for (var k = 0; k < 400; k++) {
          final rng = Random(1700 + k);
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          final t = r07.inlaneFeed(spec, left, speed, along, 1700 + k);
          final (r, c) = holdC(t, left, name);
          final s = left ? 'L' : 'R';
          final (n, lg) = c[s]!;
          sum[s]![0] += n;
          sum[s]![1] = max(sum[s]![1], lg);
          print('Y19|$name;$s;$k;${f4(speed)};${f4(along)};${mark(r)};${r.held ? f3(r.heldAt) : ''};${f3(r.arrival)};'
              '${r.inner ? 'ja' : 'nein'};$n;$lg;${r.outcome}');
        }
      }
      print('C19|Saaten|$name|L ${f3(sum['L']![0] * dt)} s (längste ${f3(sum['L']![1] * dt)} s)|R ${f3(sum['R']![0] * dt)} s (längste ${f3(sum['R']![1] * dt)} s)');
    }
    corner = null;
  });

  test('Alte Saaten Random(700+k), k 0–399 je Seite, 12 s (wie X14)', () {
    for (final name in arms) {
      PinballTable.debugSmoothChains = name.contains('Kette');
      final spec = r07.variant(name);
      corner = CornerLog(r07.guidesOf(name));
      final sum = <String, List<int>>{'L': [0, 0], 'R': [0, 0]};
      for (final left in [true, false]) {
        for (var k = 0; k < 400; k++) {
          final rng = Random(700 + k);
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          final t = r07.inlaneFeed(spec, left, speed, along, k);
          final (r, c) = holdC(t, left, name);
          final s = left ? 'L' : 'R';
          final (n, lg) = c[s]!;
          sum[s]![0] += n;
          sum[s]![1] = max(sum[s]![1], lg);
          print('Y07|$name;$s;$k;${f4(speed)};${f4(along)};${mark(r)};${r.held ? f3(r.heldAt) : ''};${f3(r.arrival)};'
              '${r.inner ? 'ja' : 'nein'};$n;$lg;${r.outcome}');
        }
      }
      print('C19|Saaten700|$name|L ${f3(sum['L']![0] * dt)} s (längste ${f3(sum['L']![1] * dt)} s)|R ${f3(sum['R']![0] * dt)} s (längste ${f3(sum['R']![1] * dt)} s)');
    }
    corner = null;
  });

  test('R19 Raster Tempo 1,25–7,25 × Versatz 0,15–1,05, 12 s', () {
    for (final name in arms) {
      PinballTable.debugSmoothChains = name.contains('Kette');
      final spec = r07.variant(name);
      corner = CornerLog(r07.guidesOf(name));
      final sum = <String, List<int>>{'L': [0, 0], 'R': [0, 0]};
      for (final left in [true, false]) {
        for (final along in [0.15, 0.45, 0.75, 1.05]) {
          for (var i = 0; i <= 24; i++) {
            final v = 1.25 + i * 0.25;
            final t = r07.inlaneFeed(spec, left, v, along, 1);
            final (r, c) = holdC(t, left, name);
            final s = left ? 'L' : 'R';
            final (n, lg) = c[s]!;
            sum[s]![0] += n;
            sum[s]![1] = max(sum[s]![1], lg);
            print('G19|$name;$s;${v.toStringAsFixed(2)};${along.toStringAsFixed(2)};${mark(r)};${r.held ? f3(r.heldAt) : ''};'
                '${f3(r.arrival)};${r.inner ? 'ja' : 'nein'};$n;$lg;${r.outcome}');
          }
        }
      }
      print('C19|Raster|$name|L ${f3(sum['L']![0] * dt)} s (längste ${f3(sum['L']![1] * dt)} s)|R ${f3(sum['R']![0] * dt)} s (längste ${f3(sum['R']![1] * dt)} s)');
    }
    corner = null;
  });

  test('Standard-Rampentests: Austritt 2,5/3,0/3,5 je Rampe (wie R13)', () {
    for (final name in arms) {
      PinballTable.debugSmoothChains = name.contains('Kette');
      final base0 = r07.variant(name);
      for (final r0 in base0.ramps) {
        final left = r0.id == 'links' || r0.id == 'links_innen';
        for (final ex in [2.5, 3.0, 3.5]) {
          final v0 = sqrt(r0.vx * r0.vx + r0.vy * r0.vy);
          final r = RampSpec(r0.id, r0.a, r0.b, r0.dx, r0.dy, r0.path, r0.vx / v0 * ex, r0.vy / v0 * ex, points: r0.points, minSpeed: r0.minSpeed, name: r0.name);
          final spec = TableSpec(id: base0.id, name: base0.name, blurb: base0.blurb, theme: base0.theme, walls: base0.walls,
              flippers: base0.flippers, bumpers: base0.bumpers, slings: base0.slings, lanes: base0.lanes, targets: base0.targets,
              saucers: base0.saucers, ramps: [for (final x in base0.ramps) x.id == r.id ? r : x], missions: base0.missions, locksForMultiball: 99);
          final t = PinballTable(rng: Random(4), spec: spec);
          final mx = (r.a.x + r.b.x) / 2, my = (r.a.y + r.b.y) / 2;
          final d = sqrt(r.dx * r.dx + r.dy * r.dy);
          t.debugPlaceBall(mx - r.dx / d * 0.3, my - r.dy / d * 0.3, r.dx / d * 12, r.dy / d * 12);
          var rode = false;
          for (var i = 0; i < 6 / dt; i++) {
            t.step(dt);
            t.events.clear();
            if (t.balls.first.ramp != null) rode = true;
            if (rode && t.balls.first.ramp == null) break;
          }
          if (!rode) {
            print('ST|$name;${r07.rampCode[r0.id]};${ex.toStringAsFixed(1)};kein Fang;;');
            continue;
          }
          final res = r07.hold(t, left, r07.guidesOf(name), seconds: 12);
          print('ST|$name;${r07.rampCode[r0.id]};${ex.toStringAsFixed(1)};${mark(res)};${f3(res.arrival)};${res.outcome}');
        }
      }
    }
    PinballTable.debugSmoothChains = false;
  });

  test('R19 Rampenrückläufe mit Störung von Austrittstempo, -winkel und -ort', () {
    for (final name in arms) {
      PinballTable.debugSmoothChains = name.contains('Kette');
      final base0 = r07.variant(name);
      corner = CornerLog(r07.guidesOf(name));
      for (final r0 in base0.ramps) {
        final left = r0.id == 'links' || r0.id == 'links_innen';
        var held = 0, n = 0;
        for (final ex in [2.25, 2.75, 3.25, 3.75]) {
          for (final ang in [-4.0, -2.0, 0.0, 2.0, 4.0]) {
            for (final off in [-0.05, 0.0, 0.05]) {
              final v0 = sqrt(r0.vx * r0.vx + r0.vy * r0.vy);
              final ux = r0.vx / v0, uy = r0.vy / v0;
              final a = ang * pi / 180;
              final vx = (ux * cos(a) - uy * sin(a)) * ex, vy = (ux * sin(a) + uy * cos(a)) * ex;
              final last = r0.path.last;
              final path = [...r0.path.sublist(0, r0.path.length - 1), Pt(last.x - uy * off, last.y + ux * off)];
              final r = RampSpec(r0.id, r0.a, r0.b, r0.dx, r0.dy, path, vx, vy, points: r0.points, minSpeed: r0.minSpeed, name: r0.name);
              final spec = TableSpec(id: base0.id, name: base0.name, blurb: base0.blurb, theme: base0.theme, walls: base0.walls,
                  flippers: base0.flippers, bumpers: base0.bumpers, slings: base0.slings, lanes: base0.lanes, targets: base0.targets,
                  saucers: base0.saucers, ramps: [for (final x in base0.ramps) x.id == r.id ? r : x], missions: base0.missions,
                  locksForMultiball: 99);
              final t = PinballTable(rng: Random(4), spec: spec);
              final mx = (r.a.x + r.b.x) / 2, my = (r.a.y + r.b.y) / 2;
              final d = sqrt(r.dx * r.dx + r.dy * r.dy);
              t.debugPlaceBall(mx - r.dx / d * 0.3, my - r.dy / d * 0.3, r.dx / d * 12, r.dy / d * 12);
              var rode = false;
              for (var i = 0; i < 6 / dt; i++) {
                t.step(dt);
                t.events.clear();
                if (t.balls.first.ramp != null) rode = true;
                if (rode && t.balls.first.ramp == null) break;
              }
              n++;
              if (!rode) {
                print('RP19|$name;${r07.rampCode[r0.id]};${ex.toStringAsFixed(2)};${ang.toStringAsFixed(0)};${off.toStringAsFixed(2)};kein Fang;;;;;');
                continue;
              }
              final (res, c) = holdC(t, left, name);
              if (res.held && res.heldAt <= 4.0) held++;
              final (cn, cl) = c[left ? 'L' : 'R']!;
              print('RP19|$name;${r07.rampCode[r0.id]};${ex.toStringAsFixed(2)};${ang.toStringAsFixed(0)};${off.toStringAsFixed(2)};'
                  '${mark(res)};${res.held ? f3(res.heldAt) : ''};${f3(res.arrival)};$cn;$cl;${res.outcome}');
            }
          }
        }
        print('RS19|$name;${r07.rampCode[r0.id]};$held von $n bis 4 s');
      }
    }
    corner = null;
  });

  test('R19 echte Flipperschüsse aus dem Halt in eine Rampe, dieselbe Kugel zurück', () {
    // Schuss-Saat je Seite: erste neue Saat (k aufsteigend), die in allen Armen bis 4 s hält.
    final pick = <bool, (int, double, double)>{};
    for (final left in [true, false]) {
      for (var k = 0; k < 400 && pick[left] == null; k++) {
        final rng = Random(1700 + k);
        final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
        var all = true;
        for (final name in arms) {
      PinballTable.debugSmoothChains = name.contains('Kette');
          final r = r07.hold(r07.inlaneFeed(r07.variant(name), left, speed, along, 1700 + k), left, r07.guidesOf(name));
          if (!(r.held && r.heldAt <= 4.0)) {
            all = false;
            break;
          }
        }
        if (all) pick[left] = (k, speed, along);
      }
      print('SH19|Schuss-Saat ${left ? 'L' : 'R'}: k ${pick[left]?.$1}');
    }
    for (final name in arms) {
      PinballTable.debugSmoothChains = name.contains('Kette');
      final spec = r07.variant(name);
      corner = CornerLog(r07.guidesOf(name));
      for (final left in [true, false]) {
        final p = pick[left];
        if (p == null) continue;
        final (k, sp, al) = p;
        final tally = <String, List<int>>{};
        for (var j = 0; j <= 280; j++) {
          final d = j * 0.005;
          final t = r07.inlaneFeed(spec, left, sp, al, 1700 + k);
          if (!r07.hold(t, left, r07.guidesOf(name)).held) continue;
          t.press(left: left, down: false);
          var time = 0.0;
          var pressed = false, released = false;
          String? ramp;
          for (var i = 0; i < (d + 4) / dt; i++) {
            if (!pressed && time >= d) {
              t.press(left: left, down: true);
              pressed = true;
            }
            if (pressed && !released && time >= d + 0.35) {
              t.press(left: left, down: false);
              released = true;
            }
            t.step(dt);
            time += dt;
            t.events.clear();
            final b = t.balls.first;
            if (b.ramp != null) {
              ramp = b.ramp!.spec.id;
              break;
            }
            final q = t.ball;
            if (q == null || t.ballInLane || q.y > 16.3) break;
          }
          if (ramp == null) continue;
          if (!released) t.press(left: left, down: false);
          // dieselbe Kugel fährt die Rampe zu Ende
          var guard = 0;
          while (t.balls.first.ramp != null && guard++ < 20 / dt) {
            t.step(dt);
            t.events.clear();
          }
          final retLeft = ramp == 'links' || ramp == 'links_innen';
          final (res, c) = holdC(t, retLeft, name);
          final (cn, cl) = c[retLeft ? 'L' : 'R']!;
          final code = r07.rampCode[ramp]!;
          final e = tally[code] ??= [0, 0];
          e[0]++;
          if (res.held && res.heldAt <= 4.0) e[1]++;
          print('SH19|$name;${left ? 'L' : 'R'};$k;${d.toStringAsFixed(3)};$code;${retLeft ? 'L' : 'R'};${mark(res)};'
              '${res.held ? f3(res.heldAt) : ''};${f3(res.arrival)};$cn;$cl;${res.outcome}');
        }
        print('SS19|$name;${left ? 'L' : 'R'};${tally.entries.map((e) => '${e.key} ${e.value[1]}/${e.value[0]}').join(', ')}');
      }
    }
    corner = null;
  });
}
