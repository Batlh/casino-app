part of 'lose_engine.dart';

// Block 7: Drillingswurf, Höher als die Bank, Edelsteinwaage, Sechs Gleiche, Wortfaktor, Tombola, Ventti.

const hoeherAb = 3, sechsAb = 6, tombolaAb = 2;
const lupenFaktoren = [1, 2, 5, 10];

/// Tombola: Treffer der besten Reihe (0 bis 5); 6, wenn alle 15 Zahlen getroffen sind.
int tombolaStand(RubbelLos l) {
  final n = [for (var r = 0; r < 3; r++) l.card.skip(r * 5).take(5).where(l.calls.contains).length];
  return n.every((x) => x == 5) ? 6 : n.reduce(max);
}

const _sorten7 = [
  RubbelSorte(
    id: 'drillingswurf',
    name: 'Drillingswurf',
    price: 100,
    land: 'USA',
    kind: RubbelKind.drillingswurf,
    rule: 'Drei Würfe mit drei Würfeln: Drei gleiche Augen in einem Wurf gewinnen den Betrag dieser Zahl.',
    colors: [0xFF1E3A8A, 0xFFF87171],
    table: [
      LosPrize.weighted(100, 18000),
      LosPrize.weighted(200, 8500),
      LosPrize.weighted(500, 2500),
      LosPrize.weighted(1000, 900),
      LosPrize.weighted(5000, 150),
      LosPrize.weighted(50000, 16),
    ],
  ),
  RubbelSorte(
    id: 'kartenhoch',
    name: 'Höher als die Bank',
    price: 150,
    land: 'Japan',
    kind: RubbelKind.kartenhoch,
    rule: 'Neun Karten gegen eine: Sind mindestens 3 höher als die Karte der Bank, gewinnst du. Jede weitere bringt eine Stufe.',
    colors: [0xFF064E3B, 0xFFFBBF24],
    table: [
      LosPrize.weighted(150, 19000),
      LosPrize.weighted(300, 9000),
      LosPrize.weighted(750, 3000),
      LosPrize.weighted(3000, 700),
      LosPrize.weighted(75000, 14),
    ],
  ),
  RubbelSorte(
    id: 'edelsteinwaage',
    name: 'Edelsteinwaage',
    price: 200,
    land: 'Frankreich',
    kind: RubbelKind.edelsteinwaage,
    rule: 'Vier Waagen: Ist dein Diamant schwerer als der Rubin, gewinnst du den Betrag darunter.',
    colors: [0xFF312E81, 0xFFF9A8D4],
    table: [
      LosPrize.weighted(200, 17500),
      LosPrize.weighted(400, 8500),
      LosPrize.weighted(600, 3800),
      LosPrize.weighted(1600, 1000),
      LosPrize.weighted(4000, 260),
      LosPrize.weighted(20000, 45),
      LosPrize.weighted(200000, 5),
    ],
  ),
  RubbelSorte(
    id: 'sechsgleiche',
    name: 'Sechs Gleiche',
    price: 250,
    land: 'Südkorea',
    kind: RubbelKind.sechsgleiche,
    rule: '24 Felder: Findest du ein Symbol mindestens 6-mal, egal wo, gewinnst du seinen Betrag.',
    colors: [0xFF0F766E, 0xFFFDA4AF],
    table: [
      LosPrize.weighted(250, 18000),
      LosPrize.weighted(500, 8000),
      LosPrize.weighted(1000, 3000),
      LosPrize.weighted(2500, 900),
      LosPrize.weighted(7500, 200),
      LosPrize.weighted(25000, 40),
      LosPrize.weighted(250000, 6),
    ],
  ),
  RubbelSorte(
    id: 'wortfaktor',
    name: 'Wortfaktor',
    price: 500,
    land: 'Irland',
    kind: RubbelKind.wortfaktor,
    rule: 'Jedes Wort, das nur aus deinen Buchstaben besteht, gewinnt seinen Betrag. Der Faktor in der Lupe vervielfacht alles.',
    colors: [0xFF166534, 0xFFFDBA74],
    table: [
      LosPrize.weighted(500, 18000),
      LosPrize.weighted(1000, 9000),
      LosPrize.weighted(2500, 2500),
      LosPrize.weighted(5000, 900),
      LosPrize.weighted(12500, 250),
      LosPrize.weighted(50000, 50),
      LosPrize.weighted(250000, 8),
    ],
  ),
  RubbelSorte(
    id: 'tombola',
    name: 'Tombola',
    price: 200,
    land: 'Italien',
    kind: RubbelKind.tombola,
    rule: 'Es zählt deine beste Reihe: Ab 2 Treffern gewinnst du. Sind alle 15 Zahlen getroffen, ist es eine Tombola.',
    colors: [0xFF9A3412, 0xFF86EFAC],
    table: [
      LosPrize.weighted(200, 19000),
      LosPrize.weighted(400, 9000),
      LosPrize.weighted(1000, 3000),
      LosPrize.weighted(4000, 700),
      LosPrize.weighted(100000, 14),
    ],
  ),
  RubbelSorte(
    id: 'ventti',
    name: 'Ventti',
    price: 200,
    land: 'Finnland',
    kind: RubbelKind.ventti,
    rule: 'Ergeben die drei Karten einer Reihe genau 21, gewinnst du ihren Betrag. Bube 11, Dame 12, König 13, Ass 14.',
    colors: [0xFF1E40AF, 0xFFE0F2FE],
    table: [
      LosPrize.weighted(200, 18000),
      LosPrize.weighted(400, 8000),
      LosPrize.weighted(800, 3000),
      LosPrize.weighted(2000, 900),
      LosPrize.weighted(6000, 200),
      LosPrize.weighted(20000, 40),
      LosPrize.weighted(200000, 6),
    ],
  ),
];

