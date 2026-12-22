import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/cards/playing_card.dart';
import 'package:gluckspfennig/games/lege/canasta_engine.dart';
import 'package:gluckspfennig/games/lege/elf_engine.dart';
import 'package:gluckspfennig/games/lege/rommee_engine.dart';
import 'package:gluckspfennig/games/pikdame/pd_engine.dart' show PdCard;

void main() {
  var id = 1000;
  PdCard k(int r, Suit s) => PdCard(r, s, id++);
  PdCard j() => PdCard.joker(id++);

  test('Rommé: gültige Auslagen', () {
    expect(rommeeAuslage([k(7, Suit.hearts), k(7, Suit.clubs), k(7, Suit.spades)], 0), isNotNull);
    expect(rommeeAuslage([k(7, Suit.hearts), k(7, Suit.hearts), k(7, Suit.spades)], 0), isNull);
    expect(rommeeAuslage([k(7, Suit.hearts), k(8, Suit.hearts), j()], 0), isNotNull);
    expect(rommeeAuslage([k(7, Suit.hearts), k(8, Suit.clubs), k(9, Suit.hearts)], 0), isNull);
    final a = rommeeAuslage([k(14, Suit.hearts), k(2, Suit.hearts), k(3, Suit.hearts)], 0)!;
    expect(auslageAugen(a), 6);
    expect(auslageAugen(rommeeAuslage([k(12, Suit.hearts), k(13, Suit.hearts), k(14, Suit.hearts)], 0)!), 31);
    expect(auslageAugen(rommeeAuslage([k(12, Suit.hearts), k(12, Suit.clubs), j()], 0)!), 30);
  });

  test('Rommé: 150 Runden, keine Karte geht verloren, meist macht jemand aus', () {
    var aus = 0;
    for (var s = 0; s < 150; s++) {
      final g = Rommee(2 + s % 3, Random(s), 0);
      var n = 0;
      while (!g.vorbei) {
        expect(++n, lessThan(400));
        final p = g.dran;
        g.bot();
        final alle = [...g.stapel, ...g.ablage, for (final h in g.hand) ...h, for (final m in g.tisch) ...m.cards];
        expect(alle.length, 110);
        expect(alle.toSet().length, 110);
        expect(g.pflicht, isNull);
        if (!g.vorbei) expect(g.dran, isNot(p));
        for (final m in g.tisch) {
          expect(rommeeAuslage(m.cards, 0), isNotNull);
        }
      }
      if (g.sieger >= 0) aus++;
    }
    // ignore: avoid_print
    print('Rommé: $aus von 150 Runden ausgemacht');
    expect(aus, greaterThan(110));
  });

  test('Rommé: Ablagekarte muss ausgelegt werden, Zurücknehmen stellt alles her', () {
    final g = Rommee(2, Random(3), 0);
    final h = [...g.hand[0]], a = [...g.ablage];
    g.nimmAblage();
    expect(g.sperre(), contains('Ablage'));
    expect(g.wirf(g.hand[0].first), isFalse);
    g.zurueck();
    expect(g.hand[0], h);
    expect(g.ablage, a);
    expect(g.gezogen, isFalse);
  });

  test('Canasta: Regeln der Auslage', () {
    expect(Canasta.gueltig([k(8, Suit.hearts), k(8, Suit.clubs), j()]), isTrue);
    expect(Canasta.gueltig([k(8, Suit.hearts), j(), j()]), isFalse);
    expect(Canasta.gueltig([k(3, Suit.clubs), k(3, Suit.spades), k(3, Suit.clubs)]), isFalse);
    expect(Canasta.gueltig([k(8, Suit.hearts), k(8, Suit.clubs), j(), j(), k(2, Suit.clubs), k(2, Suit.hearts)]), isFalse);
    expect([-5, 0, 1499, 1500, 3000].map(canErst), [15, 50, 50, 90, 120]);
  });

  test('Canasta: 150 Runden mit Computern, 108 Karten, Regeln eingehalten', () {
    var aus = 0, canastas = 0, summe = 0;
    for (var s = 0; s < 150; s++) {
      final stand = [[0, 0], [1600, 100], [3200, -50]][s % 3];
      final g = Canasta(Random(s), s % 4, stand);
      var n = 0;
      while (!g.vorbei) {
        expect(++n, lessThan(400));
        g.bot();
        final z = g.stapel.length + g.ablage.length + g.hand.fold(0, (a, h) => a + h.length) + g.teams.fold(0, (a, t) => a + t.rote3 + t.auslagen.values.fold(0, (b, m) => b + m.length));
        expect(z, 108, reason: 'Runde $s Zug $n');
        for (final t in g.teams) {
          for (final m in t.auslagen.values) {
            expect(Canasta.gueltig(m), isTrue);
          }
          expect(t.offen, t.auslagen.isNotEmpty);
        }
      }
      if (g.aus >= 0) {
        aus++;
        expect(g.team(g.aus).hatCanasta, isTrue);
      }
      canastas += g.teams.fold(0, (a, t) => a + t.auslagen.values.where((m) => m.length >= 7).length);
      summe += g.abrechnung(0) + g.abrechnung(1);
    }
    // ignore: avoid_print
    print('Canasta: $aus von 150 ausgemacht, $canastas Canastas, im Schnitt ${summe ~/ 300} Punkte je Team');
    expect(aus, greaterThan(50));
  });

  test('Elf legen: 300 Partien enden, Reihen lückenlos', () {
    for (var s = 0; s < 300; s++) {
      final g = ElfSpiel(3 + s % 2, Random(s));
      var n = 0;
      while (g.sieger < 0) {
        expect(++n, lessThan(2000));
        final b = g.bot();
        if (b != null) {
          expect(g.lege(b), isTrue);
        } else if (g.darfZiehen) {
          g.ziehe();
        } else {
          expect(g.darfWeiter, isTrue);
          g.weiter();
        }
        final gelegt = [for (var f = 0; f < 4; f++) if (g.hoch[f] > 0) g.hoch[f] - g.tief[f] + 1].fold(0, (a, x) => a + x);
        expect(gelegt + g.stapel.length + g.hand.fold(0, (a, h) => a + h.length), 80);
      }
    }
  });
}
