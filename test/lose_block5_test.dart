import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/lose/lose_engine.dart';
import 'package:gluckspfennig/games/lose/lose_mehr_art.dart';
import 'package:gluckspfennig/games/lose/lose_welt_art.dart';
import 'package:gluckspfennig/games/lose/lose_eu_art.dart';

void main() {
  Iterable<RubbelLos> lose(String id, [int n = 60]) sync* {
    final s = rubbelSorten.firstWhere((s) => s.id == id);
    for (final prize in [0, ...s.table.map((p) => p.amount)]) {
      for (var seed = 0; seed < n; seed++) {
        yield makeRubbelLosFor(s, prize, Random(seed));
      }
    }
  }

  test('Gezogene Zahlen, Steine und Karten kommen nicht doppelt vor', () {
    for (final (id, karte, rufe) in [
      ('mahjongblatt', 0, 10), ('ziehungsmaschine', 0, 20), ('dreitafeln', 0, 15), ('kreuzfeuer', 8, 5), ('doppelwuerfel', 12, 12),
      ('farbbalken', 30, balkenZuege), ('mauerwerk', 0, 11), ('lottoschein', 8, 16),
    ]) {
      for (final l in lose(id)) {
        expect(l.calls.length, rufe, reason: id);
        expect(l.calls.toSet().length, rufe, reason: id);
        if (karte > 0) expect(l.card.toSet().length, karte, reason: id);
      }
    }
    for (final l in lose('dreitafeln')) {
      for (final (ab, n) in [(0, 9), (9, 6), (15, 6)]) {
        expect(l.card.skip(ab).take(n).toSet().length, n);
      }
    }
    for (final l in lose('kartenpaare')) {
      expect(l.card.length, 12);
      expect(l.card.every((r) => l.card.where((x) => x == r).length <= 2), isTrue);
    }
  });

  test('Aufgedruckte Beträge mal Faktor liegen nie über dem Hauptgewinn', () {
    for (final l in lose('goldzonen')) {
      expect(l.fields.every((f) => f.amount * f.factor <= l.sorte.topPrize), isTrue);
    }
    for (final l in lose('linienprodukt')) {
      expect(l.rows.every((r) => r.amount * r.a <= l.sorte.topPrize), isTrue);
    }
    for (final l in lose('sternfaktor')) {
      expect(l.fields.every((f) => f.amount * l.target <= l.sorte.topPrize), isTrue);
    }
    for (final l in lose('segmentrad')) {
      expect(l.rows.every((r) => r.amount * l.target <= l.sorte.topPrize), isTrue);
    }
    for (final l in lose('wunschzahl')) {
      expect(l.rows.every((r) => r.amount * 5 <= l.sorte.topPrize), isTrue);
    }
  });

  test('Rentenplan passt zur Gewinntabelle, Handzeichen sind im Kreis stark', () {
    final s = rubbelSorten.firstWhere((s) => s.id == 'rentenbeutel');
    expect([for (final (m, n) in rentenPlan) m * n], [for (final p in s.table) p.amount]);
    for (var a = 0; a < 3; a++) {
      for (var b = 0; b < 3; b++) {
        expect([schlaegt(a, b), schlaegt(b, a), a == b].where((x) => x).length, 1);
      }
    }
    expect((schlaegt(1, 0), schlaegt(2, 1), schlaegt(0, 2)), (true, true, true));
  });

  test('Block 6 bis 8: Mengen und Sonderregeln', () {
    for (final l in lose('dreifachkirsche')) {
      for (final i in weltTreffer(l)) {
        if (l.grid[i * 3] == 'Kirsche') expect(l.rows[i].amount, 3 * l.sorte.price);
      }
    }
    for (final l in lose('pokerblatt')) {
      expect(l.card.toSet().length, 5);
    }
    for (final l in lose('kartenhoch')) {
      expect({...l.card, l.target}.length, 10, reason: 'keine Karte doppelt');
    }
    for (final l in lose('tombola')) {
      expect(l.card.toSet().length, 15);
      expect(l.calls.toSet().length, 20);
    }
    for (final l in lose('dartrunde')) {
      expect(l.rows.every((r) => r.a >= 1 && r.a <= 20 && r.b >= 1 && r.b <= 3), isTrue);
    }
    for (final l in lose('sechsgleiche')) {
      expect(l.grid.length, 24);
    }
    for (final l in lose('wortfaktor')) {
      expect(l.rows.every((r) => r.amount * l.target <= l.sorte.topPrize), isTrue);
    }
    expect(rubbelSorten.length, 100);
  });

  test('Kein Los braucht zum Bedrucken spürbar lange, auch nicht beim Hauptgewinn', () {
    for (final s in rubbelSorten) {
      for (final p in [0, ...s.table.map((p) => p.amount)]) {
        final w = Stopwatch()..start();
        for (var i = 0; i < 40; i++) {
          makeRubbelLosFor(s, p, Random(i + 999));
        }
        // Großzügig: 40 Lose in zwei Sekunden, damit langsame Prüfrechner nicht stören
        expect(w.elapsedMilliseconds, lessThan(2000), reason: '${s.name} bei $p');
      }
    }
  });

  test('Zahlenstapel: lange Reihen zahlen nie weniger als kurze', () {
    for (final l in lose('zahlenstapel')) {
      for (var i = 1; i < 5; i++) {
        expect(l.rows[i].amount, greaterThanOrEqualTo(l.rows[i - 1].amount));
      }
    }
  });

  test('Jede Sorte hat eine Zeichnung (das Losheft zeichnet seine Seiten)', () {
    for (final s in rubbelSorten.where((s) => s.land != 'Klassiker' && s.kind != RubbelKind.losheft)) {
      expect(euAspect(s.kind) ?? weltAspect(s.kind) ?? mehrAspect(s.kind), isNotNull, reason: s.name);
    }
  });
}
