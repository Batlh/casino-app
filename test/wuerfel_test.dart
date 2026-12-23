import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/wuerfel/wuerfel_engine.dart';
import 'package:gluckspfennig/games/wuerfel/wuerfel_partien.dart';

void main() {
  test('Zehntausend: Wertung', () {
    expect(zehntausendPunkte([1]), 100);
    expect(zehntausendPunkte([5, 5]), 100);
    expect(zehntausendPunkte([2]), 0);
    expect(zehntausendPunkte([1, 2]), 0);
    expect(zehntausendPunkte([1, 1, 1]), 1000);
    expect(zehntausendPunkte([4, 4, 4]), 400);
    expect(zehntausendPunkte([4, 4, 4, 4]), 800);
    expect(zehntausendPunkte([1, 1, 1, 1, 1, 1]), 8000);
    expect(zehntausendPunkte([1, 2, 3, 4, 5, 6]), 1500);
    expect(zehntausendPunkte([2, 2, 3, 3, 6, 6]), 1000);
    expect(zehntausendPunkte([2, 2, 2, 5, 1]), 350);
    expect(zehntausendBeste([2, 3, 4, 6]), isEmpty);
    expect(zehntausendBeste([2, 5, 1, 3]), [1, 2]);
  });

  test('Mäxchen: Rangfolge und Computer', () {
    expect(maexchenFolge.length, 21);
    expect(maexchenFolge.toSet().length, 21);
    expect(maexchenFolge.first, 31);
    expect(maexchenFolge[13], 65);
    expect(maexchenFolge[14], 11);
    expect(maexchenFolge.last, 21);
    expect(maexchenWert(1, 2), 21);
    final rng = Random(1);
    for (var min = 0; min <= 20; min++) {
      for (var t = 0; t < 200; t++) {
        final a = maexchenAnsage(maexchenWert(1 + rng.nextInt(6), 1 + rng.nextInt(6)), min, rng);
        expect(a, inInclusiveRange(min, 20));
      }
    }
    int z(int r) => [for (var i = 0; i < 2000; i++) maexchenZweifel(r, -5, rng)].where((x) => x).length;
    expect(z(2), lessThan(200));
    expect(z(19), greaterThan(1300));
  });

  test('Schocken: Rangfolge, Deckel, Gleichstand', () {
    int w(List<int> x) => schockWert(x).wert;
    final folge = [[1, 1, 1], [1, 6, 1], [1, 1, 2], [6, 6, 6], [2, 2, 2], [4, 5, 6], [1, 2, 3], [6, 6, 5], [6, 5, 5], [6, 5, 1], [3, 2, 2], [2, 2, 1]];
    for (var i = 0; i + 1 < folge.length; i++) {
      expect(w(folge[i]), greaterThan(w(folge[i + 1])), reason: '${folge[i]} gegen ${folge[i + 1]}');
    }
    expect(schockWert([1, 1, 5]).deckel, 5);
    expect(schockWert([3, 3, 3]).deckel, 3);
    expect(schockWert([3, 1, 2]).deckel, 2);
    expect(schockBesser((w: [6, 5, 4], wuerfe: 1, platz: 2), (w: [4, 5, 6], wuerfe: 2, platz: 0)), isTrue);
    expect(schockBesser((w: [6, 5, 4], wuerfe: 2, platz: 2), (w: [4, 5, 6], wuerfe: 2, platz: 0)), isFalse);
  });

  test('Partien laufen bis zum Ende und lassen sich nachspielen', () {
    for (var seed = 0; seed < 60; seed++) {
      for (final neu in <WuerfelPartie Function()>[
        () => Zehntausend(2 + seed % 3, Random(seed)),
        () => Maexchen(2 + seed % 3, Random(seed)),
        () => Schocken(2 + seed % 3, Random(seed)),
      ]) {
        final g = neu();
        for (var i = 0; !g.vorbei; i++) {
          final n = g.actionLog.length;
          g.botSchritt();
          expect(g.actionLog.length, n + 1, reason: '${g.runtimeType} hängt fest');
          expect(i, lessThan(6000));
          if (g is Schocken && !g.vorbei) expect(g.deckel.fold(g.stapel, (int a, d) => a + d), Schocken.deckelGesamt);
        }
        final h = neu();
        for (final a in g.actionLog) {
          expect(h.tue(a), isTrue);
        }
        expect(h.sieger, g.sieger);
        expect(h.wurf, g.wurf);
      }
    }
  });

  test('Unerlaubte Züge werden abgelehnt', () {
    final z = Zehntausend(2, Random(1));
    expect(z.sichere([]), isFalse);
    expect(z.wirf([0]), isFalse);
    final m = Maexchen(2, Random(1));
    expect(m.zweifle(), isFalse);
    expect(m.sage(3), isFalse);
    m.wirf();
    expect(m.wirf(), isFalse);
    expect(m.sage(20), isTrue);
    expect(m.wirf(), isFalse, reason: 'Mäxchen lässt sich nicht überbieten');
    final s = Schocken(2, Random(1));
    expect(s.stehe(), isFalse);
    expect(s.wirf([1]), isFalse);
    expect(s.wirf([]), isTrue);
    expect(s.wirf([0, 1, 2]), isFalse);
    expect(s.actionLog.length, 1);
  });
}
