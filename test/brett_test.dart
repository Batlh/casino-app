import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/brett/brett_engine.dart';

void main() {
  test('Kalaha: säen, nochmal, schlagen, Ende; Steine bleiben erhalten', () {
    var g = Kalaha();
    g.ziehe(2);
    expect(g.feld, [4, 4, 0, 5, 5, 5, 1, 4, 4, 4, 4, 4, 4, 0]);
    expect(g.dran, 0, reason: 'letzter Stein im eigenen Kalaha');
    g = Kalaha.von([0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 1, 0], 0)..ziehe(1);
    expect(g.feld[6], 6);
    expect(g.dran, 1);
    // Das Kalaha des Gegners wird übersprungen
    g = Kalaha.von([0, 3, 0, 0, 0, 8, 0, 1, 1, 1, 1, 1, 1, 0], 0)..ziehe(5);
    expect(g.feld[13], 0);
    final rng = Random(2);
    for (var p = 0; p < 40; p++) {
      final k = Kalaha();
      var n = 0;
      while (!k.vorbei) {
        k.ziehe(k.zuege()[rng.nextInt(k.zuege().length)]);
        expect(k.feld.reduce((a, b) => a + b), 48);
        expect(++n, lessThan(400));
      }
    }
  });

  test('Kalaha: der schwere Computer schlägt Zufall fast immer', () {
    final rng = Random(4);
    var siege = 0;
    for (var p = 0; p < 10; p++) {
      final k = Kalaha();
      while (!k.vorbei) {
        k.ziehe(k.dran == 0 ? Kalaha.bot(k, 1, rng) : k.zuege()[rng.nextInt(k.zuege().length)]);
      }
      if (k.feld[6] > k.feld[13]) siege++;
    }
    expect(siege, greaterThanOrEqualTo(9));
  });

  test('Domino: Partien enden, Kette stimmt, 28 Steine', () {
    for (var seed = 0; seed < 200; seed++) {
      final g = Domino(2 + seed % 3, Random(seed));
      var n = 0;
      while (g.sieger < 0) {
        expect(++n, lessThan(300));
        final z = g.bot();
        z == null ? expect(g.zieheOderPasse(), isTrue) : expect(g.lege(z.$1, anLinks: z.$2), isTrue);
        for (var i = 0; i + 1 < g.kette.length; i++) {
          expect(g.kette[i].b, g.kette[i + 1].a);
        }
        expect(g.kette.length + g.stapel.length + g.haende.fold(0, (a, h) => a + h.length), 28);
      }
    }
  });

  test('Schiffe: Aufstellung ohne Berührung, Computer versenkt alles in vernünftiger Zeit', () {
    final schnitt = <double>[];
    for (var stufe = 0; stufe < 3; stufe++) {
      var summe = 0;
      for (var seed = 0; seed < 60; seed++) {
        final rng = Random(seed);
        final f = Flotte()..zufall(rng);
        expect(f.schiffe.map((s) => s.length), Flotte.laengen);
        for (var i = 0; i < 5; i++) {
          expect(f.frei(f.schiffe[i], ohne: i), isTrue);
        }
        var n = 0;
        while (!f.alleWeg) {
          final z = f.zielen(stufe, rng);
          expect(f.schuesse.contains(z), isFalse);
          f.schiesse(z);
          expect(++n, lessThanOrEqualTo(100));
        }
        summe += n;
      }
      schnitt.add(summe / 60);
    }
    // ignore: avoid_print
    print('Schüsse im Schnitt je Stufe: $schnitt');
    expect(schnitt[0], greaterThan(schnitt[2]));
  });

  test('Xiangqi: Startzüge, Regeln der Steine, Matt', () {
    int perft(Xiangqi g, int t) {
      if (t == 0) return 1;
      var n = 0;
      for (var i = 0; i < 90; i++) {
        for (final z in g.zuegeVon(i)) {
          n += t == 1 ? 1 : perft(Xiangqi.von([...g.feld], g.rot)..ziehe(i, z), t - 1);
        }
      }
      return n;
    }

    // Bekannte Werte für die Grundstellung
    expect(perft(Xiangqi(), 1), 44);
    expect(perft(Xiangqi(), 2), 1920);
    expect(perft(Xiangqi(), 3), 79666);
  });

  test('Xiangqi: Computer findet das Matt in einem und spielt nur erlaubte Züge', () {
    final f = List.filled(90, 0);
    f[4] = -1; // Feldherr Schwarz auf e10
    f[9] = 5; // Wagen beherrscht die zweite Reihe
    f[82] = 5; // zweiter Wagen gibt oben Matt
    f[84] = 1;
    final g = Xiangqi.von(f, true);
    final z = g.bot(1, Random(1))!;
    g.ziehe(z.$1, z.$2);
    expect(g.matt, isTrue);
    final rng = Random(3);
    final s = Xiangqi();
    for (var i = 0; i < 40 && !s.matt && !s.remis; i++) {
      final m = s.bot(i.isEven ? 1 : 0, rng)!;
      expect(s.zuegeVon(m.$1), contains(m.$2));
      s.ziehe(m.$1, m.$2);
      expect(s.schach(!s.rot), isFalse);
    }
    final t = Stopwatch()..start();
    s.bot(2, rng);
    // ignore: avoid_print
    print('Stufe schwer: ${t.elapsedMilliseconds} ms');
  });
}
