// Neonstadt V10 R04: A/B-Vergleich der inneren Rampeneinläufe (Nachtrag B von Cortana) und Haltemessung.
// Protokollzeilen: „VB|“ Zusammenfassung, „CSV|“ ein Schuss je Zeile, „TR|“ Spuren, „HALT|“ Haltemessung.
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/pinball/neonstadt_v10.dart';
import 'package:gluckspfennig/games/pinball/pinball_layout.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';

const dt = 1 / 120;
const base = neonstadtV10Table;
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
String f3(double v) => v.toStringAsFixed(3);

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

TableSpec variant(String name) {
  final (pockets, bRamps) = neonV10BVariants[name]!;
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
    ramps: [for (final r in base.ramps) if (r.id == 'links' || r.id == 'rechts') r, ...bRamps],
    missions: base.missions,
    locksForMultiball: 99,
  );
}

PinballTable inlaneFeed(TableSpec spec, bool left, {double speed = 3, double along = 0, int seed = 1}) {
  final t = PinballTable(rng: Random(seed), spec: spec);
  const lx = 1.15, ly = 11.4, ex = 2.994462, ey = 15.19;
  const len = 4.215;
  const ux = (ex - lx) / len, uy = (ey - ly) / len;
  final x0 = left ? lx + ux * along : 9.25 - lx - ux * along;
  final y0 = ly + uy * along;
  t.debugPlaceBall(x0, y0, (left ? ux : -ux) * speed, uy * speed);
  return t;
}

class Gate {
  Gate(RampSpec r)
      : code = rampCode[r.id]!,
        mx = (r.a.x + r.b.x) / 2,
        my = (r.a.y + r.b.y) / 2,
        gx = (r.b.x - r.a.x) / sqrt(pow(r.b.x - r.a.x, 2) + pow(r.b.y - r.a.y, 2)),
        gy = (r.b.y - r.a.y) / sqrt(pow(r.b.x - r.a.x, 2) + pow(r.b.y - r.a.y, 2)),
        ux = r.dx / sqrt(r.dx * r.dx + r.dy * r.dy),
        uy = r.dy / sqrt(r.dx * r.dx + r.dy * r.dy),
        minSpeed = r.minSpeed;
  final String code;
  final double mx, my, gx, gy, ux, uy, minSpeed;
  double best = 1e9;
  String data = '';
  double off = 0, along = 0;
}

/// Ein Schuss mit allen Messwerten.
class Shot {
  String outcome = 'NICHTS';
  String press = '';
  String liftoff = '';
  String firstPart = '–';
  String ride = '–';
  final List<String> trace = [];
  final Map<String, Gate> gates = {};
}

