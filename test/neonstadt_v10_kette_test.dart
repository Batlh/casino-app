// Neonstadt V10 Kettenversuch (Cortana R13A_O4_ENGINE_VERSUCH, 07.12.2026): 99 Diagnosefälle aus R20, 5 Arme.
// A = bisherige Engine (einzelne Kanten), B = glatte Kette (Ghost-Vertices aus den Nachbarpunkten jedes Wandzugs,
// PinballTable.debugSmoothChains). Arme: A R13A+O4, B R13A+O4, A kollinear geteilt, B kollinear geteilt, R17A (A, Referenz).
// Geometrie, Material, Zeitschritt, Kräfte und Regeln unverändert; Fixture-Zahl/-Reihenfolge je Geometrie gleich.
// Vorab festgelegte Störungen je Fall: keine, Tempo ±0,01, Versatz ±0,01, Winkel ±0,5°, Schrittphase 0,25/0,5/0,75
// (Startpunkt um φ·v·dt entlang der Anfangsgeschwindigkeit vorverlegt = Start φ·dt früher, Schwerkraft in φ·dt vernachlässigt;
// Zeitschritt unverändert). Rampenfälle: Austrittstempo ±0,01, Winkel ±0,5°, Ort ±0,01, Schrittphase am Austrittspunkt.
// Zeilen: S20 je Fall/Arm/Störung, REP20 Wiederholung, FX20 Fixture-Zahlen, LZ20 Laufzeit je Arm.
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:gluckspfennig/games/pinball/neonstadt_v10.dart';
import 'package:gluckspfennig/games/pinball/pinball_layout.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';

import 'neonstadt_v10_r07_test.dart' as r07;

const dt = 1 / 120;
const arms = ['R13A+DachO4', 'R13AKette+DachO4', 'R20KBasis+DachO4', 'R20KBasisKette+DachO4', 'R17A+DachO4'];

const neuVerl = 'L50 L51 L82 L127 L193 L218 L251 L263 L318 L328 L347 L383 R48 R50 R51 R127 R193 R263 R328 R347 R383';
const altVerl = 'L112 L116 L124 L163 L236 L265 L300 L347 L362 R116 R163 R236 R265 R300 R347 R362';
const neuGew = 'L2 L86 L155 L227 L358 R64 R146 R220 R313 L0 L44 L94 L159 L214 L228 L261 L283 L334 L367 L394 R29 R56 R137 R192 R219 R258 R275 R315 R341 R373';
const altGew = 'L1 L110 L195 L249 L335 R1 R110 R195 R249 R335 L3 L51 L125 L139 L189 L234 L280 L319 L353 L388 R13 R75 R132 R158 R206 R250 R302 R319 R353 R388';

/// Störung: (Name, dTempo, dVersatz, dWinkel in Grad, Phase)
const perts = <(String, double, double, double, double)>[
  ('0', 0, 0, 0, 0),
  ('v+', 0.01, 0, 0, 0),
  ('v-', -0.01, 0, 0, 0),
  ('s+', 0, 0.01, 0, 0),
  ('s-', 0, -0.01, 0, 0),
  ('w+', 0, 0, 0.5, 0),
  ('w-', 0, 0, -0.5, 0),
  ('p25', 0, 0, 0, 0.25),
  ('p50', 0, 0, 0, 0.5),
  ('p75', 0, 0, 0, 0.75),
];

String f4(double? v) => v == null ? '' : v.toStringAsFixed(4);

PinballTable laneFeed(TableSpec spec, bool left, double speed, double along, int seed, (String, double, double, double, double) p) {
  final t = PinballTable(rng: Random(seed), spec: spec);
  const lx = 1.15, ly = 11.4, ex = 2.994462, ey = 15.19, len = 4.215;
  const ux = (ex - lx) / len, uy = (ey - ly) / len;
  final sp = speed + p.$2, al = along + p.$3;
  final a = p.$4 * pi / 180;
  // linke Seite rechnen, rechts spiegeln
  var vx = (ux * cos(a) - uy * sin(a)) * sp, vy = (ux * sin(a) + uy * cos(a)) * sp;
  var x = lx + ux * al + vx * dt * p.$5, y = ly + uy * al + vy * dt * p.$5;
  if (!left) {
    x = 9.25 - x;
    vx = -vx;
  }
  if (p.$1 == '0') {
    // exakt wie r07.inlaneFeed
    return r07.inlaneFeed(spec, left, speed, along, seed);
  }
  t.debugPlaceBall(x, y, vx, vy);
  return t;
}

PinballTable rampFeed(String arm, String rampId, double ex, double ang, double off, (String, double, double, double, double) p) {
  final base0 = r07.variant(arm);
  final r0 = base0.ramps.firstWhere((x) => x.id == rampId);
  final v0 = sqrt(r0.vx * r0.vx + r0.vy * r0.vy);
  final ux = r0.vx / v0, uy = r0.vy / v0;
  final e = ex + p.$2;
  final a = (ang + p.$4) * pi / 180;
  final o = off + p.$3;
  final vx = (ux * cos(a) - uy * sin(a)) * e, vy = (ux * sin(a) + uy * cos(a)) * e;
  final last = r0.path.last;
  final lx = last.x - uy * o + vx * dt * p.$5, ly = last.y + ux * o + vy * dt * p.$5;
  final path = [...r0.path.sublist(0, r0.path.length - 1), Pt(lx, ly)];
  final r = RampSpec(r0.id, r0.a, r0.b, r0.dx, r0.dy, path, vx, vy, points: r0.points, minSpeed: r0.minSpeed, name: r0.name);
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
  return t;
}

class Case {
  Case(this.id, this.group, this.left, this.make);
  final String id, group;
  final bool left;
  final PinballTable Function(String arm, (String, double, double, double, double) p) make;
}

