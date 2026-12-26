import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/lose/lose_engine.dart';
import 'package:gluckspfennig/games/lose/lose_screens.dart';

import 'lose_neu_screen_test.dart' show waehleLos;
import 'widget_test.dart' show pumpApp, sizes;

void main() {
  RubbelSorte sorte(RubbelKind k) => rubbelSorten.firstWhere((s) => s.kind == k);
  Iterable<RubbelLos> lose(RubbelKind k) sync* {
    final s = sorte(k);
    for (final prize in [0, ...s.table.map((p) => p.amount)]) {
      for (var seed = 0; seed < 60; seed++) {
        yield makeRubbelLosFor(s, prize, Random(seed), wunsch: 1 + seed % 9);
      }
    }
  }

  test('Aufrufe und Karten ohne Doppelte, feste Anzahl', () {
    for (final (k, karte, rufe) in [
      (RubbelKind.farbrouten, 20, 21),
      (RubbelKind.puzzlebild, 24, 16),
      (RubbelKind.bildertafel, 16, 10),
      (RubbelKind.viererreihen, 36, 24),
      (RubbelKind.bingofiguren, 25, 24),
    ]) {
      for (final l in lose(k)) {
        expect(l.card.toSet().length, karte, reason: '$k');
        expect(l.calls.length, rufe, reason: '$k');
        expect(l.calls.toSet().length, rufe, reason: '$k');
      }
    }
    for (final l in lose(RubbelKind.schatzkarte)) {
      expect(l.calls.toSet().length, 14);
      for (final (i, f) in schatzFiguren.indexed) {
        expect(l.card.where((x) => x == i).length, f.$2.length);
      }
    }
    for (final l in lose(RubbelKind.koordinatenfund)) {
      expect(l.calls.toSet().length, 11);
    }
    for (final l in lose(RubbelKind.tresorknacker)) {
      expect(l.letters.toSet().length, 7);
    }
    for (final l in lose(RubbelKind.rezeptbuch)) {
      expect(l.letters.toSet().length, 9);
      expect(l.words.toSet().length, 5);
    }
    for (final l in lose(RubbelKind.pokertisch)) {
      expect(l.card.toSet().length, 9);
    }
  });

  test('Feste Mengen: Kalender, Rennen, Kugeln, Ballons, Bingo-Beträge', () {
    for (final l in lose(RubbelKind.sammelkalender)) {
      expect(l.grid.length, 31);
    }
    for (final l in lose(RubbelKind.pferderennen)) {
      expect(l.calls.length, pferdZuege);
    }
    for (final l in lose(RubbelKind.kugelfall)) {
      expect(l.calls.length, 7);
    }
    for (final l in lose(RubbelKind.ballonjagd)) {
      expect(l.calls.every((p) => p >= 1 && p <= 15), isTrue);
    }
    for (final l in lose(RubbelKind.bingofiguren)) {
      expect(l.rows[0].amount <= l.rows[1].amount && l.rows[1].amount <= l.rows[2].amount, isTrue);
    }
  });

  test('Labyrinth: alle drei Wege enden beim Geist', () {
    for (final l in lose(RubbelKind.geisterlabyrinth)) {
      final wege = [for (final s in labyrinthStart) geisterWeg(l.grid, s)];
      for (final w in wege) {
        expect(l.grid[w.last], 'Geist');
        expect(w.length, greaterThanOrEqualTo(4));
      }
      expect(wege.expand((w) => w).toSet().length, wege.fold(0, (a, w) => a + w.length));
    }
  });

  test('Wunschzahl: jede Zahl hat dieselben Gewinne', () {
    final s = sorte(RubbelKind.wunschzahl);
    for (var seed = 0; seed < 400; seed++) {
      final alle = {for (var w = 1; w <= 9; w++) makeRubbelLos(s, Random(seed), wunsch: w).prize};
      expect(alle.length, 1);
    }
  });

  test('Alle Sorten: gekaufte Lose gehen immer auf und gewinnen so oft wie angegeben', () {
    final rng = Random(1);
    for (final s in rubbelSorten) {
      const n = 1500;
      var gewinne = 0;
      for (var i = 0; i < n; i++) {
        if (makeRubbelLos(s, rng).prize > 0) gewinne++;
      }
      // Höchstens fünf Standardabweichungen neben der angegebenen Gewinnchance
      final p = min(1.0, winChance(s.table));
      expect((gewinne / n - p).abs(), lessThanOrEqualTo(5 * sqrt(p * (1 - p) / n) + 1e-9), reason: '${s.name}: $gewinne von $n');
    }
  });

  testWidgets('Wunschzahl vor dem Kauf wählen, danach gesperrt', (tester) async {
    await pumpApp(tester, sizes['Handy klein']!, screen: const RubbelScreen(seed: 3));
    await waehleLos(tester, 'wunschzahl');
    Color? farbe(int i) => ((tester.widget<Container>(find.descendant(of: find.byKey(ValueKey('wunsch:$i')), matching: find.byType(Container))).decoration) as BoxDecoration).color;
    await tester.tap(find.byKey(const ValueKey('wunsch:3')));
    await tester.pump();
    expect(farbe(3), const Color(0xFFFFD54F));
    await tester.tap(find.textContaining('Los kaufen:'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('wunsch:5')), warnIfMissed: false);
    await tester.pump();
    expect(farbe(3), const Color(0xFFFFD54F));
    expect(farbe(5), isNot(const Color(0xFFFFD54F)));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });
}
