import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/cards/hand_eval.dart';
import 'package:gluckspfennig/games/cards/playing_card.dart';
import 'package:gluckspfennig/games/tisch/tisch_engine.dart';
import 'package:gluckspfennig/games/videopoker/video_poker_engine.dart';

PlayingCard c(int r, [Suit s = Suit.spades]) => PlayingCard(r, s);

void main() {
  test('Red Dog: Abstand, Quoten, Treffer', () {
    expect(redDogAbstand(5, 5), -1);
    expect(redDogAbstand(5, 6), 0);
    expect(redDogAbstand(6, 4), 1);
    expect([1, 2, 3, 4, 11].map(redDogQuote), [5, 4, 2, 1, 1]);
    expect(redDogTrifft(10, 5, 7), isTrue);
    expect(redDogTrifft(10, 5, 10), isFalse);
  });

  test('Lotto: Chancen und Quote rund 70 %', () {
    expect(1 / lottoChance(lottoKlassen.first), closeTo(139838160, 1));
    expect(1 / lottoChance(lottoKlassen[7]), closeTo(63, 1));
    final q = lottoKlassen.fold(0.0, (a, k) => a + k.faktor * lottoChance(k));
    expect(q, inInclusiveRange(0.66, 0.74));
    expect(lottoKlasse(2, false), isNull);
    expect(lottoKlasse(6, true)!.faktor, 1000000);
  });

  test('Kugelbrett: Quote je Stufe unter 100 %', () {
    for (final s in plinkoStufen.keys) {
      expect(plinkoQuote(s), inInclusiveRange(0.94, 0.98), reason: s);
    }
    expect(plinkoAuszahlung(100, 'Wild', 0), 17000);
    expect(plinkoAuszahlung(100, 'Wild', 12), 17000);
  });

  test('Lass es laufen: Quoten', () {
    expect(laufenQuote(evaluateFive([c(10), c(10, Suit.hearts), c(3), c(4), c(7, Suit.clubs)])), 1);
    expect(laufenQuote(evaluateFive([c(9), c(9, Suit.hearts), c(3), c(4), c(7, Suit.clubs)])), 0);
    expect(laufenQuote(evaluateFive([for (var r = 10; r <= 14; r++) c(r)])), 1000);
  });

  test('Pai Gow: Joker, Gültigkeit, Vorschlag', () {
    // Joker füllt die Straße, wird sonst Ass
    expect(paiGowHoch([c(5), c(6, Suit.hearts), paiGowJoker, c(8), c(9)]).category, HandCategory.straight);
    final p = paiGowHoch([c(14), c(6, Suit.hearts), paiGowJoker, c(9, Suit.clubs), c(3)]);
    expect(p.category, HandCategory.pair);
    expect(p.ranks.first, 14);
    expect(paiGowTief([paiGowJoker, c(13)]), paiGowTief([c(14), c(13)]));
    expect(paiGowGueltig([c(2), c(4, Suit.hearts), c(6), c(8), c(10)], [c(3), c(3, Suit.hearts)]), isFalse);
    expect(paiGowGueltig([c(3), c(3, Suit.hearts), c(6), c(8), c(10)], [c(2), c(2, Suit.hearts)]), isTrue);
    final rng = Random(5);
    var e = 0, gleich = 0;
    const n = 1500;
    for (var i = 0; i < n; i++) {
      final d = paiGowDeck(rng);
      final a = d.sublist(0, 7), b = d.sublist(7, 14);
      final wa = paiGowTeilen(a), wb = paiGowTeilen(b);
      List<PlayingCard> t(List<PlayingCard> k, List<int> w, bool klein) => [for (var j = 0; j < 7; j++) if (w.contains(j) == klein) k[j]];
      expect(paiGowGueltig(t(a, wa, false), t(a, wa, true)), isTrue);
      final r = paiGowErgebnis(t(a, wa, false), t(a, wa, true), t(b, wb, false), t(b, wb, true));
      e += r;
      if (r == 0) gleich++;
    }
    // Rund 40 % unentschieden, leichter Vorteil der Bank durch Gleichstände
    expect(gleich / n, inInclusiveRange(0.33, 0.5));
    expect(e / n, inInclusiveRange(-0.08, 0.05));
  });

  test('Video Poker: Bonus und Wilde Zweier', () {
    expect(vpVariants.map((v) => v.id).toSet().length, 3);
    List<PlayingCard> h(List<int> r, [List<int>? s]) => [for (var i = 0; i < 5; i++) c(r[i], Suit.values[(s ?? [0, 1, 2, 3, 0])[i]])];
    String? name(VpVariant v, List<PlayingCard> x) {
      final i = v.index(x);
      return i == null ? null : v.table[i].name;
    }

    final b = vpVariants[1], z = vpVariants[2];
    expect(name(b, h([14, 14, 14, 14, 3])), 'Vier Asse');
    expect(name(b, h([3, 3, 3, 3, 9])), 'Vierling 2 bis 4');
    expect(name(b, h([9, 9, 9, 9, 3])), 'Vierling 5 bis König');
    const f = [0, 0, 0, 0, 0];
    expect(name(z, h([10, 11, 12, 13, 14], f)), 'Royal Flush ohne Zweier');
    expect(name(z, [c(2, Suit.hearts), c(11), c(12), c(13), c(14)]), 'Royal Flush mit Zweier');
    expect(name(z, h([2, 2, 2, 2, 9])), 'Vier Zweier');
    expect(name(z, h([2, 2, 2, 9, 9])), 'Fünfling');
    expect(name(z, [c(2, Suit.hearts), c(5), c(6), c(7), c(9)]), 'Straight Flush');
    expect(name(z, h([2, 9, 9, 9, 4])), 'Vierling');
    expect(name(z, h([2, 9, 9, 4, 4])), 'Full House');
    expect(name(z, [c(2, Suit.hearts), c(5), c(6), c(12), c(9)]), 'Flush');
    expect(name(z, h([2, 14, 3, 4, 5], [1, 0, 2, 3, 0])), 'Straße');
    expect(name(z, h([2, 9, 9, 4, 5], [1, 0, 2, 3, 0])), 'Drilling');
    expect(name(z, h([9, 9, 4, 4, 5])), isNull);
  });
}
