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
  'R07': (neonV10R07GuideWalls, const []),
  'R10A': (neonV10R09BGuideWalls, const [neonV10R10ARampLA]),
  'R11A': (neonV10R09BGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
};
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
        if (!neonV10R04BPockets.contains(w) && !neonV10GuideWalls.contains(w)) w,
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
}

class Recorder {
  Recorder(this.table, this.guides, this.left);
  final PinballTable table;
  final List<WallSpec> guides;
  final bool left;
  final List<Hit> hits = [];
  final Map<Fixture, double> lastSeen = {};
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
    hits.add(Hit(time, classify(other, p.x, p.y), p.x, p.y, n.x, n.y, prevV.x, prevV.y, prevOmega, imp.normalImpulses[0]));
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
}

/// Flipper vorher hoch, Kugel kommt an. Gehalten = mind. 0,5 s ununterbrochen < 0,3 WE/s bei gehaltenem Flipper.
HoldResult hold(PinballTable t, bool left, List<WallSpec> guides, {double seconds = 4, void Function(PinballTable)? afterSetup}) {
  final rec = Recorder(t, guides, left);
  current = rec;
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

void main() {
  // Der Listener wird beim Bau eines Tisches angehängt; darum vor allen Tischen setzen.
  setUpAll(() => PinballTable.debugContact = (t, c, i) => current?.onContact(t, c, i));
  tearDownAll(() => PinballTable.debugContact = null);

  test('R07 Halten aus der Rücklaufgasse (40 je Seite, Saaten wie R04–R06)', () {
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final left in [true, false]) {
        var held = 0, upper = 0;
        final bands = <String, List<int>>{};
        final fam = <String, List<double>>{};
        final innerCnt = <String, List<int>>{};
        for (var k = 0; k < 40; k++) {
          final rng = Random(700 + k);
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          final t = inlaneFeed(spec, left, speed, along, k);
          final r = hold(t, left, guidesOf(name));
          if (r.held) held++;
          if (r.upperFirst) upper++;
          final band = r.arrival < 3.5 ? '<3,5' : (r.arrival < 5 ? '3,5–5' : (r.arrival < 7 ? '5–7' : '≥7'));
          bands.putIfAbsent(band, () => [0, 0]);
          bands[band]![1]++;
          if (r.held) bands[band]![0]++;
          final key = '$band ${r.held ? 'gehalten' : 'verloren'}';
          if (r.vxLastGuide != null) fam.putIfAbsent(key, () => []).add(r.vxLastGuide!);
          innerCnt.putIfAbsent(key, () => [0, 0]);
          innerCnt[key]![1]++;
          if (r.inner) innerCnt[key]![0]++;
          const lx = 1.15, ly = 11.4, len = 4.215;
          const ux = (2.994462 - lx) / len, uy = (15.19 - ly) / len;
          final inj = 'x ${(left ? lx + ux * along : 9.25 - lx - ux * along).toStringAsFixed(6)} y ${(ly + uy * along).toStringAsFixed(6)} '
              'vx ${((left ? ux : -ux) * speed).toStringAsFixed(6)} vy ${(uy * speed).toStringAsFixed(6)}';
          print('H7|$name|${left ? 'L' : 'R'}|$k|Start ${f2(speed)}/${f2(along)} [$inj]|Ankunft ${f2(r.arrival)} an ${r.firstFlipper}|${r.outcome}|Erster Flipperkontakt: ${r.firstDetail}|${r.path}|${r.log.join(' ; ')}');
        }
        double med(List<double> v) => (v..sort())[v.length ~/ 2];
        print('HS|Halten $name ${left ? 'L' : 'R'}: $held von 40 | erster Flipperkontakt an oberer Kante: $upper | nach Ankunftstempo: ${bands.entries.map((e) => '${e.key}: ${e.value[0]}/${e.value[1]}').join(', ')}'
            ' | |vx| vor letzter Führung (Median): ${fam.entries.map((e) => '${e.key} ${f2(med(e.value))}').join(', ')}'
            ' | mit Innenwand: ${innerCnt.entries.map((e) => '${e.key} ${e.value[0]}/${e.value[1]}').join(', ')}');
      }
    }
  });

  test('R07 Halten nach echter Rampenfahrt', () {
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final r in spec.ramps) {
        final left = r.id == 'links' || r.id == 'links_innen';
        final parts = <String>[];
        var held = 0;
        for (final entry in [11.0, 12.0, 13.0]) {
          final t = PinballTable(rng: Random(4), spec: spec);
          final mx = (r.a.x + r.b.x) / 2, my = (r.a.y + r.b.y) / 2;
          final d = sqrt(r.dx * r.dx + r.dy * r.dy);
          t.debugPlaceBall(mx - r.dx / d * 0.3, my - r.dy / d * 0.3, r.dx / d * entry, r.dy / d * entry);
          // fahren lassen bis zur Ausfahrt
          var rode = false;
          for (var i = 0; i < 6 / dt; i++) {
            t.step(dt);
            t.events.clear();
            if (t.balls.first.ramp != null) rode = true;
            if (rode && t.balls.first.ramp == null) break;
          }
          if (!rode) {
            parts.add('${f2(entry)}: kein Fang');
            continue;
          }
          final res = hold(t, left, guidesOf(name));
          if (res.held) held++;
          parts.add('${f2(entry)}: Ankunft ${f2(res.arrival)} an ${res.firstFlipper}, ${res.outcome} [${res.log.take(4).join(' ; ')}]');
        }
        print('HS|Rampe $name ${rampCode[r.id]} → ${left ? 'L' : 'R'}: $held von 3 | ${parts.join(' || ')}');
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

  test('R07 Loslassen und gezielter Schuss aus echtem Halt', () {
    for (final name in variantsR07.keys) {
      final spec = variant(name);
      for (final left in [true, false]) {
        // erste Saat, die hält
        int? seed;
        double sp = 0, al = 0;
        for (var k = 0; k < 40 && seed == null; k++) {
          final rng = Random(700 + k);
          final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
          if (hold(inlaneFeed(spec, left, speed, along, k), left, guidesOf(name)).held) {
            seed = k;
            sp = speed;
            al = along;
          }
        }
        if (seed == null) {
          print('HS|Schuss aus Halt $name ${left ? 'L' : 'R'}: kein Halt gefunden');
          continue;
        }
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
          hold(t, left, guidesOf(name));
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
  });


  test('R11A: L_B/R_B-Rücklauf zeitaufgelöst und Austrittstempi', () {
    final spec = variant('R10A');
    RampSpec rampOf(TableSpec t, String id) => t.ramps.firstWhere((r) => r.id == id);
    final lb = rampOf(spec, 'links_innen'), rb = rampOf(spec, 'rechts_innen');
    TableSpec withRamp(RampSpec r) => TableSpec(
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
          ramps: [for (final x in spec.ramps) x.id == r.id ? r : x],
          missions: spec.missions,
          locksForMultiball: 99,
        );
    RampSpec copy(RampSpec r, {List<Pt>? path, double? vx, double? vy}) => RampSpec(r.id, r.a, r.b, r.dx, r.dy, path ?? r.path,
        vx ?? r.vx, vy ?? r.vy, points: r.points, minSpeed: r.minSpeed, name: r.name);
    // Diagnosearm: R_B-Ausfahrt gespiegelt (x' = 9,25 − x) an das Ende des L_B-Pfads angehängt
    final rbEnd = rb.path.last;
    final mirror = copy(lb, path: [...lb.path, Pt(9.25 - rbEnd.x, rbEnd.y)], vx: -rb.vx, vy: rb.vy);
    print('R11|Ausfahrt L_B: Punkt (${lb.path.last.x}, ${lb.path.last.y}) v (${lb.vx}, ${lb.vy}) | R_B: (${rbEnd.x}, ${rbEnd.y}) v (${rb.vx}, ${rb.vy}) | Spiegelarm L_B: (${9.25 - rbEnd.x}, ${rbEnd.y}) v (${-rb.vx}, ${rb.vy})');
    final s11 = variant('R11A');
    final arms = <String, (TableSpec, RampSpec, bool)>{
      'L_B R10A': (spec, lb, true),
      'R_B R10A': (spec, rb, false),
      'L_B R11A': (s11, rampOf(s11, 'links_innen'), true),
    };
    for (final e in arms.entries) {
      final (s2, r, left) = e.value;
      // zeitaufgelöst: echte Fahrt derselben Kugel, Flipper gehalten
      final t = PinballTable(rng: Random(4), spec: s2);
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
      final rec = Recorder(t, guidesOf('R10A'), left);
      current = rec;
      t.press(left: left, down: true);
      var calm = 0.0;
      var end = 'nach 2,5 s noch in Bewegung';
      for (var i = 0; i < 2.5 / dt; i++) {
        final n0 = rec.hits.length;
        t.step(dt);
        t.events.clear();
        rec.afterStep();
        final b = t.balls.first.body;
        final p = t.ball;
        if (p == null || b == null || t.ballInLane || p.y > 16.0) {
          end = 'verloren bei (${p == null ? '-' : '${f3(p.x)}, ${f3(p.y)}'})';
          break;
        }
        final v = b.linearVelocity;
        final newHits = rec.hits.sublist(n0).map((h) => h.kind).toSet().join('+');
        if (i % 2 == 0 || newHits.isNotEmpty) {
          print('R11T|${e.key}|${f3(rec.time)}|${f3(p.x)}|${f3(p.y)}|${f3(v.x)}|${f3(v.y)}|${f2(b.angularVelocity)}|$newHits');
        }
        calm = t.ballSpeed < 0.3 ? calm + dt : 0;
        if (calm >= 0.5) {
          end = 'Halt bei (${f3(p.x)}, ${f3(p.y)})';
          break;
        }
      }
      current = null;
      print('R11|${e.key}|Ergebnis: $end|Kontakte: ${rec.hits.take(10).map(rec.describe).join(' ; ')}');
      // Austrittstempi als getrennte Diagnose (Richtung fest)
      final parts = <String>[];
      for (final speed in [2.0, 2.5, 3.0, 3.5, 4.0]) {
        final v0 = sqrt(r.vx * r.vx + r.vy * r.vy);
        final r2 = copy(r, vx: r.vx / v0 * speed, vy: r.vy / v0 * speed);
        final t2 = PinballTable(rng: Random(4), spec: TableSpec(
          id: s2.id, name: s2.name, blurb: s2.blurb, theme: s2.theme, walls: s2.walls, flippers: s2.flippers,
          bumpers: s2.bumpers, slings: s2.slings, lanes: s2.lanes, targets: s2.targets, saucers: s2.saucers,
          ramps: [for (final x in s2.ramps) x.id == r.id ? r2 : x], missions: s2.missions, locksForMultiball: 99));
        t2.debugPlaceBall(mx - r.dx / d * 0.3, my - r.dy / d * 0.3, r.dx / d * 12, r.dy / d * 12);
        var rode2 = false;
        for (var i = 0; i < 6 / dt; i++) {
          t2.step(dt);
          t2.events.clear();
          if (t2.balls.first.ramp != null) rode2 = true;
          if (rode2 && t2.balls.first.ramp == null) break;
        }
        final res = hold(t2, left, guidesOf('R10A'));
        parts.add('${speed.toStringAsFixed(1)} WE/s: Ankunft ${f2(res.arrival)}, ${res.outcome}, erster Flipperkontakt ${res.firstDetail.split(' ;; ').first}');
      }
      print('R11|${e.key}|Austrittstempi: ${parts.join(' || ')}');
    }
  });

}