final Map<RubbelKind, _Bau> _bau7 = {
  RubbelKind.drillingswurf: (s, prize, rng) {
    final hit = prize > 0 ? rng.nextInt(3) : -1;
    return RubbelLos(sorte: s, prize: prize, card: [
      for (var i = 0; i < 3; i++)
        ...() {
          if (i == hit) return List.filled(3, _betraege(s).indexOf(prize) + 1);
          while (true) {
            final w = [for (var k = 0; k < 3; k++) 1 + rng.nextInt(6)];
            if (w.toSet().length > 1) return w;
          }
        }(),
    ]);
  },
  RubbelKind.kartenhoch: (s, prize, rng) {
    final n = prize > 0 ? hoeherAb + _betraege(s).indexOf(prize) : rng.nextInt(hoeherAb);
    final bank = 7 + rng.nextInt(5);
    // Vier Karten je Rang, wie in einem echten Blatt
    final blatt = [for (var r = 2; r <= 14; r++) for (var k = 0; k < (r == bank ? 3 : 4); k++) r * 4 + k]..shuffle(rng);
    final hoch = blatt.where((k) => k ~/ 4 > bank).take(n), tief = blatt.where((k) => k ~/ 4 <= bank).take(9 - n);
    return RubbelLos(sorte: s, prize: prize, target: bank * 4 + 3, card: [...hoch, ...tief]..shuffle(rng));
  },
  RubbelKind.edelsteinwaage: (s, prize, rng) {
    final win = _plaetze(s, prize, 4, rng);
    return RubbelLos(sorte: s, prize: prize, rows: [
      for (final (i, r) in _zeilen(s, 4, win, rng).indexed)
        () {
          while (true) {
            final a = 1 + rng.nextInt(40), b = 1 + rng.nextInt(40);
            if (a != b && (a > b) == win.containsKey(i)) return RubbelZeile(a, b, r.amount);
          }
        }(),
    ]);
  },
  RubbelKind.sechsgleiche: (s, prize, rng) {
    final gut = _betraege(s).indexOf(prize);
    final n = [for (var i = 0; i < 7; i++) i == gut ? sechsAb : 0];
    for (var rest = 24 - n.fold(0, (a, b) => a + b); rest > 0;) {
      final i = rng.nextInt(7);
      if (i == gut || n[i] == sechsAb - 1) continue;
      n[i]++;
      rest--;
    }
    return RubbelLos(sorte: s, prize: prize, grid: [for (var i = 0; i < 7; i++) for (var k = 0; k < n[i]; k++) pullSymbole[i]]..shuffle(rng));
  },
  RubbelKind.wortfaktor: (s, prize, rng) {
    final (betrag, faktor) = prize > 0 ? _malFaktor(s, prize, lupenFaktoren, rng) : (0, _aus(lupenFaktoren, rng));
    final win = _plaetze(s, betrag, 6, rng);
    final alle = [for (var i = 0; i < 26; i++) i];
    while (true) {
      final w = ([...wortschatzWoerter]..shuffle(rng)).take(6).toList();
      final calls = _aufrufe([for (final x in w) {for (final c in x.codeUnits) c - 65}.toList()], win.keys, alle, 12, rng);
      if (calls == null) continue;
      return RubbelLos(
        sorte: s,
        prize: prize,
        target: faktor,
        words: w,
        letters: [for (final c in calls) String.fromCharCode(65 + c)],
        rows: _zeilen(s, 6, win, rng, bis: s.topPrize ~/ faktor),
      );
    }
  },
  RubbelKind.tombola: (s, prize, rng) {
    final ziel = prize > 0 ? tombolaAb + _betraege(s).indexOf(prize) : 1;
    final n = ziel == 6 ? [5, 5, 5] : [prize > 0 ? ziel : rng.nextInt(2), rng.nextInt(ziel == 1 ? 2 : ziel), rng.nextInt(ziel == 1 ? 2 : ziel)];
    n.shuffle(rng);
    final z = _gemischt(90, rng);
    final card = z.take(15).toList();
    final calls = [for (var r = 0; r < 3; r++) ...([...card.skip(r * 5).take(5)]..shuffle(rng)).take(n[r])];
    return RubbelLos(sorte: s, prize: prize, calls: [...calls, ...z.skip(15).take(20 - calls.length)]..sort(), card: [
      for (var r = 0; r < 3; r++) ...(card.sublist(r * 5, r * 5 + 5)..sort()),
    ]);
  },
  RubbelKind.ventti: (s, prize, rng) {
    final win = _plaetze(s, prize, 5, rng);
    return RubbelLos(sorte: s, prize: prize, rows: _zeilen(s, 5, win, rng), card: [
      for (var i = 0; i < 5; i++)
        ...() {
          while (true) {
            final k = [for (var j = 0; j < 3; j++) 2 + rng.nextInt(13)];
            if ((k[0] + k[1] + k[2] == 21) == win.containsKey(i)) return k;
          }
        }(),
    ]);
  },
};

