// Neonstadt V10 R20 Diagnose (Cortana R20, Punkt 1): gepaarter Kontaktverlauf Basis R13A+O4 / R17A.
// Fälle vorab festgelegt: alle R17A-Verluste (21 neue Saaten Random(1700+k), 16 alte Random(700+k)),
// Gewinn-Stichprobe = jeder fünfte Gewinn je Basis-Ankunftsband (< 3,5 und 3,5–5), sortiert nach Seite und k,
// beginnend beim ersten (je 30 aus beiden Sätzen), dazu die zwei gestörten Rampenverluste aus R19.
// Zeilen: HIT20 (alle Kontakte roh, je Fixture-Episode), DIV20 (erste räumliche Trennung der Pfade),
// TRJ20 (Bahn alle 0,05 s), RES20 (Ergebnis, erster Flipperkontakt).
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:gluckspfennig/games/pinball/pinball_layout.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';

import 'neonstadt_v10_r07_test.dart' as r07;

const dt = 1 / 120;
const arms = ['R13A+DachO4', 'R17A+DachO4'];

const neuVerl = 'L50 L51 L82 L127 L193 L218 L251 L263 L318 L328 L347 L383 R48 R50 R51 R127 R193 R263 R328 R347 R383';
const altVerl = 'L112 L116 L124 L163 L236 L265 L300 L347 L362 R116 R163 R236 R265 R300 R347 R362';
const neuGew = 'L2 L86 L155 L227 L358 R64 R146 R220 R313 L0 L44 L94 L159 L214 L228 L261 L283 L334 L367 L394 R29 R56 R137 R192 R219 R258 R275 R315 R341 R373';
const altGew = 'L1 L110 L195 L249 L335 R1 R110 R195 R249 R335 L3 L51 L125 L139 L189 L234 L280 L319 L353 L388 R13 R75 R132 R158 R206 R250 R302 R319 R353 R388';

String f4(double? v) => v == null ? '' : v.toStringAsFixed(4);

class Case {
  Case(this.id, this.group, this.left, this.make);
  final String id, group;
  final bool left;
  /// Baut den Tisch frisch bis unmittelbar vor dem Halten (Gassenstart bzw. nach der Rampenfahrt).
  final PinballTable Function(String arm) make;
}

List<Case> laneCases(String list, String group, int base) => [
      for (final id in list.split(' '))
        () {
          final left = id.startsWith('L');
          final k = int.parse(id.substring(1));
          final rng = Random(base + k);
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          final seed = base == 700 ? k : base + k;
          return Case('${base == 700 ? 'alt' : 'neu'}-$id', group, left, (arm) => r07.inlaneFeed(r07.variant(arm), left, speed, along, seed));
        }(),
    ];