Shot shoot(PinballTable t, bool left, double pressAt, {double hold = 0.4, bool keepTrace = false}) {
  final shot = Shot();
  final gates = [for (final r in t.spec.ramps) if (r.id == 'links_innen' || r.id == 'rechts_innen') Gate(r)];
  for (final g in gates) {
    shot.gates[g.code] = g;
  }
  final fl = t.flippers.firstWhere((f) => f.spec.left == left);
  final pivot = fl.spec.pivot;
  var time = 0.0;
  var pressed = false, released = false, lifted = false, wentUp = false;
  double? liftT;
  var lastV = Point(0.0, 0.0);
  String? captured;
  var exitSeen = false;
  for (var i = 0; i < (pressAt + 5) / dt; i++) {
    if (!pressed && time >= pressAt) {
      final p = t.ball!;
      final v = t.balls.first.body!.linearVelocity;
      shot.press = '${f3(p.x)};${f3(p.y)};${f3(v.x)};${f3(v.y)};${f3(fl.angle)}';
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
    final evs = [...t.events];
    t.events.clear();
    if (captured != null) {
      // Rampenfahrt derselben Kugel bis zur Rückkehr an die Flipper
      if (evs.any((e) => e.kind == PinballEventKind.ramp)) exitSeen = true;
      final p = t.ball;
      if (p == null || t.ballInLane || p.y > 16.3) {
        shot.ride = '${exitSeen ? 'Ausfahrt' : 'keine Ausfahrt'}, dann verloren';
        return shot;
      }
      if (exitSeen && p.y > 14.0 && p.x > 1.6 && p.x < 7.65) {
        shot.ride = 'Ausfahrt, Rückkehr an die Flipper nach ${f2(time - pressAt)} s';
        return shot;
      }
      continue;
    }
    if (b?.ramp != null) {
      captured = rampCode[b!.ramp!.spec.id];
      shot.outcome = captured!;
      continue;
    }
    for (final e in evs) {
      final part = switch (e.kind) {
        PinballEventKind.bumper => 'Pilz',
        PinballEventKind.sling => 'Schleuder',
        PinballEventKind.target => 'Ziel ${targetAt(e.x, e.y)}',
        PinballEventKind.saucer => 'Kern',
        _ => null,
      };
      if (part != null && pressed && shot.firstPart == '–') shot.firstPart = part;
      if (e.kind == PinballEventKind.saucer) {
        shot.outcome = 'CORE';
        return shot;
      }
      if (e.kind == PinballEventKind.target && shot.outcome == 'NICHTS') shot.outcome = targetAt(e.x, e.y);
    }
    final p = t.ball;
    if (p == null || t.ballInLane || p.y > 16.3) {
      if (shot.outcome == 'NICHTS') shot.outcome = 'AUS';
      return shot;
    }
    final body = b?.body;
    if (body == null) continue;
    final v = body.linearVelocity;
    if (keepTrace && pressed && time - pressAt < 1.6 && i % 4 == 0) {
      shot.trace.add('${f2(time - pressAt)} (${f2(p.x)},${f2(p.y)}) v(${f2(v.x)},${f2(v.y)})');
    }
    // Wandkontakt ohne Ereignis: sprunghafte Geschwindigkeitsänderung
    if (pressed && lifted && shot.firstPart == '–') {
      final dv = sqrt(pow(v.x - lastV.x, 2) + pow(v.y - lastV.y - 9 * dt, 2));
      if (dv > 1.5) shot.firstPart = 'Wand (${p.x.toStringAsFixed(1)}, ${p.y.toStringAsFixed(1)})';
    }
    lastV = Point(v.x, v.y);
    if (pressed && !lifted) {
      final d = sqrt(pow(p.x - pivot.x, 2) + pow(p.y - pivot.y, 2));
      if ((d > 1.45 || p.y < 13.8) && v.y < 0) {
        lifted = true;
        liftT = time;
        final deg = atan2(v.x, -v.y) * 180 / pi;
        shot.liftoff = '${f3(time - pressAt)};${f3(p.x)};${f3(p.y)};${f3(v.x)};${f3(v.y)};${f2(deg)}';
      }
    }
    if (lifted && v.y < 0 && p.y > 3.9 && p.y < 5.6) {
      for (final g in gates) {
        final d = sqrt(pow(p.x - g.mx, 2) + pow(p.y - g.my, 2));
        if (d < g.best) {
          g.best = d;
          g.off = (p.x - g.mx) * g.gx + (p.y - g.my) * g.gy;
          g.along = v.x * g.ux + v.y * g.uy;
          final sp = sqrt(v.x * v.x + v.y * v.y);
          final ang = acos((g.along / sp).clamp(-1.0, 1.0)) * 180 / pi;
          g.data = '${g.code};${f3(d)};${f3(g.off)};${f3(g.along)};${f2(ang)};${f3(time - (liftT ?? time))}';
        }
      }
    }
    if (pressed && p.y < 12.5) wentUp = true;
    if (wentUp && p.y > 13.8 && v.y > 0) return shot..outcome = (shot.outcome == 'NICHTS' ? 'NICHTS' : shot.outcome);
  }
  return shot;
}

void main() {
  test('V10 R04 Nachtrag B: Einläufe der inneren Rampen im Vergleich', () {
    final names = neonV10BVariants.keys.toList();
    for (final name in names) {
      final spec = variant(name);
      for (final left in [true, false]) {
        final side = left ? 'L' : 'R';
        final want = left ? 'R_B' : 'L_B';
        final raster = <double, String>{};
        final reasons = <String, int>{};
        final out = <String, int>{};
        var traces = 0;
        for (var k = 0; k <= 320; k++) {
          final d = k * 0.005;
          final t = inlaneFeed(spec, left);
          final s = shoot(t, left, d, keepTrace: name == 'R04' || name == 'B2');
          raster[d] = s.outcome;
          out[s.outcome] = (out[s.outcome] ?? 0) + 1;
          final g = _gateLine(s, want);
          print('CSV|$name;$side;raster;1;${f3(d)};${s.press};${s.liftoff};$g;${s.outcome};${s.firstPart};${s.ride}');
          final why = _reason(s, g, want);
          if (why != null) reasons[why] = (reasons[why] ?? 0) + 1;
          if (why != null && why.startsWith('nah') && traces < 8 && s.trace.isNotEmpty) {
            traces++;
            print('TR|$name $side Druck ${f3(d)} $why: ${s.trace.join(' | ')}');
          }
        }
        // zusammenhängende Fenster der gewünschten B-Rampe
        var longest = 0, run = 0, total = 0;
        for (final v in raster.values) {
          if (v == want) {
            run++;
            total++;
            longest = max(longest, run);
          } else {
            run = 0;
          }
        }
        final rnd = <String, int>{};
        for (var k = 0; k < 240; k++) {
          final rng = Random(5000 + k + (left ? 0 : 1000));
          final t = inlaneFeed(spec, left, speed: 1.5 + rng.nextDouble() * 3, along: rng.nextDouble() * 1.2, seed: k);
          final press = rng.nextDouble() * 1.4;
          final s = shoot(t, left, press, hold: 0.15 + rng.nextDouble() * 0.4);
          rnd[s.outcome] = (rnd[s.outcome] ?? 0) + 1;
          final g = _gateLine(s, want);
          print('CSV|$name;$side;zufall;$k;${f3(press)};${s.press};${s.liftoff};$g;${s.outcome};${s.firstPart};${s.ride}');
        }
        String fmt(Map<String, int> m) {
          final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          return e.map((x) => '${x.key} ${x.value}').join(', ');
        }

        print('VB|$name|$side-Flipper → $want|Raster: gesamt ${total * 5} ms, längstes Fenster ${longest * 5} ms|Zufall 240: $want ${rnd[want] ?? 0}');
        print('VB|$name|$side Raster alle: ${fmt(out)}');
        print('VB|$name|$side Zufall alle: ${fmt(rnd)}');
        print('VB|$name|$side Fehlgründe $want (Raster): ${fmt(reasons)}');
      }
    }
  });

  test('V10 R04 Halten: Anlauf, Tangentialanteil, Überlauf', () {
    for (final left in [true, false]) {
      var held = 0;
      for (var k = 0; k < 40; k++) {
        final rng = Random(700 + k);
        final t = inlaneFeed(base, left, speed: 1.5 + rng.nextDouble() * 3, along: rng.nextDouble() * 1.2, seed: k);
        t.press(left: left, down: true);
        final fl = t.flippers.firstWhere((f) => f.spec.left == left);
        final sgn = left ? 1.0 : -1.0;
        // Oberfläche des angehobenen Flippers: Richtung von der Achse zur Spitze
        final sx = sgn * cos(fl.spec.up), sy = sin(fl.spec.up);
        String atGuide = '–';
        var maxAlong = -9.0;
        var tip = '–';
        var result = 'verloren';
        var guideV = 0.0;
        for (var i = 0; i < 4 / dt; i++) {
          t.step(dt);
          t.events.clear();
          final p = t.ball;
          if (p == null || t.ballInLane || p.y > 16.0) break;
          final v = t.balls.first.body!.linearVelocity;
          final ex = left ? 2.844 : 9.25 - 2.844;
          if (atGuide == '–' && (left ? p.x >= ex - 0.05 : p.x <= ex + 0.05) && p.y > 14.3) {
            guideV = sqrt(v.x * v.x + v.y * v.y);
            final tang = v.x * sx + v.y * sy;
            atGuide = 'v ${f2(guideV)} tang ${f2(tang)} bei (${f2(p.x)}, ${f2(p.y)})';
          }
          final along = (p.x - fl.spec.pivot.x) * sx + (p.y - fl.spec.pivot.y) * sy;
          if (along > maxAlong) maxAlong = along;
          if (tip == '–' && along > 1.2) tip = 'Spitze mit ${f2(sqrt(v.x * v.x + v.y * v.y))}';
          if (i > 3 / dt && t.ballSpeed < 0.3) {
            result = 'ruhig bei (${f2(p.x)}, ${f2(p.y)})';
            held++;
            break;
          }
        }
        print('HALT|${left ? 'L' : 'R'} $k|Führungsende: $atGuide|weiteste Strecke ${f2(maxAlong)} von 1,25|$tip|$result');
      }
      print('VB|Halten ${left ? 'L' : 'R'}: $held von 40');
    }
  });
}

String _gateLine(Shot s, String want) {
  final g = s.gates[want]!;
  return g.data.isEmpty ? '$want;;;;;' : g.data;
}

String? _reason(Shot s, String gl, String want) {
  if (s.outcome == want) return null;
  if (s.liftoff.isEmpty) return 'kein Abflug (${s.outcome})';
  final g = s.gates[want]!;
  if (g.best > 1e8) return 'nicht im Bereich y 3,9–5,6 (erstes Teil ${s.firstPart})';
  if (g.best > 0.8) return 'weit vorbei (erstes Teil ${s.firstPart})';
  if (g.off.abs() > 0.31) return 'nah: seitlich verfehlt';
  if (g.along < g.minSpeed) return 'nah: zu langsam';
  return 'nah: im Gate, kein Fang';
}
