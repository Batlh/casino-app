import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/raetsel/raetsel_engine.dart';

void main() {
  test('Sudoku: gültige Lösung, genau eine, Speichern und Laden', () {
    for (var seed = 0; seed < 6; seed++) {
      final s = Sudoku.neu(Random(seed), const [42, 33, 27][seed % 3]);
      for (var k = 0; k < 9; k++) {
        expect({for (var i = 0; i < 9; i++) s.loesung[k * 9 + i]}.length, 9);
        expect({for (var i = 0; i < 9; i++) s.loesung[i * 9 + k]}.length, 9);
        expect({for (var i = 0; i < 9; i++) s.loesung[k ~/ 3 * 27 + k % 3 * 3 + i ~/ 3 * 9 + i % 3]}.length, 9);
      }
      expect(Sudoku.anzahlLoesungen(s.start), 1);
      expect(s.start.where((x) => x != 0).length, lessThanOrEqualTo(42));
      s.notizen[3].add(5);
      final t = Sudoku.fromJson(Map<String, dynamic>.from(s.toJson()));
      expect(t.start, s.start);
      expect(t.notizen[3], {5});
      t.werte.setAll(0, t.loesung);
      expect(t.fertig, isTrue);
    }
    expect(Sudoku.anzahlLoesungen(List.filled(81, 0)), 2);
  });

  test('Minensucher: erster Tipp sicher, Flächen öffnen, Sieg und Verlust', () {
    for (var seed = 0; seed < 50; seed++) {
      final m = Minen(9, 9, 10)..oeffne(40, Random(seed));
      expect(m.explodiert, -1);
      expect(m.zahl(40), 0);
      expect(m.mine.where((x) => x).length, 10);
      for (var i = 0; i < 81; i++) {
        if (!m.mine[i] && !m.offen[i]) m.oeffne(i, Random(0));
      }
      expect(m.gewonnen, isTrue);
      final v = Minen(9, 9, 10)..oeffne(0, Random(seed));
      v.oeffne(v.mine.indexOf(true), Random(0));
      expect(v.vorbei, isTrue);
      expect(v.gewonnen, isFalse);
    }
  });

  test('2048: schieben und zusammenfassen', () {
    final g = Zahlenschieber([2, 2, 4, 4, 2, 2, 2, 0, 0, 0, 0, 0, 4, 0, 0, 4]);
    expect(g.schiebe(0), isTrue);
    expect(g.feld, [4, 8, 0, 0, 4, 2, 0, 0, 0, 0, 0, 0, 8, 0, 0, 0]);
    expect(g.punkte, 4 + 8 + 4 + 8);
    expect(g.schiebe(0), isFalse);
    expect(g.schiebe(1), isTrue);
    expect(g.feld.take(4), [8, 8, 0, 0]);
    expect(Zahlenschieber([2, 4, 2, 4, 4, 2, 4, 2, 2, 4, 2, 4, 4, 2, 4, 2]).fest, isTrue);
  });

  test('Schiebepuzzle: gemischt, Zahlen vollständig, Reihen schieben', () {
    for (final n in [3, 4, 5]) {
      final f = Schiebefeld(n)..mische(Random(n));
      expect(f.fertig, isFalse);
      expect([...f.feld]..sort(), [for (var i = 0; i < n * n; i++) i]);
    }
    final f = Schiebefeld(3);
    expect(f.schiebe(6), isTrue);
    expect(f.feld, [1, 2, 3, 4, 5, 6, 0, 7, 8]);
    expect(f.schiebe(4), isFalse);
  });

  test('Farbcode und Wortfünfer: Bewertung mit doppelten Werten', () {
    expect(farbcodeBewerten([1, 1, 2, 3], [1, 2, 1, 1]), (1, 2));
    expect(farbcodeBewerten([0, 0, 0, 0], [0, 0, 1, 1]), (2, 0));
    expect(farbcodeBewerten([1, 2, 3, 4], [4, 3, 2, 1]), (0, 4));
    expect(wortBewerten('KATZE', 'TATZE'), [0, 2, 2, 2, 2]);
    expect(wortBewerten('REGEN', 'EEEEE'), [0, 2, 0, 2, 0]);
    expect(wortBewerten('LAMPE', 'PALME'), [1, 2, 1, 1, 2]);
  });

  test('Wortlisten sauber', () {
    expect(fuenfer.length, greaterThan(250));
    expect(fuenfer.toSet().length, fuenfer.length);
    expect(fuenfer.every((w) => RegExp(r'^[A-Z]{5}$').hasMatch(w)), isTrue);
    for (final w in rateWoerter.values.expand((x) => x)) {
      expect(RegExp(r'^[A-ZÄÖÜ]+$').hasMatch(w), isTrue, reason: w);
    }
  });
}
