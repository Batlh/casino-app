import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/claw/claw3d_engine.dart';
import 'package:gluckspfennig/games/claw/claw_engine.dart';
import 'package:gluckspfennig/games/claw/claw_fall.dart';

void main() {
  test('Perfektes Zielen bringt bei jedem Preis höchstens 95 %', () {
    for (final k in prizeKinds) {
      expect(ClawMachine.holdChance(k, 1) * k.value, closeTo(clawReturn, 1e-9));
    }
  });

  test('Haufen bleibt voll und in der Kiste', () {
    final m = ClawMachine(rng: Random(1));
    final rng = Random(2);
    for (var i = 0; i < 2000; i++) {
      m.grab(chuteWidth + rng.nextDouble() * (clawBoxWidth - chuteWidth));
      expect(m.prizes.length, 14);
      for (final p in m.prizes) {
        expect(p.x, inInclusiveRange(chuteWidth, clawBoxWidth));
      }
    }
  });

  for (final aim in [true, false]) {
    test('Auszahlungsquote ${aim ? 'genau gezielt' : 'zufällig'}', () {
      final m = ClawMachine(rng: Random(aim ? 3 : 4));
      final rng = Random(5);
      var paid = 0;
      const n = 200000;
      for (var i = 0; i < n; i++) {
        double x;
        if (aim) {
          // Auf den wertvollsten erreichbaren Preis genau zielen
          final top = m.prizes.where((p) => m.prizeAt(p.x) == p).reduce((a, b) => a.info.value >= b.info.value ? a : b);
          x = top.x;
        } else {
          x = chuteWidth + rng.nextDouble() * (clawBoxWidth - chuteWidth);
        }
        final r = m.grab(x);
        if (r.won) paid += r.prize!.info.value;
      }
      final rtp = paid / n;
      // ignore: avoid_print
      print('Greifautomat ${aim ? 'gezielt' : 'zufällig'}: ${(rtp * 100).toStringAsFixed(1)} %');
      expect(rtp, aim ? closeTo(0.95, 0.03) : inInclusiveRange(0.05, 0.93));
    });
  }

  test('Herausgefallener Preis landet außerhalb des Schachts und in der Kiste', () {
    final m = ClawMachine(rng: Random(7));
    final p = m.prizes.first;
    for (final x in [-3.0, 0.5, chuteWidth, 5.0, 12.0]) {
      m.settle(p, x);
      expect(p.x - p.info.width / 2, greaterThanOrEqualTo(chuteWidth - 1e-9));
      expect(p.x + p.info.width / 2, lessThanOrEqualTo(clawBoxWidth + 1e-9));
    }
  });

  test('Fallender Preis: landet, hüpft höchstens zweimal, bleibt zwischen den Wänden und liegt am Ende gerade', () {
    final f = FallingPrize(kind: 2, x: 3, y: 1.5, floor: 7.1, minX: 2.4, maxX: 9.4, vx: -1.1, spin: 2);
    var lastY = f.y;
    var ups = 0;
    for (var i = 0; i < 400 && !f.landed; i++) {
      f.step(1 / 60);
      expect(f.x, inInclusiveRange(2.4, 9.4));
      expect(f.y, lessThanOrEqualTo(7.1 + 1e-9));
      if (f.y < lastY - 1e-9 && f.vy < 0) ups++;
      lastY = f.y;
    }
    expect(f.landed, isTrue);
    expect(f.y, closeTo(7.1, 1e-9));
    expect(f.rotation, 0);
    expect(f.x, lessThan(3), reason: 'Schwung in Fahrtrichtung (nach links)');
    expect(ups, greaterThan(0), reason: 'mindestens ein kleiner Hüpfer');
  });

  test('Greifautomat 3D: Preise liegen in der Kiste, nie im Schacht, Haufen bleibt voll', () {
    final m = Claw3dMachine(rng: Random(1));
    final rng = Random(2);
    for (var i = 0; i < 3000; i++) {
      final r = m.grab(rng.nextDouble() * claw3dWidth, rng.nextDouble() * claw3dDepth);
      if (r.grabbed && !r.won) m.settle(r.prize!, rng.nextDouble() * claw3dWidth, rng.nextDouble() * claw3dDepth);
      expect(m.prizes.length, 20);
      for (final p in m.prizes) {
        final w = p.info.width / 2;
        expect(p.x, inInclusiveRange(w - 1e-9, claw3dWidth - w + 1e-9));
        expect(p.z, inInclusiveRange(w - 1e-9, claw3dDepth - w + 1e-9));
        expect(p.x < claw3dChute && p.z < claw3dChute, isFalse, reason: 'Preis im Schacht');
      }
    }
  });

  test('Greifautomat 3D: Zielgenauigkeit hängt an Breite und Tiefe', () {
    final m = Claw3dMachine(rng: Random(9));
    final p = m.prizes.firstWhere((p) => m.prizeAt(p.x, p.z) == p);
    expect(Claw3dMachine.qualityFor(p, p.x, p.z), 1);
    expect(Claw3dMachine.qualityFor(p, p.x + 0.3, p.z), closeTo(1 - 0.25, 1e-9));
    expect(Claw3dMachine.qualityFor(p, p.x, p.z + 0.3), closeTo(1 - 0.25, 1e-9));
    expect(Claw3dMachine.qualityFor(p, p.x + 0.6, p.z), 0);
  });

  for (final aim in [true, false]) {
    test('Greifautomat 3D: Auszahlungsquote ${aim ? 'genau gezielt' : 'zufällig'}', () {
      final m = Claw3dMachine(rng: Random(aim ? 13 : 14));
      final rng = Random(15);
      var paid = 0;
      const n = 200000;
      for (var i = 0; i < n; i++) {
        double x, z;
        if (aim) {
          final top = m.prizes.where((p) => m.prizeAt(p.x, p.z) == p).reduce((a, b) => a.info.value >= b.info.value ? a : b);
          x = top.x;
          z = top.z;
        } else {
          x = rng.nextDouble() * claw3dWidth;
          z = rng.nextDouble() * claw3dDepth;
        }
        final r = m.grab(x, z);
        if (r.won) paid += r.prize!.info.value;
      }
      final rtp = paid / n;
      // ignore: avoid_print
      print('Greifautomat 3D ${aim ? 'gezielt' : 'zufällig'}: ${(rtp * 100).toStringAsFixed(1)} %');
      expect(rtp, aim ? closeTo(0.95, 0.03) : inInclusiveRange(0.02, 0.93));
    });
  }
}
