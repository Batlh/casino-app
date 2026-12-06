import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/core/wallet.dart';
import 'package:gluckspfennig/games/lose/lose_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sollwerte aus RUBBELLOSE_KANDIDATEN_CORTANA (06.12.2026): Ausschüttung, irgendeine Auszahlung, mehr als Einsatz.
const soll = {
  'sternreihe': (75, 0.675, 0.31, 0.11),
  'zahlenduell': (100, 0.675, 0.30925, 0.11925),
  'wuerfelwerk': (150, 0.70, 0.323, 0.143),
  'wortschatz': (250, 0.735, 0.28695, 0.12695),
  'rasterfund': (350, 0.713, 0.29875, 0.12875),
  'kristallpfad': (750, 0.708, 0.27192, 0.13192),
};

List<RubbelSorte> get neue => rubbelSorten.where((s) => soll.containsKey(s.id)).toList();

void checkLayout(RubbelLos l) {
  switch (l.sorte.kind) {
    case RubbelKind.sternenreihe:
      expect(l.grid.length, 9);
      expect(l.grid.every(sternenSymbole.contains), isTrue);
      expect(l.sorte.table.map((p) => p.amount), contains(l.value));
    case RubbelKind.zahlenduell:
      expect(l.rows.length, 4);
      for (final r in l.rows) {
        expect(r.a, inInclusiveRange(1, 30));
        expect(r.b, inInclusiveRange(1, 30));
        expect(l.sorte.table.map((p) => p.amount), contains(r.amount));
      }
    case RubbelKind.wuerfelwerk:
      expect(l.target, inInclusiveRange(2, 12));
      expect(l.rows.length, 4);
      for (final r in l.rows) {
        expect(r.a, inInclusiveRange(1, 6));
        expect(r.b, inInclusiveRange(1, 6));
      }
    case RubbelKind.wortschatz:
      expect(l.words.length, 6);
      expect(l.words.toSet().length, 6, reason: 'keine Wortwiederholung');
      expect(l.words.every((w) => w.length >= 4 && w.length <= 6 && RegExp(r'^[A-Z]+$').hasMatch(w)), isTrue);
      expect(l.letters.length, 14);
      expect(l.letters.toSet().length, 14, reason: 'Buchstaben verschieden');
      expect(l.letters.every((c) => RegExp(r'^[A-Z]$').hasMatch(c)), isTrue);
    case RubbelKind.rasterfund:
      expect(l.card.length, 16);
      expect(l.card.toSet().length, 16, reason: 'keine doppelte Zahl auf der Karte');
      expect(l.calls.length, 10);
      expect(l.calls.toSet().length, 10, reason: 'keine doppelte Abrufzahl');
      expect([...l.card, ...l.calls].every((n) => n >= 1 && n <= 40), isTrue);
    case RubbelKind.kristallpfad:
      expect(l.grid.length, 16);
      expect(kristallWeg(l.grid), isNotNull, reason: 'Weg vom Start ohne Schleife und ohne Pfeil nach außen');
      expect(kristallWeg(l.grid)!.length, greaterThanOrEqualTo(2), reason: 'Start ist kein Endfeld');
      // Von jedem Feld aus endet der Pfeilweg innerhalb des Rasters (keine Schleifen irgendwo)
      for (var i = 0; i < 16; i++) {
        var p = i;
        final seen = <int>{};
        while (pfadSchritte.containsKey(l.grid[p])) {
          expect(seen.add(p), isTrue, reason: 'Schleife ab Feld $i');
          final d = pfadSchritte[l.grid[p]]!;
          final r = p ~/ 4 + d.$1, c = p % 4 + d.$2;
          expect(r >= 0 && r < 4 && c >= 0 && c < 4, isTrue, reason: 'Pfeil nach außen bei Feld $p');
          p = r * 4 + c;
        }
        expect(['Fels', 'Kristall'], contains(l.grid[p]));
      }
    default:
      break;
  }
}

