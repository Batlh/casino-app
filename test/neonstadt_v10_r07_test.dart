// Neonstadt V10 R07: Halten mit Kontaktprotokoll, gepaart gegen R06.
// Zeilen „H7|“ je Kugel, „HS|“ Zusammenfassungen. Kein künstliches Setzen auf den Flipper:
// Die Kugel kommt aus der Rücklaufgasse oder aus einer echten Rampenfahrt.
// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart';
import 'package:gluckspfennig/games/pinball/neonstadt_v10.dart';
import 'package:gluckspfennig/games/pinball/pinball_layout.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';

const dt = 1 / 120;
const base = neonstadtV10Table;
/// R07 = Kontrolle; R09B = Führung R09B; R10A/B = R09B plus neuer L_A-Endpfad. Basis R06 (R05B-K ohne B-Taschen, R_A tangential).
final variantsR07 = <String, (List<WallSpec>, List<RampSpec>)>{
  // R13A+DachO4 = Arbeitsbasis (Kontrolle), R17A/B/C isoliert (Cortana R17), R16A/B Kandidaten, R15B Diagnose
  'R13A+DachO4': (neonV10ArbeitsbasisGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R17A+DachO4': (neonV10R17AGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R17B+DachO4': (neonV10R17BGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R17C+DachO4': (neonV10R17CGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R16A+DachO4': (neonV10R16AGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R16B+DachO4': (neonV10R16BGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R15B+DachO4': (neonV10R15BGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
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

/// Obere Flipperkante im gehaltenen Anschlag (Cortana R07, aus R04 polygon_up).
class UpperEdge {
  UpperEdge(bool left)
      : ax = left ? 2.9074689031124934 : 9.25 - 2.9074689031124934,
        ay = 15.009910579529464,
        tx = left ? 0.9406103778538968 : -0.9406103778538968,
        ty = -0.33948802198833117,
        nx = left ? -0.33948802198833117 : 0.33948802198833117,
        ny = -0.9406103778538968;
  final double ax, ay, tx, ty, nx, ny;
}

/// Eine Kontaktepisode der Kugel.
class Hit {
  Hit(this.time, this.kind, this.px, this.py, this.nx, this.ny, this.vx, this.vy, this.omega, this.impulse);
  final double time;
  final String kind;
  final double px, py, nx, ny, vx, vy, omega, impulse;
  double? ax, ay; // Geschwindigkeit nach dem Kontakt (nächster Schritt)
  Fixture? fixture; // berührte Fixture (R14-Nachtrag)
  double bx = 0, by = 0; // Kugelmittelpunkt beim Kontakt
}

class Recorder {
  Recorder(this.table, this.guides, this.left);
  final PinballTable table;
  final List<WallSpec> guides;
  final bool left;
  final List<Hit> hits = [];
  final Map<Fixture, double> lastSeen = {};
  // R14: kleinster Abstand Kugelrand–Innenwand bis zum ersten Flipperkontakt
  double minGap = 99, minTime = 0, minBx = 0, minBy = 0, minNx = 0, minNy = 0;
  late final List<Pt> innerPts = (() {
    for (final g in guides) {
      if (g.bounce == 0.3) continue;
      final mx = g.points.map((p) => p.x).reduce((a, b) => a + b) / g.points.length;
      if ((mx < 4.625) == left) return g.points;
    }
    return <Pt>[];
  })();
  double time = 0;
  Vector2 prevV = Vector2.zero();
  double prevOmega = 0;

  String classify(Fixture other, double px, double py) {
    for (final f in table.flippers) {
      if (f.body == other.body) {
        final side = f.spec.left ? 'L' : 'R';
        return other.shape is CircleShape ? 'Fuß $side' : 'Flipper $side';
      }
    }
    // Wände: Führung erkennen über Abstand zum Streckenzug
    for (final g in guides) {
      for (var i = 0; i + 1 < g.points.length; i++) {
        final a = g.points[i], b = g.points[i + 1];
        final dx = b.x - a.x, dy = b.y - a.y;
        final l2 = dx * dx + dy * dy;
        final t = l2 == 0 ? 0.0 : (((px - a.x) * dx + (py - a.y) * dy) / l2).clamp(0.0, 1.0);
        final d = sqrt(pow(px - a.x - t * dx, 2) + pow(py - a.y - t * dy, 2));
        if (d < 0.03) return g.bounce == 0.3 ? 'Führung' : 'Innenwand';
      }
    }
    return 'Wand (${px.toStringAsFixed(1)}, ${py.toStringAsFixed(1)})';
  }

  void onContact(PinballTable t, Contact c, ContactImpulse imp) {
    if (t != table || table.balls.isEmpty) return;
    final ballBody = table.balls.first.body;
    if (ballBody == null) return;
    final Fixture other;
    if (c.fixtureA.body == ballBody) {
      other = c.fixtureB;
    } else if (c.fixtureB.body == ballBody) {
      other = c.fixtureA;
    } else {
      return;
    }
    final last = lastSeen[other];
    lastSeen[other] = time;
    if (last != null && time - last < 2.5 * dt) return; // gleiche Episode
    final wm = WorldManifold();
    c.getWorldManifold(wm);
    var n = wm.normal.clone();
    // Normale von der Fläche zur Kugel
    final p = wm.points[0];
    final toBall = ballBody.position - p;
    if (n.dot(toBall) < 0) n = -n;
    hits.add(Hit(time, classify(other, p.x, p.y), p.x, p.y, n.x, n.y, prevV.x, prevV.y, prevOmega, imp.normalImpulses[0])
      ..fixture = other
      ..bx = ballBody.position.x
      ..by = ballBody.position.y);
  }

  void afterStep() {
    final b = table.balls.isEmpty ? null : table.balls.first.body;
    if (b == null) return;
    for (final h in hits) {
      if (h.ax == null && time > h.time + dt / 2) {
        h.ax = b.linearVelocity.x;
        h.ay = b.linearVelocity.y;
      }
    }
    prevV = b.linearVelocity.clone();
    prevOmega = b.angularVelocity;
    time += dt;
    if (!hits.any((h) => h.kind.startsWith('Flipper') || h.kind.startsWith('Fuß'))) {
      final px = b.position.x, py = b.position.y;
      for (var i = 0; i + 1 < innerPts.length; i++) {
        final a = innerPts[i], c = innerPts[i + 1];
        final dx = c.x - a.x, dy = c.y - a.y;
        final l2 = dx * dx + dy * dy;
        final u = l2 == 0 ? 0.0 : (((px - a.x) * dx + (py - a.y) * dy) / l2).clamp(0.0, 1.0);
        final qx = a.x + u * dx, qy = a.y + u * dy;
        final g = sqrt((px - qx) * (px - qx) + (py - qy) * (py - qy)) - 0.22;
        if (g < minGap) {
          minGap = g;
          minTime = time;
          minBx = px;
          minBy = py;
          minNx = qx;
          minNy = qy;
        }
      }
    }
  }

  String describe(Hit h) {
    final e = UpperEdge(left);
    final sp = sqrt(h.vx * h.vx + h.vy * h.vy);
    var extra = '';
    if (h.kind.startsWith('Flipper')) {
      // gehaltener Flipper: Oberflächengeschwindigkeit ~0 → u = Kugelgeschwindigkeit
      final t = h.vx * e.tx + h.vy * e.ty;
      final nn = -(h.vx * e.nx + h.vy * e.ny);
      final s = (h.px - e.ax) * e.tx + (h.py - e.ay) * e.ty;
      final upper = (h.nx * e.nx + h.ny * e.ny) > 0.9;
      extra = ' ${upper ? 'obere Kante' : 'andere Kante'} s ${f3(s)} t ${f2(t)} n ${f2(nn)} α ${f2(atan2(nn, t) * 180 / pi)}°';
    }
    final post = h.ax == null ? '' : ' → v (${f2(h.ax!)}, ${f2(h.ay!)})';
    return '${f2(h.time)}s ${h.kind} @(${f2(h.px)}, ${f2(h.py)}) v (${f2(h.vx)}, ${f2(h.vy)}) |v| ${f2(sp)} ω ${f2(h.omega)}$extra$post';
  }
}

/// Ergebnis eines Halteversuchs.
class HoldResult {
  bool held = false;
  double heldAt = 0;
  String outcome = '';
  double arrival = 0;
  String firstFlipper = '–';
  String firstDetail = '–';
  bool upperFirst = false;
  List<String> log = [];
  String path = '';
  double? vxLastGuide;
  bool inner = false;
  List<Hit> hits = [];
}

/// Flipper vorher hoch, Kugel kommt an. Gehalten = mind. 0,5 s ununterbrochen < 0,3 WE/s bei gehaltenem Flipper.
HoldResult hold(PinballTable t, bool left, List<WallSpec> guides, {double seconds = 4, void Function(PinballTable)? afterSetup}) {
  final rec = Recorder(t, guides, left);
  current = rec;
  lastRec = rec;
  t.press(left: left, down: true);
  final r = HoldResult();
  var calm = 0.0;
  double? crossX;
  for (var i = 0; i < seconds / dt; i++) {
    t.step(dt);
    t.events.clear();
    rec.afterStep();
    final p = t.ball;
    if (p != null && p.y > 15.6 && crossX == null) crossX = p.x;
    if (p == null || t.ballInLane || p.y > 16.0) {
      final x = crossX ?? p?.x ?? 4.625;
      final viaOut = left ? x < 3.6 : x > 5.65;
      r.outcome = viaOut ? 'verloren (Ausgasse)' : 'verloren (Abfluss Mitte)';
      break;
    }
    calm = t.ballSpeed < 0.3 ? calm + dt : 0;
    if (calm >= 0.5) {
      r.held = true;
      r.heldAt = rec.time;
      r.outcome = 'Halt bei (${f2(p.x)}, ${f2(p.y)})';
      break;
    }
  }
  if (r.outcome.isEmpty) r.outcome = 'nach ${f2(seconds)} s noch in Bewegung';
  final firstF = rec.hits.where((h) => h.kind.startsWith('Flipper') || h.kind.startsWith('Fuß')).toList();
  if (firstF.isNotEmpty) {
    final h = firstF.first;
    r.arrival = sqrt(h.vx * h.vx + h.vy * h.vy);
    r.firstFlipper = h.kind;
    final e = UpperEdge(left);
    r.upperFirst = h.kind.startsWith('Flipper') && (h.nx * e.nx + h.ny * e.ny) > 0.9;
    r.firstDetail = rec.describe(h);
    final after = firstF.skip(1).take(3).map(rec.describe).join(' ; ');
    if (after.isNotEmpty) r.firstDetail += ' ;; danach: $after';
  }
  // gleiche Kontakte in einem Schritt (Nachbarkanten derselben Kette) zusammenfassen
  final hd = <Hit>[];
  r.hits = hd;
  for (final h in rec.hits) {
    if (hd.isNotEmpty && hd.last.kind == h.kind && (h.time - hd.last.time).abs() < 1.5 * dt) continue;
    hd.add(h);
  }
  r.log = hd.take(12).map(rec.describe).toList();
  final iF = hd.indexWhere((h) => h.kind.startsWith('Flipper') || h.kind.startsWith('Fuß'));
  final before = iF < 0 ? hd : hd.sublist(0, iF);
  final guides0 = before.where((h) => h.kind == 'Führung').toList();
  r.inner = before.any((h) => h.kind == 'Innenwand');
  if (guides0.isNotEmpty) r.vxLastGuide = guides0.last.vx.abs();
  r.path = 'Kontakte bis Flipper ${before.length}, Innenwand ${r.inner ? 'ja' : 'nein'}'
      '${guides0.isEmpty ? '' : '; erste Führung: ${rec.describe(guides0.first)}; letzte Führung: ${rec.describe(guides0.last)}'}';
  current = null;
  return r;
}

PinballTable inlaneFeed(TableSpec spec, bool left, double speed, double along, int seed) {
  final t = PinballTable(rng: Random(seed), spec: spec);
  const lx = 1.15, ly = 11.4, ex = 2.994462, ey = 15.19, len = 4.215;
  const ux = (ex - lx) / len, uy = (ey - ly) / len;
  t.debugPlaceBall(left ? lx + ux * along : 9.25 - lx - ux * along, ly + uy * along, (left ? ux : -ux) * speed, uy * speed);
  return t;
}

List<WallSpec> guidesOf(String name) => variantsR07[name]!.$1;

Recorder? current;
Recorder? lastRec;

void main() {
  // Der Listener wird beim Bau eines Tisches angehängt; darum vor allen Tischen setzen.
  setUpAll(() => PinballTable.debugContact = (t, c, i) => current?.onContact(t, c, i));
  tearDownAll(() => PinballTable.debugContact = null);

  test('R13 Halten nach echter Rampenfahrt, Austritt 2,5/3,0/3,5 (4 s fest, 12 s zusätzlich)', () {
    for (final name in variantsR07.keys) {
      final base0 = variant(name);
      for (final r0 in base0.ramps) {
        final left = r0.id == 'links' || r0.id == 'links_innen';
        final parts = <String>[];
        var held = 0;
        for (final ex in [2.5, 3.0, 3.5]) {
          final v0 = sqrt(r0.vx * r0.vx + r0.vy * r0.vy);
          final r = RampSpec(r0.id, r0.a, r0.b, r0.dx, r0.dy, r0.path, r0.vx / v0 * ex, r0.vy / v0 * ex,
              points: r0.points, minSpeed: r0.minSpeed, name: r0.name);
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
          if (!rode) {
            parts.add('${f2(ex)}: kein Fang');
            continue;
          }
          final res = hold(t, left, guidesOf(name), seconds: 12);
          if (res.held && res.heldAt <= 4.0) held++;
          parts.add('${f2(ex)}: Ankunft ${f2(res.arrival)}, ${res.outcome}${res.held ? ' nach ${f2(res.heldAt)} s' : ''}');
        }
        print('HS|Rampe $name ${rampCode[r0.id]} → ${left ? 'L' : 'R'}: $held von 3 (bis 4 s) | ${parts.join(' || ')}');
      }
    }
  });


  test('R07 Halten nach Tempo und Startversatz', () {
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final left in [true, false]) {
        final rows = <String>[];
        var held = 0, n = 0;
        for (final along in [0.0, 0.6, 1.2]) {
          final cells = <String>[];
          for (var v = 1.5; v <= 7.01; v += 0.5) {
            final t = inlaneFeed(spec, left, v, along, 1);
            final r = hold(t, left, guidesOf(name));
            n++;
            if (r.held) held++;
            cells.add('${v.toStringAsFixed(1)}:${r.held ? 'H' : '-'}(${f2(r.arrival)})');
          }
          rows.add('Versatz ${along.toStringAsFixed(1)}: ${cells.join(' ')}');
        }
        print('HS|Raster $name ${left ? 'L' : 'R'}: $held von $n | ${rows.join(' | ')}');
      }
    }
  });

  test('R13 Schussfenster aus echtem Halt, gleiche Halte-Saaten in allen Armen', () {
    // Saaten, die in ALLEN Armen bis 4 s halten (je Seite die ersten drei aus k 0–39)
    final common = <bool, List<(int, double, double)>>{true: [], false: []};
    for (final left in [true, false]) {
      for (var k = 0; k < 40 && common[left]!.length < 3; k++) {
        final rng = Random(700 + k);
        final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
        var all = true;
        for (final name in variantsR07.keys) {
          final r = hold(inlaneFeed(variant(name), left, speed, along, k), left, guidesOf(name));
          if (!r.held) {
            all = false;
            break;
          }
        }
        if (all) common[left]!.add((k, speed, along));
      }
      print('HS|Gemeinsame Halte-Saaten ${left ? 'L' : 'R'}: ${common[left]!.map((c) => c.$1).join(', ')}');
    }
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final left in [true, false]) {
        for (final (seed, sp, al) in common[left]!) {
          // Loslassen ohne Druck: wohin rollt die Kugel?
          final t0 = inlaneFeed(spec, left, sp, al, seed);
          hold(t0, left, guidesOf(name));
          t0.press(left: left, down: false);
          var where = 'liegt nach 3 s noch';
          for (var i = 0; i < 3 / dt; i++) {
            t0.step(dt);
            t0.events.clear();
            final p = t0.ball;
            if (p == null || t0.ballInLane || p.y > 16.3) {
              where = 'ins Aus nach ${f2(i * dt)} s';
              break;
            }
          }
          // Raster: nach dem Halt loslassen, nach d erneut drücken (0–1,4 s: die Kugel rollt vom Fuß erst langsam an)
          final win = <String, int>{};
          final longest = <String, int>{};
          var last = '';
          var run = 0;
          for (var k = 0; k <= 280; k++) {
            final d = k * 0.005;
            final t = inlaneFeed(spec, left, sp, al, seed);
            if (!hold(t, left, guidesOf(name)).held) {
              win['kein Halt'] = (win['kein Halt'] ?? 0) + 1;
              continue;
            }
            t.press(left: left, down: false);
            var time = 0.0;
            var pressed = false, released = false, wentUp = false;
            var res = 'NICHTS';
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
              final b = t.balls.first;
              final evs = [...t.events];
              t.events.clear();
              if (b.ramp != null) {
                res = rampCode[b.ramp!.spec.id]!;
                break;
              }
              final e = evs.where((e) => e.kind == PinballEventKind.saucer || e.kind == PinballEventKind.target).toList();
              if (e.isNotEmpty) {
                res = e.first.kind == PinballEventKind.saucer ? 'CORE' : targetAt(e.first.x, e.first.y);
                break;
              }
              final p = t.ball;
              if (p == null || t.ballInLane || p.y > 16.3) {
                res = 'AUS';
                break;
              }
              final v = b.body?.linearVelocity;
              if (pressed && p.y < 12.5) wentUp = true;
              if (wentUp && v != null && p.y > 13.8 && v.y > 0) break;
            }
            win[res] = (win[res] ?? 0) + 1;
            run = res == last ? run + 1 : 1;
            last = res;
            longest[res] = max(longest[res] ?? 0, run);
          }
          final e = win.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          print('HS|Schuss aus Halt $name ${left ? 'L' : 'R'} (Saat $seed): Loslassen ohne Druck → $where | ${e.map((x) => '${x.key} ${x.value * 5} ms (am Stück ${longest[x.key]! * 5})').join(', ')}');

        }
      }
    }
  });


  test('Dach-Nachtrag: H7 gepaart (Saaten 700+k, k 0–39 je Seite), 12 s', () {
    String n3(double? v) => v == null ? '' : v.toStringAsFixed(3);
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final left in [true, false]) {
        final e = UpperEdge(left);
        for (var k = 0; k < 40; k++) {
          final rng = Random(700 + k);
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          final t = inlaneFeed(spec, left, speed, along, k);
          final r = hold(t, left, guidesOf(name), seconds: 12);
          final iF = r.hits.indexWhere((h) => h.kind.startsWith('Flipper') || h.kind.startsWith('Fuß'));
          final before = iF < 0 ? r.hits : r.hits.sublist(0, iF);
          final inner = before.where((h) => h.kind == 'Innenwand').toList();
          final guides = before.where((h) => h.kind == 'Führung').toList();
          final f = r.hits.where((h) => h.kind.startsWith('Flipper')).toList();
          final h = f.isEmpty ? null : f.first;
          final tg = h == null ? null : h.vx * e.tx + h.vy * e.ty;
          final nn = h == null ? null : -(h.vx * e.nx + h.vy * e.ny);
          final sg = left ? 1.0 : -1.0;
          final lg = guides.isEmpty ? null : guides.last;
          print('P12|$name|${left ? 'L' : 'R'}|$k|${r.held ? 'H' : '-'}|${n3(r.arrival)}|${r.held ? n3(r.heldAt) : ''}|'
              '${inner.isEmpty ? 'nein' : 'ja'}|${inner.isEmpty ? '' : n3(inner.first.py)}|${inner.isEmpty ? '' : n3(inner.last.py)}|'
              '${inner.isEmpty ? '' : n3(inner.first.vx * sg)}|${inner.isEmpty ? '' : n3(inner.first.vy)}|'
              '${inner.isEmpty || inner.first.ax == null ? '' : n3(inner.first.ax! * sg)}|${inner.isEmpty || inner.first.ay == null ? '' : n3(inner.first.ay)}|'
              '${lg == null ? '' : n3(lg.vx * sg)}|${lg == null || lg.ax == null ? '' : n3(lg.ax! * sg)}|${n3(tg)}|${n3(nn)}|${r.outcome}');
        }
      }
    }
  });


  test('R32-Diagnose: Wiederholungen und kleine symmetrische Störungen', () {
    String n4(double? v) => v == null ? '' : v.toStringAsFixed(4);
    final rng = Random(700 + 32);
    final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
    print('R32|Grundzustand: Seite R, Tempo ${n4(speed)}, Versatz ${n4(along)}');
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      final e = UpperEdge(false);
      String one(double sp, double al) {
        final t = inlaneFeed(spec, false, sp, al, 32);
        final r = hold(t, false, guidesOf(name), seconds: 12);
        final f = r.hits.where((h) => h.kind.startsWith('Flipper')).toList();
        final h = f.isEmpty ? null : f.first;
        final tg = h == null ? null : h.vx * e.tx + h.vy * e.ty;
        final held4 = r.held && r.heldAt <= 4.0;
        return '${held4 ? 'H' : r.held ? 'h' : '-'} Ank ${n4(r.arrival)} t ${n4(tg)} ${r.held ? 'Halt ${n4(r.heldAt)} s' : r.outcome}';
      }
      final reps = [for (var i = 0; i < 3; i++) one(speed, along)];
      print('R32|$name|Wiederholung 3×: ${reps.toSet().length == 1 ? 'identisch' : 'ABWEICHEND'} | ${reps.first}');
      var held = 0, n = 0;
      final parts = <String>[];
      for (final d in [1e-5, 1e-4, 1e-3]) {
        for (final (ds, da, lab) in [(d, 0.0, 'Tempo+'), (-d, 0.0, 'Tempo−'), (0.0, d, 'Versatz+'), (0.0, -d, 'Versatz−')]) {
          final r = one(speed + ds, along + da);
          n++;
          if (r.startsWith('H')) held++;
          parts.add('${d.toStringAsExponential(0)} $lab: $r');
        }
      }
      print('R32|$name|Störungen: $held von $n gehalten | ${parts.join(' || ')}');
    }
  });


  test('H7-Störungen: alle 80 Saaten, 12 symmetrische Störungen (4 s)', () {
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final left in [true, false]) {
        for (var k = 0; k < 40; k++) {
          final rng = Random(700 + k);
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          bool one(double sp, double al) {
            final r = hold(inlaneFeed(spec, left, sp, al, k), left, guidesOf(name));
            return r.held && r.heldAt <= 4.0;
          }
          final base = one(speed, along);
          final pat = StringBuffer();
          for (final d in [1e-5, 1e-4, 1e-3]) {
            for (final (ds, da) in [(d, 0.0), (-d, 0.0), (0.0, d), (0.0, -d)]) {
              pat.write(one(speed + ds, along + da) ? 'H' : '-');
            }
          }
          print('PT|$name|${left ? 'L' : 'R'}|$k|${base ? 'H' : '-'}|$pat');
        }
      }
    }
  });


  test('R14-Export: 800 Gassenstarts, R13A und Arbeitsbasis R13A+O4', () {
    String n4(double? v) => v == null ? '' : v.toStringAsFixed(4);
    String hitStr(Hit? h, double sg) {
      if (h == null) return ';;;;;;;;';
      final sp = sqrt(h.vx * h.vx + h.vy * h.vy);
      final inc = sp == 0 ? 0.0 : asin(((h.vx * h.nx + h.vy * h.ny).abs() / sp).clamp(0.0, 1.0)) * 180 / pi;
      return '${n4(h.time)};${n4(h.px)};${n4(h.py)};${n4(h.vx * sg)};${n4(h.vy)};${n4(h.ax == null ? null : h.ax! * sg)};${n4(h.ay)};${n4(inc)};${n4(h.nx * sg)},${n4(h.ny)}';
    }
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final left in [true, false]) {
        final e = UpperEdge(left);
        final sg = left ? 1.0 : -1.0;
        for (var k = 0; k < 400; k++) {
          final rng = Random(700 + k);
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          final t = inlaneFeed(spec, left, speed, along, k);
          const lx = 1.15, ly = 11.4, ex = 2.994462, ey = 15.19, len = 4.215;
          final p0 = Pt(left ? lx + (ex - lx) / len * along : 9.25 - lx - (ex - lx) / len * along, ly + (ey - ly) / len * along);
          final r = hold(t, left, guidesOf(name), seconds: 12);
          final rec = lastRec!;
          final iF = r.hits.indexWhere((h) => h.kind.startsWith('Flipper') || h.kind.startsWith('Fuß'));
          final before = iF < 0 ? r.hits : r.hits.sublist(0, iF);
          final guides = before.where((h) => h.kind == 'Führung').toList();
          final inner = before.where((h) => h.kind == 'Innenwand').toList();
          final fh = iF < 0 ? null : r.hits[iF];
          final fs = fh == null ? null : (fh.px - e.ax) * e.tx + (fh.py - e.ay) * e.ty;
          final ft = fh == null ? null : fh.vx * e.tx + fh.vy * e.ty;
          final fn = fh == null ? null : -(fh.vx * e.nx + fh.vy * e.ny);
          print('X14|$name;${left ? 'L' : 'R'};$k;${n4(speed)};${n4(along)};${n4(p0.x)};${n4(p0.y)};'
              '${r.held && r.heldAt <= 4.0 ? 'H' : r.held ? 'h' : '-'};${r.held ? n4(r.heldAt) : ''};${n4(r.arrival)};${r.outcome};'
              '${guides.length};${hitStr(guides.isEmpty ? null : guides.first, sg)};${hitStr(guides.isEmpty ? null : guides.last, sg)};'
              '${inner.length};${n4(rec.minGap)};${n4(rec.minTime)};${n4(rec.minBx)};${n4(rec.minBy)};${n4(rec.minNx)};${n4(rec.minNy)};'
              '${fh?.kind ?? ''};${n4(fs)};${n4(ft)};${n4(fn)}');
        }
      }
    }
  });


  test('R14-Nachtrag: die 43 Fälle mit Fixture-ID, Segment, Kugelmitte und Kontaktpunkt', () {
    const ids = <String>['L9', 'L53', 'L80', 'L94', 'L102', 'L111', 'L146', 'L150', 'L156', 'L246', 'L268', 'L276', 'L278', 'L294', 'L320', 'L329', 'L338', 'L355', 'L370', 'L380', 'L390', 'R9', 'R53', 'R78', 'R80', 'R94', 'R102', 'R111', 'R146', 'R150', 'R156', 'R246', 'R268', 'R276', 'R278', 'R294', 'R320', 'R329', 'R338', 'R355', 'R370', 'R380', 'R390'];
    String n4(double? v) => v == null ? '' : v.toStringAsFixed(4);
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final id in ids) {
        final left = id.startsWith('L');
        final k = int.parse(id.substring(1));
        final rng = Random(700 + k);
        final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
        final t = inlaneFeed(spec, left, speed, along, k);
        final fid = <Fixture, int>{};
        var n = 0;
        for (final b in t.debugWorld.bodies) {
          for (final f in b.fixtures) {
            fid[f] = n++;
          }
        }
        final r = hold(t, left, guidesOf(name), seconds: 12);
        final iF = r.hits.indexWhere((h) => h.kind.startsWith('Flipper') || h.kind.startsWith('Fuß'));
        final before = iF < 0 ? r.hits : r.hits.sublist(0, iF);
        final guides = before.where((h) => h.kind == 'Führung').toList();
        String one(String lab, Hit? h) {
          if (h == null) return '$lab;;;;;;;;;;;';
          final f = h.fixture!;
          final sh = f.shape;
          var seg = '';
          if (sh is EdgeShape) {
            seg = '${n4(sh.vertex1.x)};${n4(sh.vertex1.y)};${n4(sh.vertex2.x)};${n4(sh.vertex2.y)}';
          } else {
            seg = '${sh.runtimeType};;;';
          }
          return '$lab;${fid[f]};$seg;${n4(f.restitution)};${n4(h.time)};${n4(h.bx)};${n4(h.by)};${n4(h.px)};${n4(h.py)}';
        }
        for (var gi = 0; gi < guides.length; gi++) {
          print('N14|$name;$id;${one('Führung ${gi + 1} von ${guides.length}', guides[gi])}');
        }
        print('N14|$name;$id;${one('Flipper', iF < 0 ? null : r.hits[iF])}');
      }
    }
  });

}