List<Case> laneCases(String list, String group, int base) => [
      for (final id in list.split(' '))
        () {
          final left = id.startsWith('L');
          final k = int.parse(id.substring(1));
          final rng = Random(base + k);
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          final seed = base == 700 ? k : base + k;
          return Case('${base == 700 ? 'alt' : 'neu'}-$id', group, left, (arm, p) => laneFeed(r07.variant(arm), left, speed, along, seed, p));
        }(),
    ];

/// Segmente der Außenführung, die im Landeschritt gleichzeitig berührt werden (erster Kontakt rechts von x 2,39 gespiegelt, y > 14,7).
String landing(List<r07.Hit> hits, bool left) {
  final g = hits.where((h) {
    if (h.kind != 'Führung') return false;
    final x = left ? h.px : 9.25 - h.px;
    return x > 2.39 && x < 2.86 && h.py > 14.7;
  }).toList();
  if (g.isEmpty) return '0;';
  final t0 = g.first.time;
  final same = g.where((h) => (h.time - t0).abs() < 1e-9).toList();
  final segs = <String>{};
  for (final h in same) {
    final s = h.fixture!.shape as EdgeShape;
    double mx(double x) => left ? x : 9.25 - x;
    final a = '${mx(s.vertex1.x).toStringAsFixed(3)}', b = '${mx(s.vertex2.x).toStringAsFixed(3)}';
    segs.add(a.compareTo(b) < 0 ? '$a-$b' : '$b-$a');
  }
  return '${segs.length};${(segs.toList()..sort()).join('+')}';
}

void main() {
  setUpAll(() {
    PinballTable.debugContact = (t, c, i) => r07.current?.onContact(t, c, i);
    const ramps = [neonV10R10ARampLA, neonV10R11ARampLB];
    r07.variantsR07['R13AKette+DachO4'] = (neonV10KontrolleGuideWalls, ramps);
    r07.variantsR07['R20KBasis+DachO4'] = (neonV10R20KBasisGuideWalls, ramps);
    r07.variantsR07['R20KBasisKette+DachO4'] = (neonV10R20KBasisGuideWalls, ramps);
  });
  tearDownAll(() {
    PinballTable.debugContact = null;
    PinballTable.debugSmoothChains = false;
  });

  test('Kettenversuch: 99 Fälle × 5 Arme × 10 Störungen', () {
    for (final arm in arms) {
      PinballTable.debugSmoothChains = arm.contains('Kette');
      final t = r07.inlaneFeed(r07.variant(arm), true, 3, 0.5, 1);
      var n = 0, edges = 0;
      for (final b in t.debugWorld.bodies) {
        for (final f in b.fixtures) {
          n++;
          if (f.shape is EdgeShape) edges++;
        }
      }
      final g = r07.guidesOf(arm);
      var ghosts = 0;
      for (final b in t.debugWorld.bodies) {
        for (final f in b.fixtures) {
          final sh = f.shape;
          if (sh is EdgeShape && (sh.hasVertex0 || sh.hasVertex3)) ghosts++;
        }
      }
      print('FX20|$arm;Fixtures $n;Kanten $edges;mit Ghost-Vertices $ghosts;W25 Punkte ${g[0].points.length};W26 Punkte ${g[1].points.length}');
    }
    final cases = <Case>[
      ...laneCases(neuVerl, 'Verlust', 1700),
      ...laneCases(altVerl, 'Verlust', 700),
      ...laneCases(neuGew, 'Gewinn', 1700),
      ...laneCases(altGew, 'Gewinn', 700),
      Case('Rampe-L_A-2.25/-4/+0.05', 'Rampenverlust', true, (arm, p) => rampFeed(arm, 'links', 2.25, -4, 0.05, p)),
      Case('Rampe-R_B-2.25/-2/0', 'Rampenverlust', false, (arm, p) => rampFeed(arm, 'rechts_innen', 2.25, -2, 0, p)),
    ];
    final e = r07.UpperEdge(true);
    final clock = {for (final a in arms) a: Stopwatch()};
    for (final c in cases) {
      for (final arm in arms) {
        PinballTable.debugSmoothChains = arm.contains('Kette');
        clock[arm]!.start();
        for (final p in perts) {
          final t = c.make(arm, p);
          final r = r07.hold(t, c.left, r07.guidesOf(arm), seconds: 12);
          final rec = r07.lastRec!;
          final held = r.held && r.heldAt <= 4.0;
          final fl = rec.hits.where((h) => h.kind.startsWith('Flipper')).toList();
          final h = fl.isEmpty ? null : fl.first;
          final sg = c.left ? 1.0 : -1.0;
          final tg = h == null ? null : (h.vx * sg) * e.tx + h.vy * e.ty;
          print('S20|$arm;${c.id};${c.group};${p.$1};${held ? 'H' : r.held ? 'h' : '-'};${r.held ? f4(r.heldAt) : ''};${f4(r.arrival)};'
              '${landing(rec.hits, c.left)};${f4(tg)};${h == null ? '' : f4(h.vx * sg)};${r.outcome}');
          if (p.$1 == '0') {
            final r2 = r07.hold(c.make(arm, p), c.left, r07.guidesOf(arm), seconds: 12);
            final same = r2.held == r.held && r2.heldAt == r.heldAt && r2.arrival == r.arrival && r2.outcome == r.outcome;
            if (!same) print('REP20|$arm;${c.id};ABWEICHEND');
          }
        }
        clock[arm]!.stop();
      }
    }
    PinballTable.debugSmoothChains = false;
    print('REP20|Wiederholung abgeschlossen');
    for (final a in arms) {
      print('LZ20|$a;${clock[a]!.elapsedMilliseconds} ms für ${99 * 11} Halteversuche');
    }
  });
}