final Map<RubbelKind, List<int> Function(RubbelLos)> _treffer7 = {
  RubbelKind.drillingswurf: (l) => _wo(3, (i) => l.card.skip(i * 3).take(3).toSet().length == 1),
  RubbelKind.kartenhoch: (l) => _wo(9, (i) => l.card[i] ~/ 4 > l.target ~/ 4),
  RubbelKind.edelsteinwaage: (l) => _wo(4, (i) => l.rows[i].a > l.rows[i].b),
  RubbelKind.sechsgleiche: (l) => _wo(7, (i) => l.grid.where((x) => x == pullSymbole[i]).length >= sechsAb),
  RubbelKind.wortfaktor: (l) => _wo(6, (i) => wortVollstaendig(l.words[i], l.letters.toSet())),
  RubbelKind.ventti: (l) => _wo(5, (i) => l.card[i * 3] + l.card[i * 3 + 1] + l.card[i * 3 + 2] == 21),
};

final Map<RubbelKind, int Function(RubbelLos)> _wert7 = {
  RubbelKind.drillingswurf: (l) => weltTreffer(l).fold(0, (a, i) => a + _betraege(l.sorte)[l.card[i * 3] - 1]),
  RubbelKind.kartenhoch: (l) => _stufeAb(l, weltTreffer(l).length, hoeherAb),
  RubbelKind.sechsgleiche: (l) => weltTreffer(l).fold(0, (a, i) => a + _betraege(l.sorte)[i]),
  RubbelKind.wortfaktor: (l) => l.target * weltTreffer(l).fold(0, (a, i) => a + l.rows[i].amount),
  RubbelKind.tombola: (l) => _stufeAb(l, tombolaStand(l), tombolaAb),
};