void main() {
  test('Neue Sorten: Gewichte exakt, Quoten wie berechnet', () {
    expect(neue.length, 6);
    for (final s in neue) {
      final (price, q, win, net) = soll[s.id]!;
      expect(s.price, price, reason: s.name);
      expect(s.table.every((p) => p.weight > 0 && p.amount > 0), isTrue);
      final w = s.table.fold(0, (a, p) => a + p.weight);
      expect(w, lessThan(losDenominator));
      expect(s.table.fold(0, (a, p) => a + p.amount * p.weight) / (losDenominator * price), closeTo(q, 1e-12), reason: s.name);
      expect(winChance(s.table), closeTo(win, 1e-12), reason: s.name);
      expect(netWinChance(s.table, price), closeTo(net, 1e-12), reason: s.name);
      expect(q, inInclusiveRange(0.65, 0.75));
    }
  });

  test('Neue Sorten: alle 100.000 Ziehungseinheiten exakt aufgezählt, Grenzen der Gewichtsklassen', () {
    for (final s in neue) {
      final counts = <int, int>{};
      for (var u = 0; u < losDenominator; u++) {
        final p = prizeAtIndex(s.table, u);
        counts[p] = (counts[p] ?? 0) + 1;
      }
      var acc = 0;
      for (final p in s.table) {
        expect(counts[p.amount], p.weight, reason: '${s.name} ${p.amount}');
        expect(prizeAtIndex(s.table, acc), p.amount, reason: 'erste Einheit der Klasse');
        expect(prizeAtIndex(s.table, acc + p.weight - 1), p.amount, reason: 'letzte Einheit der Klasse');
        acc += p.weight;
      }
      expect(counts[0], losDenominator - acc, reason: '${s.name} Nieten');
      expect(prizeAtIndex(s.table, acc), 0);
      expect(prizeAtIndex(s.table, losDenominator - 1), 0);
    }
  });

  test('Neue Sorten: jede Gewinnklasse und jede Niete ergibt ein gültiges Bild mit genau diesem Gewinn', () {
    for (final s in neue) {
      for (final prize in [0, ...s.table.map((p) => p.amount)]) {
        for (var seed = 0; seed < 400; seed++) {
          final l = makeRubbelLosFor(s, prize, Random(seed * 7919 + prize));
          expect(evaluateRubbelLos(l), prize, reason: '${s.name} Gewinn $prize Saat $seed');
          checkLayout(l);
          if (prize == 0 && l.value > 0) {
            // Niete trotz aufgedrucktem Losgewinn: der Betrag zählt nur bei erfüllter Regel
            expect(evaluateRubbelLos(l), 0);
          }
        }
      }
    }
  });

  test('Neue Sorten: mehrere Gewinnzeilen ergeben zusammen genau den Gewinn', () {
    for (final s in neue.where((s) => s.kind == RubbelKind.zahlenduell || s.kind == RubbelKind.wuerfelwerk)) {
      var multi = 0;
      for (final prize in s.table.map((p) => p.amount)) {
        for (var seed = 0; seed < 300; seed++) {
          final l = makeRubbelLosFor(s, prize, Random(seed));
          final wins = l.rows.where((r) => s.kind == RubbelKind.zahlenduell ? r.a > r.b : r.a + r.b == l.target).toList();
          expect(wins, isNotEmpty);
          expect(wins.fold(0, (a, r) => a + r.amount), prize);
          if (wins.length > 1) multi++;
        }
        for (var seed = 0; seed < 300; seed++) {
          final l = makeRubbelLosFor(s, 0, Random(seed));
          // Gleichstand gewinnt nicht; Nieten haben keine Gewinnzeile
          expect(l.rows.where((r) => s.kind == RubbelKind.zahlenduell ? r.a > r.b : r.a + r.b == l.target), isEmpty);
        }
      }
      expect(multi, greaterThan(0), reason: '${s.name}: auch Lose mit mehreren Gewinnzeilen');
    }
  });

  test('Alle Sorten: Kauf über makeRubbelLos, Häufigkeit und Auszahlung plausibel (Simulation)', () {
    final rng = Random(11);
    for (final s in rubbelSorten) {
      var paid = 0, wins = 0;
      const n = 50000;
      for (var i = 0; i < n; i++) {
        final l = makeRubbelLos(s, rng);
        expect(evaluateRubbelLos(l), l.prize);
        paid += l.prize;
        if (l.prize > 0) wins++;
      }
      expect(wins / n, closeTo(winChance(s.table), 0.01), reason: s.name);
      // Seltene Hauptgewinne schwanken stark; nur grobe Plausibilität, der exakte Nachweis steht oben
      expect(paid / (n * s.price), greaterThan(0.4), reason: s.name);
    }
  });

  test('Offenes Los: genau eine Gutschrift, auch nach Neustart der App', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final w = Wallet(prefs);
    final start = w.balance;
    expect(w.spend(250), isTrue);
    w.holdPending('rubbel', 1250);
    // Aufdecken: einmal gutschreiben, ein zweiter Aufruf (Doppeltipp, dispose) bewirkt nichts
    expect(w.settlePending('rubbel', 1250), 1250);
    expect(w.settlePending('rubbel', 1250), 0);
    expect(w.balance, start - 250 + 1250);
    // Abbruch vor dem Aufdecken: der nächste Start schreibt den Gewinn genau einmal gut
    expect(w.spend(250), isTrue);
    w.holdPending('rubbel', 500);
    final vorNeustart = w.balance;
    final w2 = Wallet(prefs);
    expect(w2.balance, vorNeustart + 500);
    final w3 = Wallet(prefs);
    expect(w3.balance, vorNeustart + 500);
    // Niete: nichts gutzuschreiben, Merker verschwindet
    w3.holdPending('rubbel', 0);
    expect(Wallet(prefs).balance, vorNeustart + 500);
  });
}
