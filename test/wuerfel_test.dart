import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/wuerfel/wuerfel_engine.dart';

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
}
