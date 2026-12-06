// Neonstadt V10: A/B-Vergleich der inneren Rampeneinläufe (R04-Kontrolle gegen R05A/R05B, Schwellen) und Zusatzprüfungen.
// Protokollzeilen: „VB|“ Zusammenfassung, „CSV|“ ein Schuss je Zeile, „TR|“ Spuren, „HALT|“ Haltemessung.
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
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

/// R07 = Kontrolle; R09B = Führung R09B; R10A/B = R09B plus neuer L_A-Endpfad. Basis R06 (R05B-K ohne B-Taschen, R_A tangential).
final variantsR07 = <String, (List<WallSpec>, List<RampSpec>)>{
  // R13A+DachO4 = Arbeitsbasis (Kontrolle), R18A/B/C = P18-Zwischenstufen (Cortana R18), R17A = Kandidat
  'R13A+DachO4': (neonV10ArbeitsbasisGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R18A+DachO4': (neonV10R18AGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R18B+DachO4': (neonV10R18BGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R18C+DachO4': (neonV10R18CGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R17A+DachO4': (neonV10R17AGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
};

bool _isOldTrenner(WallSpec w) => w.points.length == 5 && w.points.first.x == 4.935 && w.points.first.y == 0.7 && w.points[1].y == 0.7;
bool _isOldSchutz(WallSpec w) => w.points.length == 11 && w.points.first.x == 5.015 && w.points.first.y == 0.7 && w.points[1].x == 5.387;

/// Dacharme nach Namenszusatz: (Ersatz für alten Trenner, Ersatz für altes Schutzdreieck); null = Wand entfällt.
(WallSpec?, WallSpec?)? roofFor(String name) {
  final suffix = name.contains('+') ? name.substring(name.indexOf('+') + 1) : '';
  return switch (suffix) {
    'Dach' => (neonV10DachG2G3Trenner, neonV10DachG3Schutz),
    'DachO' => (neonV10DachG2G3Trenner, neonV10DachOSchutz),
    'DachB' => (neonV10DachG2G3Trenner, neonV10DachBSchutz),
    'DachO2' => (neonV10DachG2G3Trenner, neonV10DachO2Schutz),
    'DachO3Oben02' => (neonV10DachG2G3Trenner, neonV10DachO3Oben02Schutz),
    'DachO3Oben04' => (neonV10DachG2G3Trenner, neonV10DachO3Oben04Schutz),
    'DachO3Unten02' => (neonV10DachG2G3Trenner, neonV10DachO3Unten02Schutz),
    'DachO3Unten04' => (neonV10DachG2G3Trenner, neonV10DachO3Unten04Schutz),
    'DachO4' => (neonV10ArbeitsbasisDach, null),
    'DiagRev' => (neonV10DiagTrennerRev, neonV10DiagSchutzRev),
    'DiagO2Fuell' => (neonV10DachG2G3Trenner, neonV10DiagO2Fuell),
    _ => null,
  };
}

List<WallSpec> roofSwap(String name, WallSpec w) {
  final r = roofFor(name);
  if (r == null) return [w];
  if (_isOldTrenner(w)) return [if (r.$1 != null) r.$1!];
  if (_isOldSchutz(w)) return [if (r.$2 != null) r.$2!];
  return [w];
}

/// Kontaktprotokoll der Dachzone (x 4,85–5,75, y < 1,8): Kanten je Schritt, Doppelkontakte.
class RoofLog {
  RoofLog({this.zone});
  /// Zonenfilter (Standard: Dachzone x 4,85–5,75, y < 1,8)
  final bool Function(double x1, double y1, double x2, double y2)? zone;
  final _step = <(Fixture, double, double, double, double)>[];
  final counts = <String, int>{};
  final doubles = <String, int>{};
  final neighbours = <String, int>{};
  final _nbCur = <String, int>{};
  final nbMax = <String, int>{};
  final events = <String>[];
  var doubleSteps = 0, roofSteps = 0, adjacentSteps = 0;
  String _last = '';
  bool record = false;

  static String _key(double ax, double ay, double bx, double by, double b) {
    final s1 = '(${ax.toStringAsFixed(3)}, ${ay.toStringAsFixed(3)})', s2 = '(${bx.toStringAsFixed(3)}, ${by.toStringAsFixed(3)})';
    return '${s1.compareTo(s2) < 0 ? '$s1–$s2' : '$s2–$s1'} bounce ${b.toStringAsFixed(2)}';
  }

  void onContact(PinballTable t, Contact c, ContactImpulse imp) {
    final Fixture edge, other;
    if (c.fixtureA.shape is EdgeShape) {
      edge = c.fixtureA;
      other = c.fixtureB;
    } else if (c.fixtureB.shape is EdgeShape) {
      edge = c.fixtureB;
      other = c.fixtureA;
    } else {
      return;
    }
    if (other.body.bodyType != BodyType.dynamic || other.shape is! CircleShape) return;
    final e = edge.shape as EdgeShape;
    final v1 = e.vertex1, v2 = e.vertex2;
    if (zone != null) {
      if (!zone!(v1.x, v1.y, v2.x, v2.y)) return;
    } else if (min(v1.x, v2.x) < 4.85 || max(v1.x, v2.x) > 5.75 || min(v1.y, v2.y) > 1.8) {
      return;
    }
    if (_step.any((q) => identical(q.$1, edge))) return;
    _step.add((edge, v1.x, v1.y, v2.x, v2.y));
  }

  void endStep(PinballTable t, double time) {
    final keys = [for (final q in _step) _key(q.$2, q.$3, q.$4, q.$5, q.$1.restitution)];
    for (final k in keys) {
      counts[k] = (counts[k] ?? 0) + 1;
    }
    // Zwei verschiedene Kanten im selben Schritt, nahezu kollinear (< 8°) und auf derselben Linie (< 0,01):
    //  - deckungsgleich: Projektionen überlappen um mehr als 0,01 (zweite Kante auf derselben Strecke)
    //  - benachbart: nur gemeinsamer Endpunkt eines Zuges (übliche Kettenecke, kein Doppelkontakt im Sinne des Auftrags)
    var dbl = false, adj = false;
    for (var i = 0; i < _step.length; i++) {
      for (var j = i + 1; j < _step.length; j++) {
        final a = _step[i], b = _step[j];
        final ax = a.$4 - a.$2, ay = a.$5 - a.$3, bx = b.$4 - b.$2, by = b.$5 - b.$3;
        final la = sqrt(ax * ax + ay * ay), lb = sqrt(bx * bx + by * by);
        if (la == 0 || lb == 0) continue;
        final sinA = (ax * by - ay * bx).abs() / (la * lb);
        final mx = (b.$2 + b.$4) / 2, my = (b.$3 + b.$5) / 2;
        final dist = ((mx - a.$2) * ay - (my - a.$3) * ax).abs() / la;
        if (sinA >= 0.14 || dist >= 0.01) continue;
        final t1 = ((b.$2 - a.$2) * ax + (b.$3 - a.$3) * ay) / la, t2 = ((b.$4 - a.$2) * ax + (b.$5 - a.$3) * ay) / la;
        final ov = min(la, max(t1, t2)) - max(0.0, min(t1, t2));
        final k = '${keys[i]}  +  ${keys[j]}';
        if (ov > 0.01) {
          dbl = true;
          doubles[k] = (doubles[k] ?? 0) + 1;
        } else {
          adj = true;
          neighbours[k] = (neighbours[k] ?? 0) + 1;
        }
      }
    }
    if (adj) adjacentSteps++;
    // längste ununterbrochene Dauer je Nachbarsegment-Paar (Schritte à 1/120 s)
    final nowNb = <String>{};
    for (var i = 0; i < _step.length; i++) {
      for (var j = i + 1; j < _step.length; j++) {
        final k = '${keys[i]}  +  ${keys[j]}';
        if (neighbours.containsKey(k)) nowNb.add(k);
      }
    }
    for (final k in _nbCur.keys.toList()) {
      if (!nowNb.contains(k)) _nbCur.remove(k);
    }
    for (final k in nowNb) {
      final c = (_nbCur[k] ?? 0) + 1;
      _nbCur[k] = c;
      if (c > (nbMax[k] ?? 0)) nbMax[k] = c;
    }
    if (dbl) doubleSteps++;
    if (_step.any((q) => max(q.$3, q.$5) <= 0.701 && min(q.$2, q.$4) >= 4.93 && max(q.$2, q.$4) <= 5.49)) roofSteps++;
    if (record) {
      final now = keys.join(' | ');
      if (now != _last) {
        final p = t.ball;
        events.add('${time.toStringAsFixed(3)}|${p == null ? '' : '${p.x.toStringAsFixed(3)}|${p.y.toStringAsFixed(3)}'}|${t.ballSpeed.toStringAsFixed(3)}|${now.isEmpty ? 'frei' : now}${dbl ? ' | DECKUNGSGLEICH' : ''}${adj ? ' | NACHBAR' : ''}');
        _last = now;
      }
    }
    _step.clear();
  }

  String summary() => 'Schritte mit deckungsgleichem Kantenpaar $doubleSteps, Schritte mit Nachbarsegment-Paar $adjacentSteps, Dachkontakt-Schritte $roofSteps; Kanten: ${(counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => '${e.key}: ${e.value}').join('; ')}'
      '${doubles.isEmpty ? '' : ' || Deckungsgleich: ${doubles.entries.map((e) => '${e.key}: ${e.value}').join('; ')}'}'
      '${neighbours.isEmpty ? '' : ' || Nachbarn: ${neighbours.entries.map((e) => '${e.key}: ${e.value} (längste Dauer ${((nbMax[e.key] ?? 0) / 120).toStringAsFixed(2)} s)').join('; ')}'}';
}

RoofLog? roofLog;
RoofLog? guideLog;

/// Untere Führungszone beider Seiten (Außenführung, Innenwand, Apron, Schleuder)
bool guideZone(double x1, double y1, double x2, double y2) =>
    min(y1, y2) > 12.3 && max(y1, y2) < 15.3 && ((max(x1, x2) < 3.4) || (min(x1, x2) > 5.85));

TableSpec variant(String name) {
  final (guides, extra) = variantsR07[name]!;
  final (pockets, bRamps) = neonV10BVariants['R05B-K + R_A neu']!;
  return TableSpec(
    id: base.id,
    name: base.name,
    blurb: base.blurb,
    theme: base.theme,
    walls: [
      for (final w in base.walls)
        if (!neonV10R04BPockets.contains(w) && !neonV10GuideWalls.contains(w)) ...roofSwap(name, w),
      ...pockets,
      ...guides,
    ],
    flippers: base.flippers,
    bumpers: base.bumpers,
    slings: base.slings,
    lanes: base.lanes,
    targets: base.targets,
    saucers: base.saucers,
    ramps: [for (final r in base.ramps) [...extra, ...bRamps].firstWhere((x) => x.id == r.id, orElse: () => r)],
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
    if (lifted && v.y < 0) {
      for (final g in gates) {
        if (p.y < g.my - 0.8 || p.y > g.my + 0.9) continue;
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
  test('V10 R07: Schussraster und Zufall im Vergleich', () {
    final names = variantsR07.keys.toList();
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
          final s = shoot(t, left, d, keepTrace: false);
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

  test('V10 R05: schwacher und starker Schuss je Variante', () {
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      final parts = <String>[];
      var bad = 0;
      for (final r in spec.ramps.where((r) => r.id == 'links_innen' || r.id == 'rechts_innen')) {
        final mx = (r.a.x + r.b.x) / 2, my = (r.a.y + r.b.y) / 2;
        final d = sqrt(r.dx * r.dx + r.dy * r.dy);
        final ux = r.dx / d, uy = r.dy / d;
        for (final speed in [3.0, 4.5, 9.0]) {
          final t = PinballTable(rng: Random(3), spec: spec);
          t.debugPlaceBall(mx - ux * 0.3, my - uy * 0.3, ux * speed, uy * speed);
          var captured = false, stuck = false;
          var still = 0.0;
          for (var i = 0; i < 4 / dt; i++) {
            t.step(dt);
            t.events.clear();
            if (t.balls.first.ramp != null) {
              captured = true;
              break;
            }
            still = t.ballSpeed < 0.25 ? still + dt : 0;
            if (still > 1.5) {
              stuck = true;
              break;
            }
          }
          // Ankunftstempo an der Fanglinie: 0,3 vorher gestartet, Steigung kostet etwas
          final want = speed > 6;
          if (captured != want || stuck) bad++;
          parts.add('${rampCode[r.id]} ${speed.toStringAsFixed(1)}: ${captured ? 'gefangen' : (stuck ? 'HÄNGT' : 'zurück')}');
        }
      }
      print('VB|Schwach/stark $name: ${parts.join(', ')}${bad > 0 ? ' — ABWEICHUNG $bad' : ''}');
    }
  });

  test('V10 R05: 240 + 240 Starts je Geometrie ohne Hänger', () {
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      var stuck = 0, escaped = 0, drains = 0;
      final places = <String, int>{};
      final hits = <String, int>{};
      for (final trial in [...List.generate(240, (i) => i), ...List.generate(240, (i) => 1000 + i)]) {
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
        var hold = 0.0, left = true, slow = 0.0;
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
            if (e.kind == PinballEventKind.ramp) hits[e.text] = (hits[e.text] ?? 0) + 1;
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
            final key = '(${(p.x * 2).round() / 2}, ${(p.y * 2).round() / 2})';
            places[key] = (places[key] ?? 0) + 1;
            break;
          }
        }
      }
      print('VB|480 Starts $name: Hänger $stuck ${places.isEmpty ? '' : places.toString()}, raus $escaped, verloren $drains, Rampen $hits');
    }
  });

  test('V10 R05: Rampenausfahrt und Rückkehr je Austrittstempo', () {
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final r in spec.ramps) {
        final parts = <String>[];
        for (final exitSpeed in [2.5, 3.0, 3.5]) {
          final v0 = sqrt(r.vx * r.vx + r.vy * r.vy);
          final rr = RampSpec(r.id, r.a, r.b, r.dx, r.dy, r.path, r.vx / v0 * exitSpeed, r.vy / v0 * exitSpeed,
              points: r.points, minSpeed: r.minSpeed, name: r.name);
          final s2 = TableSpec(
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
            saucers: spec.saucers,
            ramps: [for (final x in spec.ramps) x.id == r.id ? rr : x],
            missions: spec.missions,
            locksForMultiball: 99,
          );
          final t = PinballTable(rng: Random(4), spec: s2);
          final mx = (r.a.x + r.b.x) / 2, my = (r.a.y + r.b.y) / 2;
          final d = sqrt(r.dx * r.dx + r.dy * r.dy);
          t.debugPlaceBall(mx - r.dx / d * 0.3, my - r.dy / d * 0.3, r.dx / d * 12, r.dy / d * 12);
          var exited = false, captured = false;
          String result = 'kein Fang';
          String first = '–';
          var lastV = Point(0.0, 0.0);
          var exitT = 0.0;
          var time = 0.0;
          for (var i = 0; i < 8 / dt; i++) {
            t.step(dt);
            time += dt;
            final evs = [...t.events];
            t.events.clear();
            final b = t.balls.first;
            if (b.ramp != null) {
              captured = true;
              continue;
            }
            if (!captured) continue;
            if (!exited) {
              exited = true;
              exitT = time;
              final v = b.body!.linearVelocity;
              lastV = Point(v.x, v.y);
              result = 'Ausfahrt (${f2(b.pos.x)}, ${f2(b.pos.y)})';
              continue;
            }
            final p = t.ball;
            if (p == null || t.ballInLane || p.y > 16.3) {
              result += ' → verloren nach ${f2(time - exitT)} s';
              break;
            }
            final v = b.body!.linearVelocity;
            for (final e in evs) {
              if (first == '–' && (e.kind == PinballEventKind.sling || e.kind == PinballEventKind.bumper || e.kind == PinballEventKind.target)) {
                first = e.kind.name;
              }
            }
            final dv = sqrt(pow(v.x - lastV.x, 2) + pow(v.y - lastV.y - 9 * dt, 2));
            if (first == '–' && dv > 1.0) first = 'Wand (${p.x.toStringAsFixed(2)}, ${p.y.toStringAsFixed(2)}) Δv ${f2(dv)}';
            lastV = Point(v.x, v.y);
            if (p.y > 14.3 && p.x > 2.2 && p.x < 7.05) {
              result += ' → Flipper nach ${f2(time - exitT)} s mit ${f2(sqrt(v.x * v.x + v.y * v.y))} WE/s';
              break;
            }
          }
          parts.add('${exitSpeed.toStringAsFixed(1)}: $result, erster Kontakt $first');
        }
        print('VB|Ausfahrt $name ${rampCode[r.id]}: ${parts.join(' | ')}');
      }
    }
  });


  test('G2/G3-Altfehler: Start 1933, alle Dacharme', () {
   PinballTable.debugContact = (t, c, i) => roofLog?.onContact(t, c, i);
   for (final vname in variantsR07.keys) {
    roofLog = RoofLog()..record = true;
    final spec = variant(vname);
    // Dachzonen-Wände nach Import: Index in der Wandliste (= Reihenfolge der Fixtures), Kantenzahl, bounce, Punkte
    var edgesBefore = 2; // Abschussbahn: zwei Einzelkanten vor den Tischwänden
    for (var wi = 0; wi < spec.walls.length; wi++) {
      final w = spec.walls[wi];
      if (w.points.every((p) => p.x >= 4.9 && p.x <= 5.6 && p.y <= 1.75)) {
        print('G23W|$vname|Wand $wi, Fixtures ${edgesBefore + 1}–${edgesBefore + w.points.length - 1} (${w.points.length - 1} Kanten), bounce ${w.bounce} | ${w.points.map((p) => '(${p.x}, ${p.y})').join(' → ')}');
      }
      edgesBefore += w.points.length - 1;
    }
    print('G23W|$vname|Kantenfixtures gesamt aus Wänden: $edgesBefore');
    final trial = 1933;
    final rng = Random(trial);
    final t = PinballTable(rng: rng, spec: spec);
    t.charge = 0.2 + rng.nextDouble() * 0.8;
    final charge = t.charge;
    t.launch();
    for (var i = 0; i < 30; i++) {
      t.step(dt);
    }
    var x = 0.0, y = 0.0;
    do {
      x = 1.2 + rng.nextDouble() * 6.8;
      y = 5 + rng.nextDouble() * 4;
    } while ((x - 4.625) * (x - 4.625) + (y - 5.62) * (y - 5.62) < 0.8 * 0.8);
    final vx0 = (rng.nextDouble() - 0.5) * 6;
    t.debugPlaceBall(x, y, vx0, 0);
    print('G23|$vname Start 1933: Abschussstärke ${charge.toStringAsFixed(6)}, nach 30 Schritten gesetzt auf (${x.toStringAsFixed(6)}, ${y.toStringAsFixed(6)}) v (${vx0.toStringAsFixed(6)}, 0), Modus 1 (Flipper 0,14 s bei y > 14,2)');
    var hold = 0.0, left = true, slow = 0.0, time = 0.0;
    final out = <String>[];
    for (var i = 0; i < 12 / dt; i++) {
      final p = t.ball;
      if (p == null) break;
      if (p.y > 14.2 && p.x > 2.2 && p.x < 7.0 && hold <= 0) {
        hold = 0.14;
        left = p.x < 4.625;
      }
      hold -= dt;
      t.leftPressed = hold > 0 && left;
      t.rightPressed = hold > 0 && !left;
      t.step(dt);
      time += dt;
      roofLog!.endStep(t, time);
      final evs = t.events.map((e) => e.kind.name).toSet().join('+');
      t.events.clear();
      final b = t.balls.first.body;
      final q = t.ball!;
      if (i % 6 == 0 || evs.isNotEmpty) {
        out.add('${time.toStringAsFixed(3)}|${q.x.toStringAsFixed(3)}|${q.y.toStringAsFixed(3)}|${b == null ? '' : b.linearVelocity.x.toStringAsFixed(3)}|${b == null ? '' : b.linearVelocity.y.toStringAsFixed(3)}|$evs');
      }
      if (b != null && t.ballSpeed < 0.25 && !t.leftPressed && !t.rightPressed && b.position.x < PinballTable.fieldRight) {
        slow += dt;
      } else {
        slow = 0;
      }
      if (slow > 1.5) {
        out.add('HÄNGT bei (${q.x.toStringAsFixed(4)}, ${q.y.toStringAsFixed(4)}) nach ${time.toStringAsFixed(3)} s');
        break;
      }
      if (t.ballInLane) {
        out.add('verloren');
        break;
      }
    }
    for (final o in out) {
      print('G23T|$vname|$o');
    }
    for (final e in roofLog!.events) {
      print('G23K|$vname|$e');
    }
    print('G23S|$vname|${roofLog!.summary()}');
   }
   PinballTable.debugContact = null;
   roofLog = null;
  });

  test('Dach: 2400 Starts gepaart, alle Dacharme', () {
    PinballTable.debugContact = (t, c, i) {
      roofLog?.onContact(t, c, i);
      guideLog?.onContact(t, c, i);
    };
    for (final name in variantsR07.keys) {
      roofLog = RoofLog();
      guideLog = RoofLog(zone: guideZone);
      final spec = variant(name);
      var stuck = 0, escaped = 0, drains = 0, withRide = 0;
      final first = <String, int>{}, follow = <String, int>{};
      final stuckAt = <String>[];
      for (var trial = 0; trial < 2400; trial++) {
        final d0 = roofLog!.doubleSteps, r0 = roofLog!.roofSteps, a0 = roofLog!.adjacentSteps;
        final rng = Random(trial);
        final t = PinballTable(rng: rng, spec: spec);
        t.charge = 0.2 + rng.nextDouble() * 0.8;
        t.launch();
        if (trial.isOdd) {
          for (var i = 0; i < 30; i++) {
            t.step(dt);
            roofLog!.endStep(t, 0);
            guideLog!.endStep(t, 0);
          }
          var x = 0.0, y = 0.0;
          do {
            x = 1.2 + rng.nextDouble() * 6.8;
            y = 5 + rng.nextDouble() * 4;
          } while ((x - 4.625) * (x - 4.625) + (y - 5.62) * (y - 5.62) < 0.8 * 0.8);
          t.debugPlaceBall(x, y, (rng.nextDouble() - 0.5) * 6, 0);
        }
        final mode = trial % 3;
        var hold = 0.0, left = true, slow = 0.0;
        var rides = 0;
        String? riding;
        var end = 'Zeit';
        final gl = <String>[];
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
          roofLog!.endStep(t, 0);
          guideLog!.endStep(t, 0);
          for (final e in t.events) {
            if (e.kind == PinballEventKind.lane && e.y < 2.5) gl.add(e.x < 4.275 ? 'G1' : e.x < 4.975 ? 'G2' : 'G3');
          }
          t.events.clear();
          // Fang = Beginn einer Rampenfahrt
          final cur = t.balls.isEmpty ? null : t.balls.first.ramp?.spec.id;
          if (cur != null && riding == null) {
            final code = rampCode[cur]!;
            if (rides == 0) {
              first[code] = (first[code] ?? 0) + 1;
            } else {
              follow[code] = (follow[code] ?? 0) + 1;
            }
            rides++;
          }
          riding = cur;
          if (t.ballInLane) {
            end = 'verloren';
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
            end = 'HÄNGT (${f2(p.x)}, ${f2(p.y)})';
            stuckAt.add('Start $trial (Modus $mode): (${f2(p.x)}, ${f2(p.y)}), Fahrten bis dahin $rides');
            break;
          }
        }
        if (rides > 0) withRide++;
        print('Z|$name|$trial|$end|$rides|${gl.join('')}|${roofLog!.doubleSteps - d0}|${roofLog!.adjacentSteps - a0}|${roofLog!.roofSteps - r0}');
      }
      String fmt(Map<String, int> m) => ['L_A', 'L_B', 'R_B', 'R_A'].map((k) => '$k ${m[k] ?? 0}').join(', ');
      print('VS|2400 $name|${roofLog!.summary()}');
      print('VF|2400 $name|${guideLog!.summary()}');
      print('VB|2400 Starts $name: Hänger $stuck, raus $escaped, verloren $drains, Starts mit Rampenfahrt $withRide | Erstfang: ${fmt(first)} | Folgefahrten: ${fmt(follow)} | Hängerorte: ${stuckAt.join('; ')}');
    }
    PinballTable.debugContact = null;
    roofLog = null;
    guideLog = null;
  });

  test('Dach: Abschussreihe 0,20–1,00 ohne Flipper, Skillgassen', () {
    PinballTable.debugContact = (t, c, i) => roofLog?.onContact(t, c, i);
    for (final name in variantsR07.keys) {
      roofLog = RoofLog();
      final spec = variant(name);
      for (var c = 20; c <= 100; c++) {
        final d0 = roofLog!.doubleSteps, a0 = roofLog!.adjacentSteps;
        final t = PinballTable(rng: Random(c), spec: spec);
        t.charge = c / 100;
        t.launch();
        final gl = <String>[];
        var end = 'nach 8 s im Feld';
        var slow = 0.0, minY = 99.0, roof = 0.0;
        for (var i = 0; i < 8 / dt; i++) {
          t.step(dt);
          roofLog!.endStep(t, 0);
          for (final e in t.events) {
            if (e.kind == PinballEventKind.lane && e.y < 2.5) gl.add(e.x < 4.275 ? 'G1' : e.x < 4.975 ? 'G2' : 'G3');
          }
          t.events.clear();
          final p = t.ball;
          if (p == null) break;
          minY = min(minY, p.y);
          if (p.x > 4.9 && p.x < 5.6 && p.y < 0.75) roof += dt;
          if (t.ballInLane) {
            end = 'verloren nach ${f2(i * dt)} s';
            break;
          }
          final body = t.balls.first.body;
          if (body != null && t.ballSpeed < 0.25 && body.position.x < PinballTable.fieldRight) {
            slow += dt;
          } else {
            slow = 0;
          }
          if (slow > 1.5) {
            end = 'HÄNGT bei (${f3(p.x)}, ${f3(p.y)})';
            break;
          }
        }
        print('PL|$name|${f2(c / 100)}|${gl.join('')}|min y ${f2(minY)}|Dachzone ${f2(roof)} s|$end|deckungsgleich ${roofLog!.doubleSteps - d0}|nachbar ${roofLog!.adjacentSteps - a0}');
      }
      print('PS|$name|${roofLog!.summary()}');
    }
    PinballTable.debugContact = null;
    roofLog = null;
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
  if (g.best > 1e8) return 'nicht im Gate-Band (erstes Teil ${s.firstPart})';
  if (g.best > 0.8) return 'weit vorbei (erstes Teil ${s.firstPart})';
  if (g.off.abs() > 0.31) return 'nah: seitlich verfehlt';
  if (g.along < g.minSpeed) return 'nah: zu langsam';
  return 'nah: im Gate, kein Fang';

}