PinballTable rampTable(String arm, String rampId, double ex, double ang, double off) {
  final base0 = r07.variant(arm);
  final r0 = base0.ramps.firstWhere((x) => x.id == rampId);
  final v0 = sqrt(r0.vx * r0.vx + r0.vy * r0.vy);
  final ux = r0.vx / v0, uy = r0.vy / v0;
  final a = ang * pi / 180;
  final vx = (ux * cos(a) - uy * sin(a)) * ex, vy = (ux * sin(a) + uy * cos(a)) * ex;
  final last = r0.path.last;
  final path = [...r0.path.sublist(0, r0.path.length - 1), Pt(last.x - uy * off, last.y + ux * off)];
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

/// Bahn des Halteversuchs Schritt für Schritt, gleiche Abbruchregeln wie r07.hold (deterministisch identisch).
List<(double, double, double, double)> track(PinballTable t, bool left) {
  final out = <(double, double, double, double)>[];
  t.press(left: left, down: true);
  var calm = 0.0;
  for (var i = 0; i < 12 / dt; i++) {
    t.step(dt);
    t.events.clear();
    final p = t.ball;
    final v = t.balls.isEmpty ? null : t.balls.first.body?.linearVelocity;
    if (p != null && v != null) out.add((p.x, p.y, v.x, v.y));
    if (p == null || t.ballInLane || p.y > 16.0) break;
    calm = t.ballSpeed < 0.3 ? calm + dt : 0;
    if (calm >= 0.5) break;
  }
  return out;
}

void main() {
  setUpAll(() => PinballTable.debugContact = (t, c, i) => r07.current?.onContact(t, c, i));
  tearDownAll(() => PinballTable.debugContact = null);

  test('R20 Diagnose: gepaarter Kontaktverlauf Basis/R17A', () {
    final cases = <Case>[
      ...laneCases(neuVerl, 'Verlust', 1700),
      ...laneCases(altVerl, 'Verlust', 700),
      ...laneCases(neuGew, 'Gewinn', 1700),
      ...laneCases(altGew, 'Gewinn', 700),
      Case('Rampe-L_A-2.25/-4/+0.05', 'Rampenverlust', true, (arm) => rampTable(arm, 'links', 2.25, -4, 0.05)),
      Case('Rampe-R_B-2.25/-2/0', 'Rampenverlust', false, (arm) => rampTable(arm, 'rechts_innen', 2.25, -2, 0)),
    ];
    for (final c in cases) {
      final trk = <String, List<(double, double, double, double)>>{};
      for (final arm in arms) {
        final t = c.make(arm);
        final fid = <Fixture, int>{};
        var n = 0;
        for (final b in t.debugWorld.bodies) {
          for (final f in b.fixtures) {
            fid[f] = n++;
          }
        }
        final r = r07.hold(t, c.left, r07.guidesOf(arm), seconds: 12);
        final rec = r07.lastRec!;
        final held = r.held && r.heldAt <= 4.0;
        print('RES20|$arm;${c.id};${c.group};${c.left ? 'L' : 'R'};${held ? 'H' : r.held ? 'h' : '-'};${r.held ? f4(r.heldAt) : ''};'
            '${f4(r.arrival)};${r.outcome};${r.firstDetail}');
        var flip = 0;
        for (final h in rec.hits) {
          final isF = h.kind.startsWith('Flipper') || h.kind.startsWith('Fuß');
          if (isF) flip++;
          if (flip > 3) break;
          final f = h.fixture!;
          final sh = f.shape;
          var seg = ';;;';
          var tx = 0.0, ty = 0.0;
          if (sh is EdgeShape) {
            seg = '${f4(sh.vertex1.x)};${f4(sh.vertex1.y)};${f4(sh.vertex2.x)};${f4(sh.vertex2.y)}';
            final dx = sh.vertex2.x - sh.vertex1.x, dy = sh.vertex2.y - sh.vertex1.y;
            final l = sqrt(dx * dx + dy * dy);
            tx = dx / l;
            ty = dy / l;
          } else {
            tx = -h.ny;
            ty = h.nx;
          }
          final vt = h.vx * tx + h.vy * ty, vn = h.vx * h.nx + h.vy * h.ny;
          final at = h.ax == null ? null : h.ax! * tx + h.ay! * ty, an = h.ax == null ? null : h.ax! * h.nx + h.ay! * h.ny;
          print('HIT20|$arm;${c.id};${h.kind};${fid[f]};$seg;${f4(f.restitution)};${f4(h.time)};${f4(h.bx)};${f4(h.by)};${f4(h.px)};${f4(h.py)};'
              '${f4(h.vx)};${f4(h.vy)};${f4(h.ax)};${f4(h.ay)};${f4(h.nx)};${f4(h.ny)};${f4(vt)};${f4(vn)};${f4(at)};${f4(an)};${f4(h.impulse)}');
        }
        trk[arm] = track(c.make(arm), c.left);
        final tr = trk[arm]!;
        for (var i = 0; i < tr.length; i += 6) {
          final (x, y, vx, vy) = tr[i];
          print('TRJ20|$arm;${c.id};${f4((i + 1) * dt)};${f4(x)};${f4(y)};${f4(vx)};${f4(vy)}');
        }
      }
      final a = trk[arms[0]]!, b = trk[arms[1]]!;
      String div(double eps) {
        for (var i = 0; i < min(a.length, b.length); i++) {
          final d = sqrt(pow(a[i].$1 - b[i].$1, 2) + pow(a[i].$2 - b[i].$2, 2));
          if (d > eps) {
            final p = i > 0 ? i - 1 : 0;
            return '${f4((i + 1) * dt)};${f4(a[p].$1)};${f4(a[p].$2)};${f4(a[p].$3)};${f4(a[p].$4)};${f4(b[p].$3)};${f4(b[p].$4)};'
                '${f4(a[i].$1)};${f4(a[i].$2)};${f4(b[i].$1)};${f4(b[i].$2)}';
          }
        }
        return 'keine;;;;;;;;;;';
      }
      print('DIV20|${c.id};${c.group};1e-4;${div(1e-4)}');
      print('DIV20|${c.id};${c.group};0.05;${div(0.05)}');
    }
  });
}
