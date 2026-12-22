import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/cards/playing_card.dart';
import 'package:gluckspfennig/games/patience/patience_engine.dart';

void main() {
  List<PlayingCard> alle(FreeCell g) => [
        for (final s in g.spalten) ...s,
        for (final z in g.zellen) if (z != null) z,
        for (final s in Suit.values)
          for (var r = 1; r <= g.ablage[s.index]; r++) PlayingCard(r == 1 ? 14 : r, s),
      ];

  test('FreeCell: zufällig gespielt gehen nie Karten verloren, Zurück stellt alles wieder her', () {
    for (var seed = 0; seed < 30; seed++) {
      final rng = Random(seed);
      final g = FreeCell.neu(rng);
      expect(g.spalten.map((s) => s.length), [7, 7, 7, 7, 6, 6, 6, 6]);
      final anfang = g.toJson()['b'];
      for (var t = 0; t < 200; t++) {
        final m = <(int, int, int)>[
          for (var v = 0; v < 12; v++)
            for (var i = 0; i < (v < 8 ? g.spalten[v].length : 1); i++)
              for (var z = 0; z < 16; z++)
                if (g.darf(v, i, z)) (v, i, z),
        ];
        if (m.isEmpty || g.gewonnen) break;
        final (v, i, z) = m[rng.nextInt(m.length)];
        expect(g.ziehe(v, i, z), isTrue);
        final k = alle(g);
        expect(k.length, 52);
        expect(k.toSet().length, 52);
      }
      final kopie = FreeCell.fromJson(Map<String, dynamic>.from(g.toJson()));
      expect(kopie.toJson()['b'], g.toJson()['b']);
      while (g.kannZurueck) {
        g.zurueck();
      }
      expect(g.toJson()['b'], anfang);
    }
  });

  test('FreeCell: Anzahl der Karten auf einmal', () {
    final g = FreeCell.neu(Random(1));
    expect(g.maximal(0), 5);
    g.spalten[7].clear();
    expect(g.maximal(0), 10);
    expect(g.maximal(7), 5);
    g.zellen[0] = const PlayingCard(5, Suit.hearts);
    expect(g.maximal(0), 8);
  });

  test('Abräum-Patiencen: Aufbau, Spielverlauf, Zurück', () {
    expect(abraeumPlaetze(AbraeumArt.pyramide).length, 28);
    expect(abraeumPlaetze(AbraeumArt.gipfel).length, 28);
    expect(abraeumPlaetze(AbraeumArt.golf).length, 35);
    final gewonnen = <AbraeumArt, int>{};
    for (final art in AbraeumArt.values) {
      for (var seed = 0; seed < 300; seed++) {
        final g = Abraeumer(art, Random(seed));
        expect([for (var i = 0; i < g.tisch.length; i++) if (g.frei(i)) i].length, const {AbraeumArt.pyramide: 7, AbraeumArt.gipfel: 10, AbraeumArt.golf: 7}[art]);
        var schritte = 0;
        while (!g.gewonnen && !g.fest) {
          expect(++schritte, lessThan(500));
          var ok = art == AbraeumArt.pyramide && g.paar(-1);
          for (var i = 0; i < g.tisch.length && !ok; i++) {
            ok = art == AbraeumArt.pyramide ? g.paar(i) : g.lege(i);
            for (var j = -1; art == AbraeumArt.pyramide && j < i && !ok; j++) {
              ok = g.paar(i, j);
            }
          }
          if (!ok) ok = g.ziehe();
          expect(ok, isTrue, reason: 'nicht fest, also muss etwas gehen: $art $seed');
        }
        if (g.gewonnen) gewonnen[art] = (gewonnen[art] ?? 0) + 1;
        while (g.kannZurueck) {
          g.zurueck();
        }
        expect(g.geraeumt, 0);
      }
    }
    // ignore: avoid_print
    print('Einfachste Spielweise gewinnt (von 300): $gewonnen');
  });
}
