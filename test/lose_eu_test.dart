import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/lose/lose_engine.dart';

void main() {
  final eu = rubbelSorten.where((s) => s.land != 'Klassiker').toList();

  test('Quoten: 65 bis 75 Prozent, Gewichte passen in 100.000', () {
    expect(rubbelSorten.map((s) => s.id).toSet().length, rubbelSorten.length);
    expect(rubbelSorten.map((s) => s.land).toSet(), losLaender.toSet());
    for (final s in eu) {
      final w = s.table.fold(0, (a, p) => a + p.weight);
      expect(w, lessThanOrEqualTo(losDenominator), reason: s.name);
      expect(ausschuettung(s), inInclusiveRange(0.65, 0.75), reason: s.name);
      // Adventskalender gewinnt immer, bei der Glücksnummer kommt die Ziehung noch dazu
      if (s.kind != RubbelKind.adventskalender) {
        expect(winChance(s.table), inInclusiveRange(s.kind == RubbelKind.gluecksnummer ? 0.2 : 0.25, 0.35), reason: s.name);
      }
    }
  });

  test('Jede Gewinnstufe und jede Niete ergibt nach der Regel genau den Gewinn', () {
    for (final s in eu) {
      for (final prize in [0, ...s.table.map((p) => p.amount)]) {
        for (var seed = 0; seed < 150; seed++) {
          final l = makeRubbelLosFor(s, prize, Random(seed));
          expect(evaluateRubbelLos(l), prize, reason: '${s.name} $prize, Startwert $seed');
          if (prize == 0) expect(l.fields.any((f) => f.winning), isFalse);
        }
      }
    }
  });

  test('Kreuzwort: Gitter, Wörter und Buchstaben passen zusammen', () {
    final s = eu.firstWhere((s) => s.kind == RubbelKind.kreuzwort);
    for (var seed = 0; seed < 100; seed++) {
      final l = makeRubbelLosFor(s, 600, Random(seed));
      expect(l.letters.toSet().length, 18);
      expect(l.words.toSet().length, 9);
      for (var i = 0; i < 9; i++) {
        expect(kreuzwortFelder(l, i).map((c) => l.grid[c]).join(), l.words[i]);
      }
    }
  });
}
