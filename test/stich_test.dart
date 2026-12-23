import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/cards/playing_card.dart';
import 'package:gluckspfennig/games/stich/stich_engine.dart';

/// Eine Runde nur mit Computern, dabei jede Karte gegen die Regeln prüfen.
void runde(StichSpiel g, int karten) {
  var n = 0;
  while (g.phase != StichPhase.ende) {
    expect(++n, lessThan(300));
    for (var p = 0; p < 4 && g.phase == StichPhase.spiel; p++) {
      final z = g.botZuruf(p);
      if (z != null) {
        expect(g.zurufe(p).map((a) => a.wert), contains(z));
        g.rufe(p, z);
      }
    }
    if (g.phase == StichPhase.ende) break;
    if (g.gesperrt) continue;
    if (g.phase == StichPhase.ansage) {
      final a = g.botAnsage(g.dran);
      expect(g.ansagen(g.dran).map((x) => x.wert), contains(a));
      g.sage(g.dran, a);
    } else {
      final l = g.erlaubt(g.dran);
      expect(l, isNotEmpty);
      final c = g.botKarte(g.dran);
      expect(l, contains(c));
      g.spiele(c);
    }
    expect(g.weg.length + g.hand.fold(0, (a, h) => a + h.length), karten);
  }
}

void main() {
  test('Doppelkopf: 600 Runden, Augen 240, Abrechnung geht auf', () {
    final arten = <DokoArt, int>{};
    var re = 0;
    for (var s = 0; s < 600; s++) {
      final g = Doppelkopf(Random(s), s % 4);
      runde(g, 48);
      expect(g.augen([0, 1, 2, 3]), 240);
      expect(g.delta.reduce((a, b) => a + b), 0);
      expect(g.stiche.reduce((a, b) => a + b), 12);
      arten[g.art] = (arten[g.art] ?? 0) + 1;
      if (g.augen(g.re) >= 121) re++;
    }
    // ignore: avoid_print
    print('Doppelkopf: $arten, Re gewinnt $re von 600');
    expect(re, inInclusiveRange(200, 440));
  });

  test('Doppelkopf: Trumpfreihenfolge und erste von zwei gleichen gewinnt', () {
    final g = Doppelkopf(Random(1), 0);
    const f = [PlayingCard(10, Suit.hearts), PlayingCard(12, Suit.clubs), PlayingCard(12, Suit.diamonds), PlayingCard(11, Suit.clubs), PlayingCard(11, Suit.diamonds), PlayingCard(14, Suit.diamonds), PlayingCard(9, Suit.diamonds)];
    for (var i = 0; i + 1 < f.length; i++) {
      expect(g.schlaegt(f[i], f[i + 1]), isTrue);
      expect(g.schlaegt(f[i + 1], f[i]), isFalse);
    }
    expect(g.schlaegt(f[0], f[0]), isFalse);
    expect(g.trumpf(const PlayingCard(14, Suit.hearts)), isFalse);
    expect(g.schlaegt(const PlayingCard(14, Suit.spades), const PlayingCard(9, Suit.clubs)), isFalse);
  });

  test('Schafkopf: 800 Runden, Augen 120, Abrechnung geht auf', () {
    final arten = <SchafArt, int>{};
    var sieg = 0, gespielt = 0;
    for (var s = 0; s < 800; s++) {
      final g = Schafkopf(Random(s), s % 4);
      runde(g, 32);
      arten[g.art] = (arten[g.art] ?? 0) + 1;
      if (g.art == SchafArt.weiter) continue;
      gespielt++;
      expect(g.augen([0, 1, 2, 3]), 120);
      expect(g.delta.reduce((a, b) => a + b), 0);
      if (g.delta[g.spieler] > 0) sieg++;
      if (g.art == SchafArt.ruf) expect(g.freund, isNot(g.spieler));
    }
    // ignore: avoid_print
    print('Schafkopf: $arten, Spieler gewinnt $sieg von $gespielt');
    expect(sieg / gespielt, inInclusiveRange(0.4, 0.85));
  });

  test('Schafkopf: gerufenes Ass muss fallen, wenn gesucht wird', () {
    var geprueft = 0;
    for (var s = 0; s < 400; s++) {
      final g = Schafkopf(Random(s), 0);
      while (g.phase == StichPhase.ansage) {
        g.sage(g.dran, g.botAnsage(g.dran));
      }
      if (g.art != SchafArt.ruf) continue;
      while (g.phase == StichPhase.spiel) {
        final p = g.dran;
        if (g.stich.isNotEmpty && g.farbe(g.stich.first.$2) == g.suit && g.hand[p].contains(g.rufAss) && !g.gesucht) {
          expect(g.erlaubt(p), [g.rufAss]);
          geprueft++;
        }
        g.spiele(g.botKarte(p));
      }
    }
    expect(geprueft, greaterThan(20));
  });

  test('Watten: Rangfolge und 500 Runden', () {
    final g = Watten(Random(1), 3);
    g.sage(0, 10);
    g.sage(3, Suit.spades);
    const f = [Watten.max_, Watten.belli, Watten.spitz, PlayingCard(10, Suit.spades), PlayingCard(10, Suit.hearts), PlayingCard(14, Suit.spades), PlayingCard(7, Suit.spades), PlayingCard(14, Suit.hearts)];
    for (var i = 0; i + 1 < f.length; i++) {
      expect(g.schlaegt(f[i], f[i + 1]), isTrue, reason: '${f[i]} gegen ${f[i + 1]}');
    }
    expect(g.schlaegt(const PlayingCard(10, Suit.diamonds), const PlayingCard(10, Suit.hearts)), isFalse);
    var team0 = 0;
    for (var s = 0; s < 500; s++) {
      final w = Watten(Random(s), s % 4);
      runde(w, 20);
      expect(w.sieger, anyOf(0, 1));
      expect(w.wert, inInclusiveRange(2, 5));
      if (w.sieger == 0) team0++;
    }
    expect(team0, inInclusiveRange(200, 300));
  });
}
